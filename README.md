# AwInventory（舊版 WinForms 庫存系統）

淡江大學（TKU）GitHub Copilot 舊系統遷移實作工作坊用的舊版專案。

## 這是什麼

這是一個 以 .NET Framework 4.8 WinForms 寫的庫存管理桌面程式，方案檔是 `AwInventory.sln`。它的用途是當作遷移素材：能開啟、能操作資料、看得到原本的樣子。

## 工作坊要做什麼

學員會用 GitHub Copilot 這類 coding agent，把這個舊系統遷移到 WPF（.NET 10）。遷移的細節由學員和他們的 coding agent 自己決定。

## 分支

| 分支 | 用途 |
|---|---|
| start | 學員做 Lab 的起始版（舊版 WinForms） |
| complete | 給學員比對用的完成版 |
| main | 主分支，與 start 同步 |

測試工具分工：桌面程式（WinForms、WPF）用 FlaUI，網頁（WebForms、MVC）用 Playwright。

## 執行需求

- Windows 10、.NET Framework 4.8、Visual Studio 2017（開啟 `legacy/AwInventory.sln`）
- 本機 SQL Server 2017，已用 Release 附件的 `AdventureWorks-2017-patched.sql` 建好 AdventureWorks 資料庫
- 執行一次 `db/lab-extras.sql`（建立庫存調整用的預存程序）
- 可用 `docs/lab-env-prepare.ps1` 準備環境（安裝工具、設定 sa 與下列環境變數）；執行時會詢問 sa 密碼
- 使用者層級環境變數（設定後要重開 Visual Studio）：

| 變數 | 內容 | 沒設時的預設 |
|---|---|---|
| _DB_HOST | SQL Server 伺服器名稱 | localhost |
| _DB_NAME | 資料庫名稱 | AdventureWorks |
| _DB_USER | 登入帳號 | sa |
| _DB_PASS | 課堂的 sa 密碼 | 無 |
