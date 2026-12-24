# VibeKit AI — 1-Click Release Builder (Google Play AAB & Test APK)
param(
    [string]$ApiUrl = "",
    [switch]$ApkOnly = $false
)

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "  VibeKit AI — Building Release Artifacts" -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "AdMob Mode: Live production ads" -ForegroundColor Yellow

# Build defines
$version = ((Get-Content "$PSScriptRoot/pubspec.yaml" | Select-String '^version:').Line -split '\s+')[1]
$defines = @("--split-debug-info=$PSScriptRoot/build/symbols/$version")
if ($ApiUrl -ne "") {
    $defines += "--dart-define=API_URL=$ApiUrl"
} else {
    $defines += "--dart-define=API_URL=https://replyvibe-api.vercel.app"
}

Write-Host "`n[1/2] Assembling Signed Android App Bundle (AAB for Google Play)..." -ForegroundColor Yellow
& flutter build appbundle --release $defines
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

if ($ApkOnly) {
    Write-Host "`n[Optional] Assembling Standalone Signed APK for device testing..." -ForegroundColor Yellow
    & flutter build apk --release $defines
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}

$apkPath = "$PSScriptRoot\build\app\outputs\apk\release\app-release.apk"
$aabPath = "$PSScriptRoot\build\app\outputs\bundle\release\app-release.aab"

Write-Host "`n==========================================================" -ForegroundColor Green
Write-Host "  RELEASE ARTIFACTS STATUS:" -ForegroundColor Green
if (Test-Path $aabPath) {
    Write-Host "  [AAB for Play Store] $aabPath ($([math]::Round((Get-Item $aabPath).Length / 1MB, 2)) MB)" -ForegroundColor Green
    Write-Host "  -> Upload this file to Google Play Console: Production / Closed Testing track." -ForegroundColor Yellow
} else {
    Write-Host "  [AAB] Not found at $aabPath" -ForegroundColor Red
}

if (Test-Path $apkPath) {
    Write-Host "  [APK for direct test] $apkPath ($([math]::Round((Get-Item $apkPath).Length / 1MB, 2)) MB)" -ForegroundColor White
}
Write-Host "==========================================================" -ForegroundColor Green
