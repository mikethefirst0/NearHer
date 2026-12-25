param([switch]$VerifyOnly)
$ErrorActionPreference='Stop'
$previous=$env:NEARHER_RELEASE_CHECK
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
  function RequireSuccess([string]$stage) {
    if ($LASTEXITCODE -ne 0) { throw "$stage failed: $LASTEXITCODE" }
  }
  if ($env:NEARHER_PREVIEW_BUILD -eq '1') { throw 'Preview environment is active' }
  $spec=Select-String -Path pubspec.yaml -Pattern '^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$'
  if (!$spec) { throw 'Expected a stable version with build number' }
  $version=$spec.Matches[0].Groups[1].Value
  $number=[int]$spec.Matches[0].Groups[2].Value
  $code=2000+$number
  $sdk=if($env:ANDROID_HOME){$env:ANDROID_HOME}elseif($env:ANDROID_SDK_ROOT){$env:ANDROID_SDK_ROOT}else{"$env:LOCALAPPDATA\Android\Sdk"}
  $tools=Get-ChildItem "$sdk\build-tools" -Directory | Where-Object { (Test-Path "$($_.FullName)\apksigner.bat") -and (Test-Path "$($_.FullName)\aapt.exe") } | Sort-Object Name | Select-Object -Last 1
  if (!$tools) {throw 'Missing Android build tools'}
  $inputs=Get-ChildItem lib,android/app/src/main,android/app/build.gradle.kts,pubspec.yaml,pubspec.lock,web -Recurse -File
  $latest=($inputs|Sort-Object LastWriteTimeUtc -Descending|Select-Object -First 1).LastWriteTimeUtc
  if (!$VerifyOnly) {
    $env:NEARHER_RELEASE_CHECK='1'
    flutter pub get --enforce-lockfile
    RequireSuccess 'pub get'
    flutter analyze --no-pub
    RequireSuccess 'analysis'
    dart tool/check_v1.dart
    RequireSuccess 'legacy compatibility'
    flutter test --no-pub --concurrency=2 --dart-define=CAPTURE=true
    RequireSuccess 'tests'
    flutter build apk --release --no-pub --target-platform android-arm64 --split-per-abi
    RequireSuccess 'production apk'
    flutter build web --release --no-pub --no-wasm-dry-run --base-href /NearHer/
    RequireSuccess 'web'
  }
  $apk=Get-Item build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
  $web=Get-Item build/web/main.dart.js
  if ($apk.LastWriteTimeUtc -lt $latest -or $web.LastWriteTimeUtc -lt $latest) { throw 'Stale build' }
  $metadata=& "$($tools.FullName)\aapt.exe" dump badging $apk.FullName
  RequireSuccess 'aapt'
  if (!$metadata[0].StartsWith("package: name='dev.nearher.app' versionCode='$code' versionName='$version' ") -or !($metadata -match "^native-code: 'arm64-v8a'$") -or ($metadata -match '^application-debuggable')) { throw 'Unexpected package, ABI, version or debug flag' }
  $cert=& "$($tools.FullName)\apksigner.bat" verify --verbose --print-certs $apk.FullName
  RequireSuccess 'signature'
  if (($cert -match 'Android Debug') -or !($cert -match 'certificate SHA-256 digest: [a-f0-9]{64}')) { throw 'Debug or unidentified signing certificate' }
  $fingerprint=($cert | Select-String 'Signer #1 certificate SHA-256 digest: ([a-f0-9]{64})'|Select-Object -First 1).Matches[0].Groups[1].Value
  $info=Get-Content build/web/version.json -Raw|ConvertFrom-Json
  if ($info.version -ne $version -or [int]$info.build_number -ne $number -or !(Select-String -Path build/web/index.html -SimpleMatch '<base href="/NearHer/">')) {throw 'Unexpected Web build'}
  $hash=(Get-FileHash $apk.FullName).Hash
  Write-Output "Verified dev.nearher.app $version ($code) ARM64 and Web. APK SHA256: $hash"
  if (!$VerifyOnly) {
    $target="build/releases/$version+$number"
    if(Test-Path $target){throw 'Release candidate exists. Do not overwrite it.'}
    $prior=Get-ChildItem build/releases -Filter candidate.json -Recurse -ErrorAction SilentlyContinue
    foreach ($file in $prior) {
      $record=Get-Content $file.FullName -Raw|ConvertFrom-Json
      if ($record.certificate -ne $fingerprint -or $record.code -ge $code){throw 'Certificate changed or version code did not increase'}
    }
    New-Item -ItemType Directory -Path $target | Out-Null
    $name="NearHer-$version-arm64.apk"
    Copy-Item $apk.FullName "$target/$name"
    if ((Get-FileHash "$target/$name").Hash -ne $hash){throw 'Copy mismatch'}
    Compress-Archive -Path build/web/* -DestinationPath "$target/NearHer-$version-web.zip"
    "$hash  $name" | Set-Content "$target/SHA256SUMS.txt" -Encoding Ascii
    @{version=$version;code=$code;certificate=$fingerprint;sha256=$hash} |ConvertTo-Json|Set-Content "$target/candidate.json" -Encoding Ascii
  }
} finally { $env:NEARHER_RELEASE_CHECK=$previous; Pop-Location }
