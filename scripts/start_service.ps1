# Start zKatana-LF service in background (Windows PowerShell)
# Usage: .\scripts\start_service.ps1 -Python "<python-exe>"
param(
    [string]$Python = "",
    [string]$LogFile = ""
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
if (-not $Python) {
    $local = Join-Path $root 'config\service.local.json'
    if (Test-Path $local) {
        $cfg = Get-Content $local -Raw -Encoding UTF8 | ConvertFrom-Json
        if ($cfg.python_candidates -and $cfg.python_candidates.Count -gt 0) { $Python = $cfg.python_candidates[0] }
    }
    if (-not $Python) { $Python = 'python' }
}
if (-not $LogFile) { $LogFile = Join-Path $root 'logs\service_out.log' }
New-Item -ItemType Directory -Force -Path (Join-Path $root 'logs') | Out-Null
$pidFile = Join-Path $root 'logs\service.pid'
if (Test-Path $pidFile) {
    $old = (Get-Content $pidFile -ErrorAction SilentlyContinue | Select-Object -First 1)
    if ($old -match '^\d+$') { Stop-Process -Id ([int]$old) -Force -ErrorAction SilentlyContinue }
}
$p = Start-Process -FilePath $Python -ArgumentList '-X','utf8','katana_lf_service.py' -WorkingDirectory $root `
    -RedirectStandardOutput $LogFile -RedirectStandardError (Join-Path $root 'logs\service_err.log') `
    -WindowStyle Hidden -PassThru
Set-Content -Path $pidFile -Value $p.Id -Encoding ASCII
Write-Host "zKatana-LF started: pid=$($p.Id) python=$Python log=$LogFile"