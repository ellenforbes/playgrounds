# Runs one of the scrapers on this computer (called by Windows Task Scheduler), for
# sources that can't run on GitHub Actions:
#   - scrape_newcastle_events.py: newcastlelibraries.com.au's Cloudflare blocks GitHub's servers
#   - scrape_maitland_events.py: maitlandlibrary.com.au doesn't answer GitHub's servers
#   - scrape_sunshinecoast_events.py: the council's site sends GitHub's servers blank pages (weekly)
#   - scrape_store_events.py Bunnings: Bunnings refuses requests from GitHub's servers (weekly)
#   - scrape_facebook_events.py:  needs Ellen's logged-in Facebook Chrome profile
#
# Usage:  run_local_scraper.ps1 -Script scrape_newcastle_events.py
#         run_local_scraper.ps1 -Script scrape_store_events.py -ScraperArgs Bunnings
#
# Supabase credentials are read from a private file outside the repo:
#   %USERPROFILE%\.playgrounds\supabase.env   containing two lines:
#     SUPABASE_URL=https://xxxx.supabase.co
#     SUPABASE_KEY=your-service-key
#
# Log: %LOCALAPPDATA%\playgrounds-scrapers\<script name>.log

param(
    [Parameter(Mandatory = $true)][string]$Script,
    [string]$ScraperArgs = ''   # passed on to the scraper, separated by spaces
)

$ErrorActionPreference = 'Stop'
$python  = 'C:\Python314\python.exe'
$scraper = Join-Path $PSScriptRoot $Script
$envFile = Join-Path $env:USERPROFILE '.playgrounds\supabase.env'
$workDir = Join-Path $env:LOCALAPPDATA 'playgrounds-scrapers'
$log     = Join-Path $workDir ([IO.Path]::GetFileNameWithoutExtension($Script) + '.log')

New-Item -ItemType Directory -Force $workDir | Out-Null
function Write-Log($text) { Add-Content -Path $log -Value $text -Encoding utf8 }

Write-Log "===== $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ====="
try {
    if (-not (Test-Path $scraper)) { throw "Scraper not found: $scraper" }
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
    Set-Location $workDir   # output JSON files are written here, not into the repo
    # With 'Stop', the first line of any Python warning or error would end the run and hide the rest
    $ErrorActionPreference = 'Continue'
    $extra = @($ScraperArgs -split ' ' | Where-Object { $_ })
    & $python $scraper @extra *>&1 | ForEach-Object { Write-Log "$_" }
    Write-Log "exit code: $LASTEXITCODE"
}
catch {
    Write-Log "ERROR: $_"
}

# Keep the log to the last ~3000 lines
$lines = Get-Content $log
if ($lines.Count -gt 3000) { $lines | Select-Object -Last 3000 | Set-Content $log -Encoding utf8 }
