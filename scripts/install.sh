#!/usr/bin/env bash
# Install the secure-uc harness into an existing Maven + Spring project.
# Usage: scripts/install.sh <project-dir> <test-package-path>
#   e.g. scripts/install.sh ~/work/shop src/test/java/com/acme/shop
# It refuses to overwrite an existing .claude/settings.json or .secure-uc/.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd)
proj=${1:?usage: install.sh <project-dir> <test-package-path>}
pkg=${2:?usage: install.sh <project-dir> <test-package-path>}
cd "$proj"
git rev-parse --show-toplevel >/dev/null || { echo "not a git repo"; exit 1; }
[ -e .secure-uc ] && { echo ".secure-uc/ already exists"; exit 1; }
[ -e .claude/settings.json ] && { echo ".claude/settings.json exists: merge $here/harness/.claude/settings.json by hand"; exit 1; }
mkdir -p .claude/skills
cp "$here/harness/.claude/settings.json" .claude/
cp -r "$here/harness/.claude/skills/"secure-uc-* .claude/skills/
cp -r "$here/harness/.secure-uc" .
cp "$here/harness/defaults.md" .
mkdir -p "$pkg/security"
javapkg=$(echo "${pkg#src/test/java/}" | tr / .)
sed "s/^package com\.example\.security;.*/package $javapkg.security;/" \
	"$here/harness/src/test/java/com/example/security/SecReq.java" > "$pkg/security/SecReq.java"
sed -i "s#src/test/java/com/example#$pkg#g" .secure-uc/law.txt defaults.md .claude/skills/secure-uc-run/SKILL.md
cat "$here/harness/CLAUDE-secure-uc.md" >> CLAUDE.md
mkdir -p .secure-uc/state .secure-uc/logs .secure-uc/gates
printf '.secure-uc/state/\n.secure-uc/logs/\n.secure-uc/gates/\n' >> .gitignore
echo "installed. Next:"
echo "  1. edit .secure-uc/law.txt (the 'law' lines are examples)"
echo "  2. optional: $here/scripts/fetch-semgrep-rules.sh $proj"
echo "  3. git add -A && git commit -m 'add secure-uc harness'"
