
## secure-uc 開發循環（本專案強制）

每個 use case 都走一圈，**關卡全綠＋獨立審查**才算完成：

| 步 | 指令 | 誰 | 產出 |
|---|---|---|---|
| 1 | `/secure-uc-threat <uc>` | AI 起草 | `.dev/drafts/<uc>/threats.md`、`security.json` |
| 2 | `! .secure-uc/law approve <uc>` | **人拍板** | `.dev/threats/<uc>.md`、`.dev/specs/<uc>/security.json`（approved）|
| 3–5 | `/secure-uc-run <uc>` | AI（寫測試時人開關窗口）| 負向測試（上鎖）→ 程式 → `.secure-uc/gate.sh <uc>` 全綠 |
| 6 | 新 session：`/secure-uc-review <uc>` | 另一個乾淨 session＋人 | `.dev/reviews/<uc>-security.md` |

- **law**（AI 只能讀）：見 `.secure-uc/law.txt`。hook 會擋；要改請使用者開窗口 `! .secure-uc/law open`。
- **done gate**：產碼階段你想結束時，hook 會重跑關卡；沒全綠會被擋回來。
- 預設決定照 `defaults.md`，不要問人；安全需求的菜單在 `.secure-uc/asvs-menu.md`。
