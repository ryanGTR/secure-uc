#!/usr/bin/env bash
# Download the official Semgrep Java rules into <project>/.secure-uc/rules/semgrep-rules-java.
# They are NOT shipped in this repo: they use the Semgrep Rules License v1.0,
# not an open-source license. Read it before use:
#   https://github.com/semgrep/semgrep-rules/blob/develop/LICENSE
# Usage: scripts/fetch-semgrep-rules.sh <project-dir> [git-ref]
set -euo pipefail
proj=${1:?usage: fetch-semgrep-rules.sh <project-dir> [git-ref]}
ref=${2:-8eb1ac1}   # the commit secure-uc was tested with (2026-12-05)
dest="$proj/.secure-uc/rules/semgrep-rules-java"
[ -d "$proj/.secure-uc" ] || { echo "$proj has no .secure-uc/ (run install.sh first)"; exit 1; }
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
git clone -q --filter=blob:none --no-checkout https://github.com/semgrep/semgrep-rules.git "$tmp/r"
git -C "$tmp/r" checkout -q "$ref" -- java LICENSE
rm -rf "$dest"; mkdir -p "$dest"
# keep rule files only (drop test fixtures such as *.java)
(cd "$tmp/r" && find java -name '*.yaml' -o -name '*.yml') | while read -r f; do
	mkdir -p "$dest/$(dirname "$f")"; cp "$tmp/r/$f" "$dest/$f"
done
cp "$tmp/r/LICENSE" "$dest/LICENSE"
echo "source: semgrep/semgrep-rules @ $(git -C "$tmp/r" rev-parse --short "$ref")" > "$dest/SOURCE.txt"
n=$(find "$dest" -name '*.y*ml' -exec grep -hE '^ *- id:' {} + | wc -l)
semgrep --validate --metrics=off --config "$dest" >/dev/null && echo "OK: $n rules in $dest"
