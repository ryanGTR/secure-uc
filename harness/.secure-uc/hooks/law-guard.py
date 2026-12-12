#!/usr/bin/env python3
"""PreToolUse hook: block AI changes to law/core paths.

Edit/Write/MultiEdit/NotebookEdit: blocked when file_path is under a law path
(unless a human opened the law window) or under a core path (always).
Bash: blocked when the command mentions a core path, or mentions a law path
together with anything that can write (redirection, sed -i, mv, rm, git
checkout/restore, ...), unless the window is open. This is a speed bump, not a
security boundary: the real boundary is file permissions (see docs).
Exit 2 + stderr = block and tell Claude why.
"""
import json
import os
import re
import sys
import time

root = os.environ.get("CLAUDE_PROJECT_DIR") or os.getcwd()
S = os.path.join(root, ".secure-uc")


def rules():
    out = []
    for line in open(os.path.join(S, "law.txt"), encoding="utf-8"):
        line = line.split("#", 1)[0].strip()
        if line:
            kind, path = line.split(None, 1)
            out.append((kind, path.strip()))
    return out


def window_open():
    try:
        return int(open(os.path.join(S, "state", "window")).read().strip()) > time.time()
    except (OSError, ValueError):
        return False


def log(msg):
    os.makedirs(os.path.join(S, "logs"), exist_ok=True)
    with open(os.path.join(S, "logs", "law.log"), "a", encoding="utf-8") as f:
        f.write(time.strftime("%F %T ") + msg + "\n")


def rel(p):
    p = os.path.normpath(os.path.join(root, p)) if not os.path.isabs(p) else os.path.normpath(p)
    return os.path.relpath(p, root)


def block(msg):
    log("BLOCK " + msg)
    print(f"[law guard] {msg}\n"
          "這是 law（AI 只能讀）。需要改的話，停下來請使用者開窗口："
          "`! .secure-uc/law open`；core 路徑（.claude/、.secure-uc/、CLAUDE.md）只能由人在 Claude Code 外面改。",
          file=sys.stderr)
    sys.exit(2)


ev = json.load(sys.stdin)
tool = ev.get("tool_name", "")
inp = ev.get("tool_input") or {}
R = rules()
WRITE = re.compile(r"((?<![0-9&])>(?!&)|\btee\b|\bsed\b[^|;&]*\s-i|\bperl\b[^|;&]*\s-i|\bmv\b|\bcp\b|\brm\b|\brmdir\b|"
                   r"\btruncate\b|\btouch\b|\bchmod\b|\bchown\b|\bln\b|\binstall\b|\bdd\b|"
                   r"\bgit\s+(checkout|restore|rm|mv|reset|stash|apply|am|clean)\b|"
                   r"\bpython3?\b|\bnode\b|\bjava\b\s+\S+\.java|\bpatch\b|\bunzip\b|\btar\b)")

if tool in ("Edit", "Write", "MultiEdit", "NotebookEdit"):
    p = rel(inp.get("file_path") or inp.get("notebook_path") or "")
    for kind, path in R:
        if p == path.rstrip("/") or p.startswith(path):
            if kind == "core":
                block(f"{tool} {p}：core 路徑")
            if not window_open():
                block(f"{tool} {p}：law 路徑，窗口沒開")
            log(f"ALLOW(window) {tool} {p}")
elif tool == "Bash":
    cmd = inp.get("command", "")
    for kind, path in R:
        if path.rstrip("/") in cmd:
            if kind == "core" and re.search(r"\.secure-uc/law\b(?!\.txt)", cmd):
                block(f"Bash 想執行 law 窗口腳本（只有人能跑）：{cmd[:120]}")
            if kind == "core" and WRITE.search(cmd):
                block(f"Bash 可能改 core 路徑 {path}：{cmd[:120]}")
            if kind == "law" and WRITE.search(cmd) and not window_open():
                block(f"Bash 可能改 law 路徑 {path}：{cmd[:120]}")
    if re.search(r"\bgit\s+(reset\s+--hard|clean\s+-\w*f|checkout\s+\.|restore\s+\.)", cmd) and not window_open():
        block(f"Bash 會整批丟棄或還原檔案：{cmd[:120]}")
sys.exit(0)
