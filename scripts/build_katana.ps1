# Build projectdiscovery/katana v1.9.0 into deploy\katana.exe (Windows PowerShell)
# Usage: .\scripts\build_katana.ps1 [-Version "v1.9.0"]
param(
    [string]$Version = 'v1.9.0'
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$work = Join-Path $root 'Temp\upstream'
$src = Join-Path $work 'katana'
$go = $env:GO_EXE
if (-not $go) {
    $cmd = Get-Command go.exe -ErrorAction SilentlyContinue
    if ($cmd) { $go = $cmd.Source } else { $go = 'go' }
}
New-Item -ItemType Directory -Force -Path $work | Out-Null
if (-not (Test-Path (Join-Path $src 'go.mod'))) {
    if (Test-Path $src) { Remove-Item -Recurse -Force $src }
    git clone --depth 1 --branch $Version https://github.com/projectdiscovery/katana.git $src
    if ($LASTEXITCODE -ne 0) { throw "git clone failed for $Version" }
}
Push-Location $src
try {
    $env:CGO_ENABLED = '0'
    $env:GOPATH = Join-Path $work 'gopath'
    $env:GOCACHE = Join-Path $work 'gocache'
    New-Item -ItemType Directory -Force -Path (Join-Path $root 'deploy') | Out-Null
    & $go build -trimpath -ldflags '-s -w' -o (Join-Path $root 'deploy\katana.exe') .
    if ($LASTEXITCODE -ne 0) { throw 'go build failed' }
    & (Join-Path $root 'deploy\katana.exe') -version
} finally {
    Pop-Location
}
Write-Host 'Build OK: deploy\katana.exe'