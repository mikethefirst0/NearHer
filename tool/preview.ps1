param(
  [switch]$Install,
  [string]$Serial,
  [switch]$Web
)
$ErrorActionPreference = 'Stop'
$prevMode=$env:NEARHER_PREVIEW_BUILD
$previewNumber=34
$previewName="0.$previewNumber.0"
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
  function Check([string]$stage) {
    if ($LASTEXITCODE -ne 0) { throw "$stage failed: $LASTEXITCODE" }
  }
  flutter pub get
  Check 'pub get'
  flutter analyze --no-pub
  Check 'analysis'
  node tool/l10n/extract.js lib build/l10n-keys.json
  Check 'l10n extract'
  node tool/l10n/build.js
  Check 'l10n dictionary'
  dart tool/check_v1.dart
  Check 'v1 compatibility'
  flutter test --no-pub
  Check 'tests'
  if ($Web) {
    flutter build web --release --no-pub --no-wasm-dry-run --base-href /NearHer/
    Check 'web'
  }
  $inputs=Get-ChildItem lib,android/app/src/main,pubspec.yaml,pubspec.lock,android/app/build.gradle.kts -File -Recurse
  $latest=($inputs | Sort-Object LastWriteTimeUtc -Descending | Select-Object -First 1).LastWriteTimeUtc
  $env:NEARHER_PREVIEW_BUILD='1'
  flutter build apk --release --split-per-abi --target-platform android-arm64 --no-pub --build-number=$previewNumber --build-name=$previewName
  Check 'apk'
  $apk=Get-Item build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
  if ($apk.LastWriteTimeUtc -lt $latest) { throw 'Stale APK. Not installing.' }
  $sdk=if ($env:ANDROID_HOME) {$env:ANDROID_HOME} elseif ($env:ANDROID_SDK_ROOT) {$env:ANDROID_SDK_ROOT} else {"$env:LOCALAPPDATA\Android\Sdk"}
  $aapt=Get-ChildItem "$sdk\build-tools" -Recurse -Filter aapt.exe | Sort-Object FullName | Select-Object -Last 1
  if (!$aapt) { throw 'Android build-tools missing' }
  $badging=& $aapt.FullName dump badging $apk.FullName
  Check 'aapt'
  if ($badging[0] -notmatch "^package: name='dev\.nearher\.preview' versionCode='(\d+)' versionName='([^']+)'") { throw 'Not NearHer Preview' }
  $code=[int]$Matches[1]
  $version=$Matches[2]
  if ($version -ne $previewName -or $code -ne (2000 + $previewNumber)) { throw 'Unexpected ARM64 version' }
  if (!($badging -match "^native-code: 'arm64-v8a'$")) { throw 'Unexpected ABI' }
  Write-Output $badging[0]
  Get-FileHash $apk.FullName
  if ($Install) {
    if (!$Serial) { throw 'Use -Install -Serial <device serial>' }
    $state=adb -s $Serial get-state
    Check 'adb'
    if ($state -ne 'device') { throw 'Phone unavailable' }
    $previous=adb -s $Serial shell dumpsys package dev.nearher.preview
    Check 'device package'
    if (($previous -join ' ') -match 'versionCode=(\d+)' -and [int]$Matches[1] -ge $code) { throw 'Preview already installed at this or newer version' }
    adb -s $Serial install -r $apk.FullName
    Check 'install'
    $after=adb -s $Serial shell dumpsys package dev.nearher.preview
    Check 'device version'
    if (!(($after -join ' ') -match "versionCode=$code\b")) { throw 'Installed version mismatch' }
  }
} finally { $env:NEARHER_PREVIEW_BUILD=$prevMode; Pop-Location }
