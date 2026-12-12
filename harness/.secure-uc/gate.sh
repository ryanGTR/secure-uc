#!/usr/bin/env bash
# secure-uc gate for one use case. Usage: .secure-uc/gate.sh <uc>
# Prints one line per check (PASS/FAIL/SKIP) and exits non-zero if any FAIL.
# Writes .secure-uc/gates/<uc>.json for the record (the done gate never trusts it).
set -uo pipefail
uc=${1:?用法：gate.sh <uc>}
cd "$(git rev-parse --show-toplevel)"
S=.secure-uc
mkdir -p $S/gates $S/logs
fail=0
declare -a results
put() { results+=("{\"check\":\"$1\",\"result\":\"$2\",\"detail\":\"$3\"}"); echo "$2 $1 — $3"; [ "$2" = FAIL ] && fail=1; }

# 1. tests + SpotBugs/FindSecBugs + JaCoCo + spec-check (the project's own mvn verify)
if mvn -B -q verify > $S/logs/gate-$uc-mvn.log 2>&1; then
	put mvn-verify PASS "測試、SpotBugs/FindSecBugs、JaCoCo、spec-check 全過"
else
	why=$(grep -E 'MISSING |Tests run:.*(Failures: [1-9]|Errors: [1-9])|\.java:\[[0-9]|\[ERROR\]   [A-Za-z]+Test\.|BugInstance|Medium:|High:|coverage checks have not been met|Rule violated' $S/logs/gate-$uc-mvn.log | sed 's/^ *//' | sort -u | head -6 | tr '"\n' "' " | cut -c1-400)
	put mvn-verify FAIL "${why:-見 $S/logs/gate-$uc-mvn.log}"
fi

# 2. every approved security requirement has a passing test tagged @SecReq("<id>")
out=$(python3 $S/sec-check.py "$uc" 2>&1); rc=$?
case $rc in 0) put security-reqs PASS "$out";; 3) put security-reqs SKIP "$out";; *) put security-reqs FAIL "$out";; esac

# 3. secrets in the change since the UC started
base=$(cat "$S/state/base-$uc" 2>/dev/null || git rev-list --max-parents=0 HEAD)
files=$( { git diff --name-only "$base" -- src; git ls-files --others --exclude-standard src; } | sort -u | while read -r f; do [ -f "$f" ] && echo "$f"; done)
if [ -z "$files" ]; then
	put secrets SKIP "沒有改動的檔案"
elif command -v gitleaks >/dev/null; then
	if echo "$files" | xargs gitleaks dir --no-banner --redact > $S/logs/gate-$uc-secrets.log 2>&1; then put secrets PASS "gitleaks 沒發現"; else put secrets FAIL "gitleaks 有發現，見 $S/logs/gate-$uc-secrets.log"; fi
elif command -v trivy >/dev/null; then
	tmp=$(mktemp -d); echo "$files" | while read -r f; do mkdir -p "$tmp/$(dirname "$f")"; cp "$f" "$tmp/$f"; done
	if trivy fs --quiet --scanners secret --exit-code 1 "$tmp" > $S/logs/gate-$uc-secrets.log 2>&1; then put secrets PASS "trivy secret 沒發現（$(echo "$files" | wc -l) 檔）"; else put secrets FAIL "trivy 有發現，見 $S/logs/gate-$uc-secrets.log"; fi
	rm -rf "$tmp"
else
	put secrets SKIP "沒有 gitleaks/trivy"
fi

# 4. Semgrep with the project's own rules (offline; rules/ is core)
if ! command -v semgrep >/dev/null || ! ls $S/rules/*.yml >/dev/null 2>&1; then
	put semgrep SKIP "沒有 semgrep 或沒有規則"
else
	java_files=$(echo "$files" | grep -E '^src/main/.*\.java$' || true)
	if [ -z "$java_files" ]; then
		put semgrep SKIP "這次沒有改到 src/main 的 Java"
	elif echo "$java_files" | xargs semgrep scan --metrics=off --disable-version-check --quiet --error --config $S/rules > $S/logs/gate-$uc-semgrep.log 2>&1; then
		put semgrep PASS "規則 $(find $S/rules -name '*.y*ml' -exec grep -hE '^ *- id:' {} + | wc -l) 條（自家＋官方 Java），掃 $(echo "$java_files" | wc -l) 個改動檔，沒有命中"
	else
		put semgrep FAIL "見 $S/logs/gate-$uc-semgrep.log：$(grep -E 'rules\.|^ +[0-9]+┆' $S/logs/gate-$uc-semgrep.log | head -4 | sed 's/^ *//' | tr '"\n' "' " | cut -c1-300)"
	fi
fi

# 5. dependency change → SBOM / CVE check
if ! git diff --quiet "$base" -- pom.xml 2>/dev/null; then
	if trivy fs --quiet --scanners vuln --severity HIGH,CRITICAL --exit-code 1 pom.xml > $S/logs/gate-$uc-sca.log 2>&1; then put sca PASS "pom.xml 有變，trivy 沒有 HIGH/CRITICAL"; else put sca FAIL "見 $S/logs/gate-$uc-sca.log（離線時 trivy DB 可能過期）"; fi
else
	put sca SKIP "pom.xml 沒變"
fi

printf '{"uc":"%s","at":"%s","head":"%s","results":[%s]}\n' "$uc" "$(date -Iseconds)" "$(git rev-parse --short HEAD)" "$(IFS=,; echo "${results[*]}")" > $S/gates/$uc.json
exit $fail
