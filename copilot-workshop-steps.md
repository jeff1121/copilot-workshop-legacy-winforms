# GitHub Copilot 舊專案遷移工作坊步驟

## 1. `/setup-matt-pocock-skills`

完成 Skills 的初始設定。

## 2. `/init`

產生 `.github/copilot-instructions.md`，讓 coding agent 先認識這個專案。

## 3. `/improve-codebase-architecture`

一開始先載入 `/domain-modeling` 和 `/codebase-design` 作為共同詞彙，產出舊專案完整的架構與功能文件，客觀描述專案現況。

## 4. `/grill-with-docs`

針對專案提出釐清問題。

```text
/grill-with-docs
這個舊專案是遷移的完整來源。你的任務是把它的所有功能完整遷移到新架構：每一個畫面、每一個功能、每一個資料操作都要遷移過去，一個都不能漏。

遷移目標：
- WinForms 專案：遷移到 WPF（.NET 10）
- WebForms 專案：遷移到 ASP.NET Core MVC（.NET 10）
依照專案檔案判斷類型：.csproj 裡有 UseWindowsForms 或參考 System.Windows.Forms 的是 WinForms 專案；有 .aspx 頁面和 Web.config 的是 WebForms 專案。只採用對應的那一個目標。

已確定的邊界：
- 舊專案的每一個畫面、功能和資料操作，在新專案裡都要有對應的實作，而且行為相同。行為相同是指資料的讀取與寫入、驗證規則，以及使用者的操作流程都和舊專案一致。不能省略任何功能，也不能只留空殼或 TODO。
- 舊專案是唯讀的遷移來源，不能修改，也不能刪除。
- 從專案檔案或設定檔中找出資料庫連線字串、資料庫名稱、資料表清單和預存程序，直接沿用。不要重新建立資料庫、資料表或預存程序，也不要重新匯入資料。
- 資料庫結構已經存在，必須原樣使用。不可以執行任何 DDL、EF Migrations 或 EnsureCreated。
- 資料存取使用 EF Core DB-first。
- 連線字串放在 appsettings 設定檔裡，不能寫死在程式碼中。
- 新增任何 NuGet 套件之前，先問我。
- 如果是 WinForms 專案，WPF 採用 MVVM 架構。
- 如果是 WinForms 專案，WPF（.NET 10）的樣式使用微軟內建的 Fluent 主題，在 App.xaml 設定 ThemeMode 套用（這個功能目前仍是實驗性質），不要使用第三方 UI 函式庫。
- 如果是 WebForms 專案，ASP.NET Core MVC（.NET 10）前端的外觀必須和 Meta 開源設計系統 Astryx 的元件設計相似。先研究 https://github.com/meta/astryx 的元件設計，整理出元件樣式概念和 CSS 組織方式，再用 MVC 前端自己的樣式實作出來，讓成品看起來像 Astryx 的設計。至少要涵蓋按鈕、表單、表格、導覽列和對話框。不要安裝 Astryx，也不要直接套用它，因為 Astryx 是建立在 React 上的完整元件視覺系統，而這個專案是由伺服器產生 HTML 的 MVC。
- 遷移後的程式碼只能是乾淨的正式程式碼，不能包含任何遷移步驟、教學說明，或描述遷移過程的註解。
- 不要 push 到 main 分支，不要 force push，也不要 merge 任何 PR。所有工作都留在目前的工作分支上，等我審查並同意之後再說。

開始遷移之前，先根據原始碼、GLOSSARY.md，以及 /improve-codebase-architecture 產出的架構審查報告（暫存目錄裡的 architecture-review-<時間戳記>.html），把範圍、資料（資料表、預存程序、連線方式）和畫面（畫面配置與操作流程）不清楚的地方逐一問我。一次只問一題，並附上你建議的答案。全部釐清之後再開始。
```

## 5. `/to-spec`

撰寫重構規格。

## 6. `/to-tickets`

把規格拆成一張張 tickets。

## 7. `/tdd`

先寫測試。
