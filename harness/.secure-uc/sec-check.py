#!/usr/bin/env python3
"""Every approved security requirement of <uc> must have a passing test.

Reads .dev/specs/<uc>/security.json; finds test methods annotated
@SecReq("<id>") under src/test/java; checks they passed in the latest
target/surefire-reports. Exit 0 ok, 1 missing/failing, 3 nothing to check.
"""
import glob
import json
import os
import re
import sys
import xml.etree.ElementTree as ET

uc = sys.argv[1]
spec = f".dev/specs/{uc}/security.json"
if not os.path.exists(spec):
    print(f"沒有 {spec}（還沒核可安全需求）")
    sys.exit(3)
j = json.load(open(spec, encoding="utf-8"))
if j.get("status") != "approved":
    print(f"{spec} 不是 approved")
    sys.exit(3)
ids = [r["id"] for r in j["requirements"]]
tests = {}  # id -> [(class, method)]
for f in glob.glob("src/test/java/**/*.java", recursive=True):
    src = open(f, encoding="utf-8").read()
    cls = os.path.basename(f)[:-5]
    for vals, meth in re.findall(r'@SecReq\(\{?([^)}]*)\}?\)\s*(?:@\w+(?:\([^)]*\))?\s*)*void\s+(\w+)', src):
        for v in re.findall(r'"([^"]+)"', vals):
            tests.setdefault(v, []).append((cls, meth))
passed = {}
for f in glob.glob("target/surefire-reports/TEST-*.xml"):
    for tc in ET.parse(f).getroot().iter("testcase"):
        ok = not any(c.tag in ("failure", "error", "skipped") for c in tc)
        passed[(tc.get("classname").split(".")[-1], tc.get("name").split("(")[0])] = ok
missing = [i for i in ids if i not in tests]
failing = [i for i in ids if i in tests and not all(passed.get(t, False) for t in tests[i])]
unknown = sorted(set(tests) - set(ids))
if missing or failing or unknown:
    msg = []
    if missing:
        msg.append("沒有測試：" + ", ".join(missing))
    if failing:
        msg.append("測試沒過或沒跑：" + ", ".join(failing))
    if unknown:
        msg.append("測試標了不存在的需求：" + ", ".join(unknown))
    print("；".join(msg))
    sys.exit(1)
print(f"{len(ids)} 條安全需求都有測試且通過")
