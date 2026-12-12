# defaults.md — 預設決定表（law）

AI 遇到下面這些問題**照表做、不要問人**。表上沒有、而且會影響對外行為或資安的，才停下來問，並把問題記在 `.dev/drafts/<uc>/questions.md`。

## 1. 專案決定

| 問題 | 預設 |
|---|---|
| 版本 | 沿用 pom.xml 現有版本；不新增第三方套件（真的需要就問，SBOM 關卡會掃）|
| 資料庫變更 | Flyway，新檔 `src/main/resources/db/migration/V<下一號>__<英文說明>.sql`；不改舊檔 |
| 資料存取 | 沿用專案現有寫法（JdbcTemplate／JPA repository），參數一律用 `?` 綁定 |
| 錯誤顯示 | HTML 表單錯誤：200 重顯表單＋訊息；權限不足：403；找不到：404；訊息文字照規格 interfaceContract |
| 稽核 | 用專案既有的稽核元件（例如 `AuditService`）；事件名稱照規格；detail 不放任何密碼或 token |
| 設定 | `application.properties` 加新鍵要有預設值與英文註解；開關預設照規格 |
| 測試 | 碰資料庫用專案既有的整合測試寫法（例如自訂的 `@IntegrationTest`＋Testcontainers）；功能案例照專案的標記慣例（例如 `@SpecCase`）；安全需求標 `@SecReq`（放 `src/test/java/com/example/security/`，換成你的套件）|
| 命名 | 類別英文、照套件分功能；訊息中文 |
| commit | 一個 use case 一個 commit 為原則；訊息寫做了什麼 |

## 2. 安全的預設寫法（paved road）

以下是通用做法（出自 ASVS L2），**不用等威脅模型提出來就照做**：

1. **密碼**：一律用專案的 `PasswordEncoder` bean 編碼與比對；密碼變數不進 log、不進 model、不進稽核 detail、不進例外訊息。
2. **CSRF**：Spring Security 預設的 CSRF 不准關；表單用 `th:action` 讓 token 自動帶上。
3. **敏感頁面**：輸入密碼或顯示敏感資料的頁面，回應加 `Cache-Control: no-store`。
4. **先檢查再寫入**：檢查與寫入在同一個交易裡，並鎖住那一列（`SELECT … FOR UPDATE`，先找專案裡的既有範例）或用條件式／原子 `UPDATE … WHERE …` 判斷影響列數。不准「先讀、交易外再寫」。
5. **身分來源**：「目前是誰」只從 `SecurityContext`／`Authentication` 拿，不從請求參數、隱藏欄位拿。
6. **權限**：伺服器端每個請求都檢查；管理功能有 URL 層加服務層兩道。
7. **認證狀態改變**（登入、改憑證、重設、停用、改角色）：換新 session ID；並評估其他既有 session 是否要失效——要的話，用「每個請求比對帳號的版本號或狀態」的做法（先找專案有沒有類似機制，例如停用帳號的檢查，有就沿用）。
8. **嘗試次數**：會比對祕密的地方（密碼、驗證碼）都要有次數限制；先找專案既有的鎖定機制沿用，不要另做一套。
9. **錯誤訊息**：不洩漏帳號是否存在、不印堆疊。

## 3. 不做的事

- 不關任何關卡、不加 `@Disabled`、不放寬 SpotBugs／Semgrep 規則來過關。
- 不改 law 路徑（見 `.secure-uc/law.txt`）；需要時停下來請人開窗口。
