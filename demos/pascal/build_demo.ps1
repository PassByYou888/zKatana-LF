# Build the zKatana-LF Pascal demos (Windows PowerShell)
# Usage:
#   $env:Z_CORE_DIR = "<directory holding Z.Core.pas and other Z core units>"
#   powershell -File demos\pascal\build_demo.ps1
# Optional: -Lazbuild "<path to lazbuild.exe>", or set LAZBUILD / FPC / DCC64_RSVARS.
# Z core units are copied into demos\pascal\Temp\zcore at build time and are not committed.
param(
    [string]$Lazbuild = ''
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$repo = Split-Path -Parent (Split-Path -Parent $root)

if (-not $Lazbuild) {
    if ($env:LAZBUILD) { $Lazbuild = $env:LAZBUILD }
    else {
        $candidate = Get-ChildItem -Path (Join-Path $env:ProgramFiles 'lazarus') -Filter 'lazbuild.exe' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($candidate) { $Lazbuild = $candidate.FullName }
        else { $cmd = Get-Command lazbuild.exe -ErrorAction SilentlyContinue; if ($cmd) { $Lazbuild = $cmd.Source } }
    }
}
if (-not $Lazbuild) { throw 'lazbuild.exe not found; pass -Lazbuild or set LAZBUILD.' }

$fpc = $env:FPC
if (-not $fpc) {
    $fpc = Join-Path (Split-Path $Lazbuild -Parent) 'fpc\3.2.2\bin\x86_64-win64\fpc.exe'
    if (-not (Test-Path $fpc)) {
        $cmd = Get-Command fpc.exe -ErrorAction SilentlyContinue
        if ($cmd) { $fpc = $cmd.Source }
    }
}

if (-not (Test-Path "$root\Temp\zcore\Z.Core.pas")) {
    $src = $env:Z_CORE_DIR
    if (-not $src -or -not (Test-Path $src)) { throw 'Set Z_CORE_DIR to the folder containing Z.Core.pas before building.' }
    Write-Host "Sync Z core units from $src to $root\Temp\zcore ..."
    New-Item -ItemType Directory -Force -Path "$root\Temp\zcore" | Out-Null
    Copy-Item (Join-Path $src '*.pas'), (Join-Path $src '*.inc') "$root\Temp\zcore" -Force
    if (Test-Path "$src\Z.MD5_64.obj") { Copy-Item "$src\Z.MD5_*.obj" "$root\Temp\zcore\" -Force }
}
Copy-Item "$repo\clients\pascal\Katana.*.pas" "$root\Common\" -Force
Copy-Item "$repo\clients\pascal\lf\*.pas" "$root\Common\lf\" -Force

if (Test-Path "$repo\deploy") {
    New-Item -ItemType Directory -Force -Path "$root\Binary" | Out-Null
    Get-ChildItem "$repo\deploy\*.dll" | ForEach-Object {
        if (-not (Test-Path "$root\Binary\$($_.Name)")) { Copy-Item $_.FullName "$root\Binary\" }
    }
}

$projects = @(
    '_1542_zKatana_SiteInventory\_1542_zKatana_SiteInventory.lpi',
    '_1543_zKatana_ApiFinder\_1543_zKatana_ApiFinder.lpi',
    '_1544_zKatana_JsScout\_1544_zKatana_JsScout.lpi',
    '_1545_zKatana_FormMapper\_1545_zKatana_FormMapper.lpi',
    '_1546_zKatana_TechFingerprint\_1546_zKatana_TechFingerprint.lpi',
    '_1547_zKatana_SecurityHeaderAudit\_1547_zKatana_SecurityHeaderAudit.lpi',
    '_1548_zKatana_SensitiveSurfaceFinder\_1548_zKatana_SensitiveSurfaceFinder.lpi',
    '_1549_zKatana_SitemapPublisher\_1549_zKatana_SitemapPublisher.lpi',
    '_1550_zKatana_ScopeBoundaryAudit\_1550_zKatana_ScopeBoundaryAudit.lpi',
    '_1551_zKatana_BatchRecon\_1551_zKatana_BatchRecon.lpi',
    '_1552_zKatana_DepthCompare\_1552_zKatana_DepthCompare.lpi',
    '_1553_zKatana_RateLimitBench\_1553_zKatana_RateLimitBench.lpi',
    '_1554_zKatana_QueryParamAudit\_1554_zKatana_QueryParamAudit.lpi',
    '_1555_zKatana_BlobArchive\_1555_zKatana_BlobArchive.lpi',
    '_1556_zKatana_SurfaceMixBoard\_1556_zKatana_SurfaceMixBoard.lpi',
    '_1557_zKatana_RemediationPlanner\_1557_zKatana_RemediationPlanner.lpi',
    '_1592_zKatana_BrokenEndpointFinder\_1592_zKatana_BrokenEndpointFinder.lpi',
    '_1593_zKatana_HostBudgetPlanner\_1593_zKatana_HostBudgetPlanner.lpi'
)
Push-Location $root
try {
    foreach ($p in $projects) {
        & $Lazbuild $p | Out-Host
        if ($LASTEXITCODE -ne 0) { throw "lazbuild failed: $p" }
    }
    if ($fpc -and (Test-Path $fpc)) {
        New-Item -ItemType Directory -Force -Path "$root\Temp\dcu\_1541_zKatana_AllInOne" | Out-Null
        & $fpc '-Mdelphi' '-FuCommon' '-FuCommon\lf' '-FuTemp\zcore' '-FUTemp\dcu\_1541_zKatana_AllInOne' '-oBinary\_1541_zKatana_AllInOne.exe' '_1541_zKatana_AllInOne\zKatana_AllInOne.lpr' | Out-Host
        if ($LASTEXITCODE -ne 0) { throw 'fpc failed: 1541 AllInOne CLI' }
    }
    $rsvars = $env:DCC64_RSVARS
    if (-not $rsvars) {
        $studioRoot = Join-Path ${env:ProgramFiles(x86)} 'Embarcadero\Studio'
        if (Test-Path $studioRoot) {
            $found = Get-ChildItem $studioRoot -Recurse -Filter 'rsvars.bat' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($found) { $rsvars = $found.FullName }
        }
    }
    if ($rsvars -and (Test-Path $rsvars) -and (Test-Path "$root\_1558_zKatana_DelphiCompat\zKatana_Compat.dpr")) {
        $dpr = Join-Path $root '_1558_zKatana_DelphiCompat'
        New-Item -ItemType Directory -Force -Path "$dpr\dcu" | Out-Null
        $cmd = 'call "' + $rsvars + '" >nul && cd /d "' + $dpr + '" && dcc64 -B -Q -U"..\Common;..\Common\lf;..\Temp\zcore" -I"..\Common;..\Common\lf;..\Temp\zcore" -NSSystem -E"..\Binary" -NU"dcu" zKatana_Compat.dpr'
        cmd /c $cmd
        if ($LASTEXITCODE -ne 0) { throw 'dcc64 failed: 1558 Delphi compatibility demo' }
    }
    Write-Host 'BUILD OK: 1541 CLI + 1542-1557 Lazarus/FPC'
    if ($rsvars -and (Test-Path $rsvars)) { Write-Host ', 1558 Delphi' } else { Write-Host ' (Delphi toolchain not found, 1558 skipped)' }
} finally {
    Pop-Location
}