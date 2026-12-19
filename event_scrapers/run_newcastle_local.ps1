# Runs the Newcastle Libraries scraper on this computer (Windows Task Scheduler calls this daily).
#
# Why local: newcastlelibraries.com.au sits behind Cloudflare, which blocks GitHub's servers
# ("Attention Required! | Cloudflare") but not ordinary home/office connections.
#
# Supabase credentials are read from a private file outside the repo:
#   %USERPROFILE%\.playgrounds\supabase.env   containing two lines:
#     SUPABASE_URL=https://xxxx.supabase.co
#     SUPABASE_KEY=your-service-key
#
# Log: %LOCALAPPDATA%\playgrounds-scrapers\newcastle.log

$ErrorActionPreference = 'Stop'
$python   = 'C:\Python314\python.exe'
$scraper  = Join-Path $PSScriptRoot 'scrape_newcastle_events.py'
$envFile  = Join-Path $env:USERPROFILE '.playgrounds\supabase.env'
$workDir  = Join-Path $env:LOCALAPPDATA 'playgrounds-scrapers'
$log      = Join-Path $workDir 'newcastle.log'

New-Item -ItemType Directory -Force $workDir | Out-Null
function Write-Log($text) { Add-Content -Path $log -Value $text -Encoding utf8 }

Write-Log "===== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ====="
try {
    if (-not (Test-Path $envFile)) { throw "Credentials file not found: $envFile" }
    foreach ($line in Get-Content $envFile) {
        if ($line -match '^\s*([A-Z_]+)\s*=\s*(.+?)\s*$') {
            Set-Item -Path "env:$($Matches[1])" -Value $Matches[2]
        }
    }
    if (-not $env:SUPABASE_URL -or -not $env:SUPABASE_KEY -or $env:SUPABASE_KEY -like 'PASTE*') {
        throw "SUPABASE_URL / SUPABASE_KEY not filled in in $envFile"
    }

    $env:PYTHONIOENCODING = 'utf-8'
    Set-Location $workDir   # newcastle_events.json is written here, not into the repo
    & $python $scraper *>&1 | ForEach-Object { Write-Log "$_" }
    Write-Log "exit code: $LASTEXITCODE"
}
catch {
    Write-Log "ERROR: $_"
}

# Keep the log to the last ~2000 lines
$lines = Get-Content $log
if ($lines.Count -gt 2000) { $lines | Select-Object -Last 2000 | Set-Content $log -Encoding utf8 }
