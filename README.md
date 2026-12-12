# secure-uc

給 AI coding agent（Claude Code）用的**資安左移 harness**：把「威脅模型 → 資安需求 → 負向測試 → 產碼 → 關卡 → 獨立審查」放進每個 use case 的開發循環，並用 hook 強制執行。

> 一句話：AI 寫的程式已經很安全了；這套做法讓它在**換人、換模型、被稽核**時，還證明得出它安全。

- 設計：[docs/design.md](docs/design.md)
- A/B 實驗結果：[docs/experiment-summary.md](docs/experiment-summary.md)

## 每個 use case 一圈

| 步 | 指令 | 誰 | 產出 |
|---|---|---|---|
| 1 | `/secure-uc-threat <uc>` | AI 起草 | 威脅模型（資料流、信任邊界、STRIDE）＋資安需求草稿（對 ASVS） |
| 2 | `! .secure-uc/law approve <uc>` | **人拍板** | 核可的威脅模型、`security.json`（含人簽名的已接受風險） |
| 3–5 | `/secure-uc-run <uc>` | AI（寫測試時人開關窗口） | 負向測試（人看過後上鎖）→ 程式 → 關卡全綠 |
| 6 | 新 session：`/secure-uc-review <uc>` | 乾淨 session＋人 | 資安審查紀錄 |

兩個 hook：

- **law guard**（PreToolUse）：需求、威脅模型、資安測試、關卡設定是「law」，AI 只能讀；人開窗口（`! .secure-uc/law open 30`）才能改，每次都記 log。hook 本身與關卡是「core」，AI 永遠不能改。
- **done gate**（Stop）：產碼階段 AI 想結束時，自動重跑關卡；沒全綠就擋回去。

關卡（`.secure-uc/gate.sh`）：專案的 `mvn verify`（測試、SpotBugs＋FindSecBugs、JaCoCo）＋每條資安需求都有通過的 `@SecReq` 測試＋密鑰掃描（gitleaks／trivy）＋Semgrep＋相依套件 CVE（pom.xml 有變才跑）。

## 環境需求

- Claude Code
- 一個 git 管理的 Maven＋Spring Boot 專案（目前只支援這種）
- JDK、Maven、Python 3、bash
- 選用：semgrep、gitleaks 或 trivy（沒裝的檢查會 SKIP）

## 安裝

```bash
git clone <this repo> ~/secure-uc
~/secure-uc/scripts/install.sh <你的專案> src/test/java/<你的套件路徑>
# 選用：官方 Semgrep Java 規則（授權見下方）
~/secure-uc/scripts/fetch-semgrep-rules.sh <你的專案>
```

裝完後：

1. 打開 `.secure-uc/law.txt`，把 `law` 那幾行換成你專案實際的路徑。
2. 視需要調整 `defaults.md`（預設決定表＋安全的預設寫法），它寫得越貼近你的專案，AI 問你的次數越少。
3. commit。

## 結構

```
harness/
├── .claude/settings.json      兩個 hook
├── .claude/skills/            /secure-uc-threat、/secure-uc-run、/secure-uc-review
├── .secure-uc/
│   ├── law, law.txt           窗口腳本、law／core 清單
│   ├── hooks/                 law-guard.py、done-gate.py
│   ├── gate.sh, sec-check.py  關卡
│   ├── rules/                 自家 Semgrep 規則（4 條）
│   ├── asvs-menu.md           ASVS 4.0.3 濃縮菜單
│   └── templates/             威脅模型、security.json 範本
├── defaults.md                預設決定表＋paved road
├── CLAUDE-secure-uc.md        附加到專案 CLAUDE.md 的段落
└── src/test/java/.../SecReq.java
scripts/
├── install.sh
└── fetch-semgrep-rules.sh
```

## 已知限制

- **hook 不是安全邊界**：law guard 用字串比對攔 Bash，刻意繞一定繞得過。正式使用時，讓 AI 用另一個系統帳號跑，law／core 檔案對它唯讀。
- hook 是 Claude Code 專用的。換用其他 agent 時，文件（威脅模型、需求、測試標註）照樣能用，但「鎖」要另外搬到 pre-commit／CI。
- ASVS 菜單是濃縮版（4.0.3），正式稽核前請對照原文。

## 致謝與差異

流程骨架（每個 use case 跑一圈、用 law 檔＋hook 鎖住 AI 不能改的東西、Gate 關卡）參考 Teddy Chen 的 [ai-coding-exercise-skills-uc](https://gitlab.com/TeddyChen/ai-coding-exercise-skills-uc)，以及他的課程。本專案的程式與文件是獨立撰寫的。

本專案多做的：

- 資安這一站：威脅模型 → 對 ASVS 的資安需求 → 先紅後鎖的負向測試 → 人簽名的已接受風險
- law／core 分層、law guard 也攔 Bash
- 資安關卡：Semgrep、密鑰、SCA
- 用隱藏考卷做 A/B 實驗量化效果

官方 Semgrep 規則（選用）來自 [semgrep/semgrep-rules](https://github.com/semgrep/semgrep-rules)，採 Semgrep Rules License v1.0，**不包含在本 repo**，由 `fetch-semgrep-rules.sh` 在你的電腦上下載；使用前請自行閱讀其授權。

## 授權

MIT，見 [LICENSE](LICENSE)。
