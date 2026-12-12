#!/usr/bin/env python3
"""Stop hook: while a UC is active, Claude may only stop when the gate is green.

It reruns .secure-uc/gate.sh itself and never trusts gates/<uc>.json, which the
AI could write. Green -> the UC is finished (state/active removed). Red -> exit 2
with the failing items, so Claude keeps working. After 3 red stops in a row it
lets Claude stop anyway (so a human can step in) and records that.
"""
import json
import os
import subprocess
import sys
import time

root = os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()
S = os.path.join(root, ".secure-uc")
active = os.path.join(S, "state", "active")
strikes = os.path.join(S, "state", "red-stops")


def log(msg):
    os.makedirs(os.path.join(S, "logs"), exist_ok=True)
    with open(os.path.join(S, "logs", "done-gate.log"), "a", encoding="utf-8") as f:
        f.write(time.strftime("%F %T ") + msg + "\n")


json.load(sys.stdin)
if not os.path.exists(active):
    sys.exit(0)
uc = open(active).read().strip()
p = subprocess.run(["bash", os.path.join(S, "gate.sh"), uc], cwd=root, capture_output=True, text=True)
summary = p.stdout.strip().splitlines()
if p.returncode == 0:
    os.remove(active)
    if os.path.exists(strikes):
        os.remove(strikes)
    open(os.path.join(S, "state", f"green-{uc}"), "w").write(time.strftime("%F %T"))
    log(f"GREEN {uc}")
    print(f"[done gate] {uc} 關卡全綠，這個 use case 完成。下一步：開新 session 跑 /secure-uc-review {uc}。")
    sys.exit(0)
n = int(open(strikes).read()) + 1 if os.path.exists(strikes) else 1
open(strikes, "w").write(str(n))
log(f"RED {uc} strike {n}: " + " | ".join(l for l in summary if "FAIL" in l))
if n >= 3:
    log(f"GIVE-UP {uc}: 3 red stops, handing over to human")
    print(f"[done gate] 連續 3 次關卡紅，先停下來交給人。紅的項目：\n" + "\n".join(summary))
    sys.exit(0)
print(f"[done gate] {uc} 還不能結束（第 {n} 次紅）。關卡結果：\n" + "\n".join(summary) +
      "\n請修到全綠。不准改 law（測試、規格、關卡設定）來過關。", file=sys.stderr)
sys.exit(2)
