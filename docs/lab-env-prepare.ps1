# lab-env-prepare.ps1
# 用途：準備「GitHub Copilot 舊系統遷移實作工作坊」的 Lab 環境（僅適用 Windows 10／11）。
# 兩個舊版 repo（copilot-workshop-legacy-winforms、copilot-workshop-legacy-webforms）使用同一支腳本，內容完全相同。
#
# 做的事（已安裝的會略過）：
#   1. 用 winget 安裝缺少的工具：Git、.NET 10 SDK、VS Code、PowerShell 7（Playwright 瀏覽器安裝需要 pwsh）。
#   2. 安裝 VS Code 擴充套件：C# Dev Kit、GitHub Copilot Chat。
#   3. 詢問 sa 密碼（輸入時不會顯示；請向講師取得）。
#   4. 檢查本機 SQL Server 的 sa 能不能用這組密碼連線。不能連線時，若目前帳號有權限，才會
#      （必要時）開啟混合驗證並重啟 SQL Server 服務，再把 sa 設成這組密碼並啟用；沒有權限就停下來，請講師協助。
#   5. 把連線用的環境變數寫到 User 層級（也設到目前的 PowerShell）：
#        _DB_HOST=localhost、_DB_NAME=AdventureWorks、_DB_USER=sa、_DB_PASS=你輸入的 sa 密碼
#      設定後要關閉並重開 Visual Studio，新的環境變數才會生效。
#   6. 檢查 AdventureWorks 資料庫與 uspLab 預存程序是否已建立；沒建立只會提示，不會替你建立。
# 不安裝 Docker，也不建立資料庫：教室電腦預裝 SQL Server（Windows 原生版），建庫與 db\lab-extras.sql 請依 README 執行。
# 不需要「以系統管理員身分」開啟 PowerShell；不需要改系統的執行原則。
# 若某個步驟需要權限而目前帳號沒有（例如安裝工具、修改 SQL Server 驗證），腳本會提示請講師協助。
# 任何步驟失敗時以非 0 結束碼結束。
#
# 執行方式（在 repo 根目錄開啟 PowerShell）：
#   powershell -ExecutionPolicy Bypass -File docs\lab-env-prepare.ps1
# -ExecutionPolicy Bypass 只對這次執行有效。SQL Server 是具名實例時，加上 -DbHost：
#   powershell -ExecutionPolicy Bypass -File docs\lab-env-prepare.ps1 -DbHost .\SQLEXPRESS
#
# 沒有 winget 時的手動安裝備案：
#   Git              https://git-scm.com/download/win
#   .NET 10 SDK      https://dotnet.microsoft.com/download/dotnet/10.0（請選 SDK，不是 Runtime）
#   VS Code          https://code.visualstudio.com/
#   PowerShell 7     https://aka.ms/powershell-release?tag=stable
#   擴充套件         在 VS Code 的擴充功能搜尋「C# Dev Kit」與「GitHub Copilot Chat」

param(
    [string]$DbHost = 'localhost'
)

$ErrorActionPreference = 'Stop'

function Write-Step($msg) { Write-Host "==> $msg" -ForegroundColor Cyan }
function Write-Ok($msg)   { Write-Host "    $msg" -ForegroundColor Green }
function Write-Warn($msg) { Write-Host "    $msg" -ForegroundColor Yellow }
function Fail($msg)       { Write-Host "錯誤：$msg" -ForegroundColor Red; exit 1 }

# 連線設定（lab 用的固定值；密碼在執行時詢問，不寫在腳本裡）
$LabDatabase = 'AdventureWorks'
$LabUser     = 'sa'

# 沒有權限時給學員看的提示
$AskInstructor = '請講師協助設定 SQL Server 驗證與 sa。'

# 詢問密碼（輸入時不顯示）；空字串會重新詢問，連續 3 次都是空的就停下
function Read-LabPassword($User) {
    for ($i = 0; $i -lt 3; $i++) {
        $secure = Read-Host "請輸入 SQL Server $User 的密碼（輸入時不會顯示）" -AsSecureString
        $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try { $plain = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
        if ($plain) { return $plain }
        Write-Warn '密碼不能是空的，請重新輸入。'
    }
    Fail "沒有輸入密碼。請向講師取得 $User 的密碼後重新執行。"
}

# 收集安裝失敗的項目，最後一起回報
$Failures = New-Object System.Collections.Generic.List[string]

# winget「已安裝／沒有可用的更新」結束碼，視為成功
$WINGET_ALREADY_INSTALLED = -1978335189

# 安裝 winget 套件；$isInstalled 是檢查「是否已安裝」的 scriptblock
function Install-WingetPackage($id, $name, [scriptblock]$isInstalled) {
    Write-Step "安裝 $name"
    if (& $isInstalled) {
        Write-Ok "$name 已安裝，略過"
        return
    }
    if (-not $script:HasWinget) {
        $Failures.Add("$name（找不到 winget）")
        Write-Warn "找不到 winget，無法安裝 $name，請依檔頭的連結手動安裝，或請講師協助。"
        return
    }
    winget install --id $id --exact --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne $WINGET_ALREADY_INSTALLED) {
        $Failures.Add("$name（winget 結束碼 $LASTEXITCODE）")
        Write-Warn "$name 安裝失敗（winget 結束碼 $LASTEXITCODE）。可能是目前帳號沒有安裝權限，請講師協助，或依檔頭的連結手動安裝。"
        return
    }
    Write-Ok "$name 安裝完成"
}

# 找出 VS Code 的 code.cmd：剛裝完的 code 還不在這個 session 的 PATH，所以也找預設安裝位置
function Find-Code {
    $cmd = Get-Command code -ErrorAction SilentlyContinue
    if ($cmd) { return $cmd.Source }
    $candidates = @()
    if ($env:LOCALAPPDATA)  { $candidates += Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin\code.cmd' }
    if ($env:ProgramFiles)  { $candidates += Join-Path $env:ProgramFiles 'Microsoft VS Code\bin\code.cmd' }
    foreach ($c in $candidates) { if (Test-Path $c) { return $c } }
    return $null
}

# 安裝 VS Code 擴充套件（已安裝則略過）；失敗只提示，不讓整支腳本失敗
function Install-VsCodeExtension($id, $name) {
    Write-Step "安裝 VS Code 擴充套件：$name"
    $code = Find-Code
    if (-not $code) {
        Write-Warn "找不到 VS Code，請在 VS Code 的擴充功能搜尋並安裝「$name」（$id）。"
        return
    }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $installed = @(& $code --list-extensions 2>$null)
        if ($installed -contains $id) {
            Write-Ok "$name 已安裝，略過"
            return
        }
        & $code --install-extension $id --force 2>&1 | ForEach-Object { Write-Host "    $_" }
        if ($LASTEXITCODE -ne 0) {
            Write-Warn "$name 安裝失敗，請在 VS Code 的擴充功能搜尋並安裝「$name」（$id）。"
            return
        }
        Write-Ok "$name 安裝完成"
    } finally {
        $ErrorActionPreference = $prev
    }
}

# 執行 sqlcmd：$User 有值用 SQL 驗證，沒有就用目前的 Windows 帳號（-E）。回傳結束碼與輸出
function Invoke-LabSql($Server, $Query, $User, $Password) {
    $sqlArgs = @('-S', $Server, '-l', '5', '-b', '-h', '-1', '-W', '-Q', $Query)
    if ($User) { $sqlArgs += @('-U', $User, '-P', $Password) } else { $sqlArgs += '-E' }
    if ($script:SqlcmdTrustCert) { $sqlArgs += '-C' }
    $prev = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $out = & sqlcmd @sqlArgs 2>&1
        $code = $LASTEXITCODE
    } finally {
        $ErrorActionPreference = $prev
    }
    $text = (@($out | ForEach-Object { "$_" }) -join [Environment]::NewLine).Trim()
    return [pscustomobject]@{ ExitCode = $code; Output = $text }
}

# 用 SQL 驗證連到 master，確認帳號與密碼可以登入
function Test-SqlLogin($Server, $User, $Password) {
    return ((Invoke-LabSql $Server 'SELECT 1' $User $Password).ExitCode -eq 0)
}

# 預設實例的服務名稱是 MSSQLSERVER；具名實例（例如 .\SQLEXPRESS）是 MSSQL$實例名
function Get-SqlServiceName($Server) {
    if ($Server -match '\\([^\\]+)$') { return ('MSSQL$' + $Matches[1]) }
    return 'MSSQLSERVER'
}

# 目前的 Windows 帳號是否為本機系統管理員（重啟 SQL Server 服務需要）
function Test-WindowsAdmin {
    $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# 確保 $User 能用 $Password 登入：已經可以就略過；否則在有權限時修改，沒有權限就停下並提示請講師協助
function Initialize-LabSqlLogin($Server, $User, $Password) {
    if (Test-SqlLogin $Server $User $Password) {
        Write-Ok "$User 可以連線，不需要修改"
        return
    }
    Write-Warn "$User 目前無法用你輸入的密碼連線，檢查目前帳號是否有權限修改"

    $sys = Invoke-LabSql $Server "SET NOCOUNT ON; SELECT IS_SRVROLEMEMBER('sysadmin')" $null $null
    if ($sys.ExitCode -ne 0 -or $sys.Output -ne '1') {
        if ($sys.Output) { Write-Warn $sys.Output }
        Fail "目前帳號無法連上 SQL Server，或沒有權限修改驗證模式與 $User。$AskInstructor"
    }

    $mode = Invoke-LabSql $Server "SET NOCOUNT ON; SELECT SERVERPROPERTY('IsIntegratedSecurityOnly')" $null $null
    $needMixedMode = ($mode.ExitCode -eq 0 -and $mode.Output -eq '1')
    if ($needMixedMode -and -not (Test-WindowsAdmin)) {
        Fail "需要開啟混合驗證並重啟 SQL Server 服務，但目前帳號沒有重啟服務的權限。$AskInstructor"
    }

    if ($needMixedMode) {
        $reg = Invoke-LabSql $Server "EXEC xp_instance_regwrite N'HKEY_LOCAL_MACHINE', N'Software\Microsoft\MSSQLServer\MSSQLServer', N'LoginMode', REG_DWORD, 2" $null $null
        if ($reg.ExitCode -ne 0) { Fail "開啟混合驗證失敗。$AskInstructor" }
        $service = Get-SqlServiceName $Server
        Restart-Service -Name $service -Force
        Write-Ok "已開啟混合驗證並重啟 SQL Server 服務（$service）"
    }

    $escaped = $Password.Replace("'", "''")
    $alter = "ALTER LOGIN [$User] WITH PASSWORD = N'$escaped', CHECK_POLICY = OFF; ALTER LOGIN [$User] ENABLE;"
    $r = Invoke-LabSql $Server $alter $null $null
    if ($r.ExitCode -ne 0) {
        if ($r.Output) { Write-Warn $r.Output }
        Fail "設定 $User 失敗。$AskInstructor"
    }

    # 重啟服務後 SQL Server 需要幾秒才能接受連線
    $ok = $false
    for ($i = 0; $i -lt 10 -and -not $ok; $i++) {
        $ok = Test-SqlLogin $Server $User $Password
        if (-not $ok) { Start-Sleep -Seconds 3 }
    }
    if (-not $ok) { Fail "$User 設定後仍無法連線。$AskInstructor" }
    Write-Ok "$User 已設定完成"
}

# 檢查 AdventureWorks 與 uspLab 預存程序；只提示，不建立
function Test-LabDatabase($Server, $Database, $User, $Password) {
    Write-Step "檢查 $Database 資料庫"
    $db = Invoke-LabSql $Server "SET NOCOUNT ON; SELECT ISNULL(DB_ID(N'$Database'), 0)" $User $Password
    if ($db.ExitCode -ne 0 -or $db.Output -eq '0') {
        Write-Warn "找不到 $Database 資料庫。請依 README 的步驟建立資料庫，再執行 db\lab-extras.sql。"
        return
    }
    Write-Ok "$Database 資料庫存在"
    $procs = Invoke-LabSql $Server "SET NOCOUNT ON; SELECT COUNT(*) FROM [$Database].sys.procedures WHERE name LIKE N'uspLab%'" $User $Password
    if ($procs.ExitCode -eq 0 -and $procs.Output -eq '0') {
        Write-Warn '還沒有 uspLab 開頭的預存程序。請依 README 的步驟執行 db\lab-extras.sql。'
    } elseif ($procs.ExitCode -eq 0) {
        Write-Ok "已有 $($procs.Output) 支 uspLab 預存程序"
    }
}

# 寫入 User 層級的環境變數，並設到目前的 PowerShell
function Set-LabEnvironmentVariables($Server, $Database, $User, $Password) {
    Write-Step '設定環境變數（User 層級）'
    $vars = [ordered]@{ '_DB_HOST' = $Server; '_DB_NAME' = $Database; '_DB_USER' = $User; '_DB_PASS' = $Password }
    foreach ($name in $vars.Keys) {
        [Environment]::SetEnvironmentVariable($name, $vars[$name], 'User')
        Set-Item -Path "Env:$name" -Value $vars[$name]
    }
    Write-Ok '已寫入 _DB_HOST、_DB_NAME、_DB_USER、_DB_PASS。請關閉並重新開啟 Visual Studio，新的環境變數才會生效。'
}

# ---- 主流程 ----

$HasWinget = [bool](Get-Command winget -ErrorAction SilentlyContinue)
if (-not $HasWinget) {
    Write-Warn '找不到 winget。缺少的工具無法自動安裝，請先從 Microsoft Store 安裝或更新「應用程式安裝程式（App Installer）」，或依檔頭的連結手動安裝。'
}

Install-WingetPackage 'Git.Git' 'Git' { [bool](Get-Command git -ErrorAction SilentlyContinue) }
Install-WingetPackage 'Microsoft.DotNet.SDK.10' '.NET 10 SDK' {
    $dotnet = Get-Command dotnet -ErrorAction SilentlyContinue
    [bool]($dotnet -and (@(& dotnet --list-sdks 2>$null) -match '^10\.'))
}
Install-WingetPackage 'Microsoft.VisualStudioCode' 'VS Code' { [bool](Find-Code) }
Install-WingetPackage 'Microsoft.PowerShell' 'PowerShell 7（Playwright 瀏覽器安裝需要 pwsh）' { [bool](Get-Command pwsh -ErrorAction SilentlyContinue) }

Install-VsCodeExtension 'ms-dotnettools.csdevkit' 'C# Dev Kit'
Install-VsCodeExtension 'GitHub.copilot-chat' 'GitHub Copilot Chat'

Write-Step "詢問 SQL Server $LabUser 的密碼"
$LabPassword = Read-LabPassword $LabUser

Write-Step "準備 SQL Server 的 $LabUser 登入（$DbHost）"
if (-not (Get-Command sqlcmd -ErrorAction SilentlyContinue)) {
    Write-Warn "找不到 sqlcmd，略過 $LabUser 檢查。請講師確認 SQL Server 已啟用混合驗證，且 $LabUser 已啟用並設為講師給的密碼。"
} else {
    # 新版 sqlcmd（ODBC 17 以上）預設要求加密，本機連線需要加 -C 信任伺服器憑證；舊版沒有這個參數
    $SqlcmdTrustCert = ((@(& sqlcmd '-?' 2>&1 | ForEach-Object { "$_" }) -join [Environment]::NewLine) -cmatch '-C[\s,]')
    Initialize-LabSqlLogin $DbHost $LabUser $LabPassword
    Test-LabDatabase $DbHost $LabDatabase $LabUser $LabPassword
}

Set-LabEnvironmentVariables $DbHost $LabDatabase $LabUser $LabPassword

Write-Host ''
if ($Failures.Count -gt 0) {
    Write-Host '下列項目沒有安裝成功，請講師協助或手動安裝：' -ForegroundColor Red
    foreach ($f in $Failures) { Write-Host "  - $f" -ForegroundColor Red }
    exit 1
}
Write-Host '全部完成！請重新開啟終端機與 Visual Studio，讓新的 PATH 與環境變數生效。' -ForegroundColor Green
Write-Host '第一次使用 Copilot 時，請在 VS Code 登入你的 GitHub 帳號。' -ForegroundColor Yellow
exit 0
