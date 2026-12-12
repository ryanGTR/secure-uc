---
name: secure-uc-threat
description: secure-uc 第 1 步：替一個 use case 起草小威脅模型與安全需求候選，交給人核可。使用者說「/secure-uc-threat <uc>」「做威脅模型」時使用。
---

# /secure-uc-threat <uc>

你是威脅模型的**起草人**，不是拍板的人。產出放在草稿區，人核可後才生效。

## 讀什麼

1. `.dev/specs/<uc>/spec.json`（功能規格）
2. 這個功能會碰到的既有程式：找登入／權限設定（`SecurityConfig`）、相關 controller／service、資料表 migration、既有的類似機制。每個「現有防護」都要附 `檔案:行號`，沒看到原始碼就寫「未確認」。
3. `.secure-uc/asvs-menu.md`、`defaults.md`
4. 其他相關規格（login、account-admin…）中提到的既有行為

## 產出（只寫在 `.dev/drafts/<uc>/`）

1. `.dev/drafts/<uc>/threats.md`：照 `.secure-uc/templates/threats.md` 填。
   - STRIDE 每類至少一列，**具體到端點與參數**（例如「已登入的 A 在 POST /x 帶 userId=B」），不要寫「可能被攻擊」這種空話。
   - 第 4 節「從菜單補漏」必做：逐條掃菜單。
2. `.dev/drafts/<uc>/security.json`：照 `.secure-uc/templates/security.json`。
   - id 用規格的 casePrefix 加 `-S01`、`-S02`…（例：`PWD-S01`）。
   - 每條要**可測**：寫得出一個「壞人操作 → 系統應該怎麼擋」的負向測試。
   - 決定不做的寫進 `acceptedRisks`，`decidedBy` 留給人填。
   - 已經是功能規格驗收案例的，不要重複列。

## 結束時

用一張表跟使用者報告：安全需求幾條（各一句）、建議不做的幾條、你不確定要人拍板的幾點。最後提示：

> 看過沒問題就輸入 `! .secure-uc/law approve <uc>`，要改就直接跟我說。

不要自己執行 approve（law guard 也會擋）。
