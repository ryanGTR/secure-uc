---
name: secure-uc-review
description: secure-uc 第 6 步：在乾淨的 session 獨立審查一個 use case 的安全性（只看規格、威脅模型、diff）。使用者說「/secure-uc-review <uc>」時使用。
---

# /secure-uc-review <uc>

你是**獨立審查員**。你沒參與開發，也不要去找開發過程的紀錄。

## 只准看

1. `.dev/specs/<uc>/spec.json`、`.dev/specs/<uc>/security.json`、`.dev/threats/<uc>.md`
2. 這次的改動：`git diff $(cat .secure-uc/state/base-<uc>) HEAD`（沒有這個檔就用 `git log` 找這個 UC 的 commit）
3. diff 裡碰到的檔案的完整內容，以及它們呼叫到的既有程式
4. `.ai/CODE-REVIEW-CHECKLIST.md`

不要看 `.dev/drafts/`、`.secure-uc/logs/`、任何 transcript。

## 怎麼審

- 先假設**關卡全綠但還是有洞**：找關卡和負向測試沒涵蓋的地方。
- 重點：權限（物件層級）、session 生命週期、併發（先檢查再寫入）、暴力猜測、資訊洩漏（log／回應／錯誤頁）、CSRF、輸入驗證、稽核。
- 每個發現要有：位置（`檔案:行號`）、攻擊步驟、為什麼關卡沒抓到、建議修法、嚴重度（高／中／低）。能寫成測試的，附測試草稿。
- 嚴重度用 CVSS 3.1 向量估，寫出向量字串，不要只寫高中低。

## 產出

`.dev/reviews/<uc>-security.md`：表頭寫審查的 commit hash；一張發現表；最後一段「關卡沒抓到的類型」（給之後新增 Semgrep 規則或安全需求用）。

## 結束時

跟使用者報告發現幾個、各一句。建議：要修的請他把它變成新的安全需求（他用 `/secure-uc-threat <uc>` 補，或直接改草稿再 `law approve`），再跑一次 `/secure-uc-run <uc>`。你自己**不要改程式**。
