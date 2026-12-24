<#
.SYNOPSIS
  One-Click Production Release Bundle Builder for VibeKit AI.
.DESCRIPTION
  Builds a signed, minified Android App Bundle (AAB) with custom API URL.
  AdMob uses live production IDs in release builds (and Google test IDs in debug).
.EXAMPLE
  .\build-release.ps1 -ApiUrl "https://replyvibe-api.vercel.app"
#>

param(
    [string]$ApiUrl = "https://replyvibe-api.vercel.app"
)

$ErrorActionPreference = "Stop"

Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "     VibeKit AI - Android Release Bundle Generator        " -ForegroundColor Cyan
Write-Host "==========================================================" -ForegroundColor Cyan
Write-Host "Target API URL: $ApiUrl" -ForegroundColor Yellow
Write-Host "AdMob Mode: Live production ads in release (test ads in debug)" -ForegroundColor Yellow

Write-Host "`n[1/2] Resolving Flutter dependencies..." -ForegroundColor Yellow
Set-Location app
flutter pub get

Write-Host "`n[2/2] Generating signed Android App Bundle (AAB) with live AdMob configuration..." -ForegroundColor Yellow
$version = ((Get-Content "pubspec.yaml" | Select-String '^version:').Line -split '\s+')[1]
$flutterCmd = @("build", "appbundle", "--release", "--split-debug-info=build/symbols/$version", "--dart-define=API_URL=$ApiUrl")

& flutter $flutterCmd

if ($LASTEXITCODE -eq 0) {
    Set-Location ..
    $aabPath = "app/build/app/outputs/bundle/release/app-release.aab"
    if (Test-Path $aabPath) {
        $fileItem = Get-Item $aabPath
        $sizeMb = [math]::Round($fileItem.Length / 1MB, 2)
        Write-Host "`n SUCCESS! Production Android App Bundle created." -ForegroundColor Green
        Write-Host "Path: $($fileItem.FullName)" -ForegroundColor White
        Write-Host "Size: $sizeMb MB" -ForegroundColor White
        Write-Host "`nYou can upload this file directly to Google Play Console under Internal/Closed Testing or Production." -ForegroundColor Green
    }
} else {
    Set-Location ..
    Write-Host "`n Build failed. Review gradle logs above." -ForegroundColor Red
    exit 1
}
