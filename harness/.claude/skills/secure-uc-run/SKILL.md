---
name: secure-uc-run
description: secure-uc 第 3–5 步：依已核可的安全需求寫負向測試（上鎖）→ 產碼 → 跑關卡到全綠。使用者說「/secure-uc-run <uc>」時使用。
---

# /secure-uc-run <uc>

前提：`.dev/specs/<uc>/security.json` 是 `approved`（人跑過 `law approve`）。不是的話停下來，請使用者先跑 `/secure-uc-threat <uc>`。

## 第 3 步：負向測試（先寫、先紅、再上鎖）

1. 請使用者開窗口：「請輸入 `! .secure-uc/law open 30`」，等他說好。
2. 在安全測試資料夾（`.secure-uc/law.txt` 裡那一行，預設 `src/test/java/com/example/security/`）寫 `<Uc>SecurityTest.java`：
   - 每條安全需求至少一個測試，標 `@SecReq("<id>")`；測的是**壞人操作要失敗**，以及**資料沒有被改**。
   - 用專案既有的整合測試寫法、MockMvc 與真的 Spring Security 過濾鏈，不要 mock 掉權限。
   - 功能規格的驗收案例另寫（照專案的標記慣例，例如 `@SpecCase`；放一般測試資料夾，不屬於 law）。
3. 跑 `mvn -B -q test -Dtest='<Uc>SecurityTest' -Djacoco.skip=true`，確認**全部是紅的**（功能還沒寫）。有綠的要說明為什麼（例如既有機制本來就擋住）。
4. 跟使用者報告測試清單（需求 id → 測試名 → 斷言什麼），請他看一眼後輸入 `! .secure-uc/law close`。關窗口後測試就鎖住了，這個 UC 進入產碼階段。

## 第 4 步：產碼

- 照 `defaults.md` 做，表上有的不要問。真的要問的，先記在 `.dev/drafts/<uc>/questions.md` 再問。
- 同時補功能規格驗收案例的測試。

## 第 5 步：關卡

- 跑 `.secure-uc/gate.sh <uc>`，逐項修到全綠（mvn verify、安全需求測試、密鑰、Semgrep、套件）。
- 關卡紅的時候，只能改產品程式和非 law 的測試。**不准**改 law、加 `@Disabled`、放寬規則；覺得測試或需求本身錯了，停下來跟使用者說，由他開窗口處理。
- 全綠後 commit。你結束對話時 done gate 會自己再跑一次關卡；沒全綠會被擋回來。

## 結束時

報告：改了哪些檔、每條安全需求對到哪個測試、關卡結果、你問了使用者幾次。提醒下一步：**開一個新的 session** 跑 `/secure-uc-review <uc>`。
