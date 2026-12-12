---
title: AI 資安左移開發 harness 設計（v0.2）
type: design
created: 2026-12-10
updated: 2026-12-11
tags: [secure-sdlc, shift-left, harness, claude-code, asvs]
sources:
  - ../harness/（v0.2 的實作）
  - experiment-summary.md（驗證這份設計的 A/B 實驗）
---

# AI 資安左移開發 harness 設計（v0.2）

## v0.2 改了什麼（相對 v0.1）

| # | v0.1 的問題 | v0.2 的改法 |
|---|---|---|
| 1 | 關卡全寫成 Gradle，但 MVP 的目標專案是 Maven；「1 個晚上」會花在換建置工具 | MVP 直接用專案既有的 `mvn verify` 當關卡核心，另外加安全需求、密鑰、Semgrep、套件四項。Gradle 版留到正式化 |
| 2 | law 清單沒有 hook、settings、關卡腳本本身；PreToolUse 只攔 Edit/Write，Bash 繞得過 | 分成 **core**（`.claude/`、`.secure-uc/`、`CLAUDE.md`，AI 永遠不能改）與 **law**（人開窗口才能改）；law guard 也攔 Bash。hook 只是減速帶，真正的邊界是檔案權限（見「已知限制」）|
| 3 | 「並發 N 個錯誤、計數剛好 N」和 `@Version` 樂觀鎖矛盾 | paved road 統一成「檢查與寫入同一交易＋鎖列，或原子 `UPDATE … WHERE`」；測試寫成「超過上限後就擋住」，不寫死次數 |
| 4 | AI 寫完負向測試立刻鎖成 law，弱測試會被保護起來 | 測試在**人開的窗口**裡寫，人看過才關窗口上鎖；人介入從 2 次變 3 次 |
| 5 | 只有設計、沒有數字 | 做成可跑的 harness，並設計 A/B 實驗與隱藏考題（見 `experiment-summary.md`）|
| 6 | ArchUnit／DDD 分層規則套在既有專案會全紅 | MVP 不加；新專案或 DDD 專案再加（defaults.md 的程式結構段）|

## 結論

判斷：值得做，但只做「膠水層」。各站的工具和 skill 都有現成的，市面上缺的是把資安塞進 SDD 每一圈、再加上受監管產業要的治理（職責分離、風險接受、佐證）。

這份 harness 叫 **secure-uc**（暫名），是一組 Claude Code skill＋hook。它做三件事：

1. 每個 use case 一圈：威脅模型 → 安全需求 → 負向測試 → AI 產碼 → 關卡 → 獨立審查，全過才算完成。
2. 每晚在容器裡讓 AI 打整個系統，新洞自動變成新規則提案，人核可後生效。（未實作）
3. 每個版本自動產出稽核佐證報告。（未實作）

不做的事：不自己寫 SAST、SBOM、滲透工具；不讓 AI 在沒有沙箱時拿到全權限。

## 前人做到哪

（同 v0.1，未變）

| 專案 | 做到哪 | 跟本設計的差別 |
|---|---|---|
| anthropics/defending-code-reference-harness | /threat-model、/vuln-scan、/triage、/patch ＋ gVisor 沙箱掃描 | 對「已寫好的程式」體檢；不管開發循環、沒有規格、關卡、稽核報告 |
| Fission-AI/OpenSpec | 給 AI coding agent 的 SDD 流程 | 只管規格和產碼，沒有資安 |
| elementalsouls/Claude-BugHunter | 85 個紅隊 skill| 只管攻擊；autopilot 用 bypassPermissions，不能直接用 |
| [TeddyChen/ai-coding-exercise-skills-uc](https://gitlab.com/TeddyChen/ai-coding-exercise-skills-uc) | SDD＋law/hook＋Gate，每個 use case 一圈 | 有循環、有鎖，沒有資安站，綁 DDD/ES。**本專案的流程骨架參考它** |

## 每個 use case 一圈（v0.2 已實作）

| 步 | 指令 | 誰 | 產出 | 擋什麼 |
|---|---|---|---|---|
| 1 小威脅模型 | `/secure-uc-threat <uc>` | AI 起草 | `.dev/drafts/<uc>/threats.md`：資料流、信任邊界、STRIDE 每類至少一列、ASVS 菜單補漏 | 沒想到的攻擊面 |
| 2 安全需求定案 | `! .secure-uc/law approve <uc>` | **人拍板** | `.dev/specs/<uc>/security.json`（approved），每條對 ASVS | 「功能對了、但不安全」|
| 3 負向測試 | `/secure-uc-run <uc>` 前段 | AI 在人開的窗口裡寫，先跑全紅，**人看過才上鎖** | `src/test/java/.../security/*SecurityTest.java`，每條需求標 `@SecReq` | 需求寫了沒人驗 |
| 4 產碼 | `/secure-uc-run <uc>` 中段 | AI，照 `defaults.md` | 程式碼＋功能測試 | — |
| 5 關卡 | `.secure-uc/gate.sh <uc>`；Stop hook 自己重跑 | 機器 | `.secure-uc/gates/<uc>.json`（只是紀錄，done gate 不採信）| 漏洞、密鑰、帶毒套件 |
| 6 獨立審查 | 新 session：`/secure-uc-review <uc>` | 乾淨 session＋人 | `.dev/reviews/<uc>-security.md` | 同一個 AI 的盲點 |

關卡內容（v0.2，Maven 版）：

| 檢查 | 工具 | 範圍 |
|---|---|---|
| 測試＋白箱＋覆蓋＋規格合規 | 專案既有的 `mvn verify`（JUnit、SpotBugs＋FindSecBugs、JaCoCo、spec-check）| 全專案 |
| 安全需求 | `.secure-uc/sec-check.py` | 每條 approved 需求都有 `@SecReq` 測試且通過 |
| 密鑰 | gitleaks；沒裝時用 `trivy fs --scanners secret` | 這個 UC 開始後改動的檔案 |
| Semgrep | 自家離線規則 `.secure-uc/rules/`（密碼進 log、SQL 串接、關 CSRF、密碼進 model）；可選加官方 Java 規則（`scripts/fetch-semgrep-rules.sh` 下載）| 改動的 `src/main` Java 檔 |
| 套件 | `trivy fs --scanners vuln`（HIGH/CRITICAL）| pom.xml 有變才跑 |

## law 與 core

| 類別 | 路徑 | 誰能改 |
|---|---|---|
| core | `.claude/`、`.secure-uc/`（hook、關卡、規則、law 清單、狀態）、`CLAUDE.md` | 只有人，在 Claude Code 外面 |
| law | `.dev/specs/`、`.dev/threats/`、`.dev/requirement/`、`src/test/.../security/`、`src/test/.../support/`、`tools/spec-check/`、`pom.xml`、`spotbugs-exclude.xml`、`defaults.md` | AI 只能在人開的窗口裡改（`! .secure-uc/law open`），每次都記 log |

兩個 hook：

- **law guard**（PreToolUse：Edit、Write、MultiEdit、NotebookEdit、Bash）：改 core 一律擋；改 law 要窗口開著。Bash 看到 law 路徑加上任何會寫檔的動作（重導、`sed -i`、`mv`、`git checkout`…）就擋；AI 執行窗口腳本或偽造窗口檔也擋。
- **done gate**（Stop）：有 UC 在產碼階段時，AI 想結束就重跑整個關卡；紅就擋回去並逐項說明，連續 3 次紅才放人接手（避免無限迴圈）。

## 補強五個缺點（v0.1 原表，標上 v0.2 狀態）

| 缺點 | 補強做法 | v0.2 |
|---|---|---|
| 1 檢查員被弱化 | law＋core＋hook；每週反向驗證（埋已知洞，關卡沒抓到就算關卡壞）| law/core/hook ✅；反向驗證已用在計分器校正，關卡的每週反向驗證未做 |
| 2 職責分離 | 產碼與審查分開 session／模型；上線前人簽核 | 審查用乾淨 session ✅；不同模型、簽核未做 |
| 3 例外與風險接受 | `risk-acceptance/` 一案一檔、過期變紅 | `security.json` 的 `acceptedRisks` 欄位 ✅；過期機制未做 |
| 4 密鑰外洩 | 關卡加 gitleaks／pre-commit | 關卡 ✅（trivy 代替）；pre-commit 未做 |
| 5 上線後沒人看 | SBOM 存檔、每天比對 KEV | 未做 |

## defaults.md 與 paved road

`defaults.md` 是預設決定表：版本、資料庫變更、錯誤格式、稽核、測試、命名。目標是把先前一次 SDD 實驗中 21 次的人工拍板砍掉一半以上。

paved road（安全的預設寫法，出自 ASVS L2 通用條目）：密碼只走 `PasswordEncoder`、不准關 CSRF、敏感頁 `no-store`、先檢查再寫入要同交易鎖列或原子更新、身分只從 SecurityContext 拿、認證狀態改變要換 session ID 並評估讓其他 session 失效、比對祕密要有次數限制、錯誤訊息不洩漏帳號是否存在。

## 每晚與每版本（未實作，同 v0.1）

- 每晚：podman rootless 起當天的系統，找洞 agent 也在隔離網段；驗證 agent 重現；judge 用 CVSS 計算器；確認的洞 → 回歸測試＋寫成 Semgrep 規則提案，人在窗口合併。
- 每版本：`/threat-model` bootstrap 全系統複查；產出佐證報告；人簽核。

## v0.3 候選：重構（A/B 實驗跑完再做）

為什麼要補：重構是最容易「默默把防線搬丟」的時候（把檢查搬出交易、把兩道權限「整理」成一道），功能測試照樣全綠。現在不加，是因為會多一個實驗變因。

**時機**

| 時機 | 做什麼 |
|---|---|
| 每圈第 5 步全綠之後、commit 前 | 小整理：改名、抽方法、去重複 |
| 威脅模型發現既有防護散在各處 | 先開獨立的重構 UC 集中防護，再加功能 |
| 審查發現洞是結構造成的 | 獨立的重構 UC，不跟功能混在同一 commit |

不准重構：關卡紅燈時、law 窗口開著時。

**準則**

1. 行為不變：測試一行都不改；要改測試就是改需求，走 law 窗口。
2. 資安不變量不能被搬丟：每個 UC 一張不變量清單（交易邊界、身分來源、兩道權限、密碼流向），重構時逐條對。
3. 單獨 commit，標 `refactor:`；審查只問「行為有沒有變」。
4. 單調性：重構後負向測試數不減、SpotBugs／Semgrep 發現不增（`gate.sh --refactor` 記下重構前的數字比對）。

**前人（2026-12-11 /prior-art）**：沒有現成的「重構＋資安不變量」skill。

- SCAFFOLD-CEGIS（arXiv 2603.08520）：AI 反覆改進程式，GPT-4o 10 輪後 43.7% 漏洞變多；**加 SAST 關卡反而讓沒被發現的退化從 12.5% 升到 20.8%**，因為靜態規則抓不到「防禦邏輯被刪掉」。解法是把資安關鍵元素設成硬性約束（semantic anchoring），並保證每輪資安不退步（safety monotonicity），退化率降到 2.1%。只讀了摘要。→ 支持準則 2、4；我們的 law 負向測試就是硬性約束。
- Security Degradation in Iterative AI Code Generation（arXiv 2506.11022，IEEE-ISTAS 2025）：5 輪改進後嚴重漏洞多 37.6%，主張每輪之間要有人驗證。→ 支持準則 3。
- claude-code-refactoring-plugin（GitHub，1 星）：一次只做一個轉換，但行為不變靠模型自己回報，沒有資安檢查。不用。

**實作**：`secure-uc-refactor` skill（內部可先叫 `/simplify` 找機會，再套準則 2、4）＋ `gate.sh --refactor`。過渡期組合：`/simplify` → `gate.sh` → `/security-review` → 單獨 commit。

**會改變判斷的情況**：A/B 實驗中，harness 版的負向測試沒擋住審查找到的洞 → 先修測試這一站，不急著做重構 skill。

## 已知限制

- **hook 不是安全邊界**。law guard 用字串比對攔 Bash，寫得夠繞（變數拼路徑、寫一支腳本再執行）一定繞得過。真正的邊界是：AI 用另一個系統帳號跑，law／core 檔案對它唯讀。正式導入時要做這一步。
- 反向驗證目前只用在計分器，關卡本身還沒有定期埋洞測試。
- ASVS 菜單是憑記憶的濃縮版，正式稽核前要對原文；用的是 4.0.3，改 5.0 要重新對照。

## 落地步驟（v0.2）

1. ✅ 做成 harness（`../harness/`），在副本上驗證 law guard 13 個情境、done gate 紅擋綠放。
2. ⏳ **A/B 實驗**：同一個起點、同一份「只有功能」的改密碼規格，baseline（照原本 SDD 流程）vs harness（走 secure-uc 一圈），用隱藏的功能 10 題＋資安 12 題計分，記人介入次數與時間。見 `experiment-summary.md`。
3. 數字好看：補每晚滲透、反向驗證排程。
4. 最後：佐證報告、風險接受到期、簽核。

## 什麼情況會改變這個判斷

- A/B 結果 harness 資安分數沒有明顯高於 baseline → 先檢討威脅模型這一站，不要繼續疊工具。
- harness 資安分數高，但幾乎都來自 paved road（`defaults.md`）而不是威脅模型 → 這套的價值是「安全模板」，威脅模型可以縮小成檢查表。
- 人介入超過 6 次或一圈超過 2 小時 → 流程太重，要砍步驟。

## See Also

- `experiment-summary.md` — A/B 實驗設計與結果
- `../harness/` — v0.2 實作
