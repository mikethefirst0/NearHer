$ErrorActionPreference='Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
  $spec=Select-String -Path pubspec.yaml -Pattern '^version:\s*(\d+\.\d+\.\d+\+\d+)\s*$'
  $version=$spec.Matches[0].Groups[1].Value
  $target="build/releases/$version"
  if (!(Test-Path "$target/candidate.json")) { throw 'Verify a release candidate first' }
  $root=(Get-Location).Path
  $paths=@('README.md','.gitignore','.metadata','analysis_options.yaml','pubspec.yaml','pubspec.lock',
    'lib/*.dart','test/*.dart','tool/*.dart','tool/*.cjs','tool/*.ps1',
    'android/.gitignore','android/app/build.gradle.kts','android/build.gradle.kts','android/settings.gradle.kts',
    'android/gradle.properties','android/gradle/wrapper/gradle-wrapper.properties',
    'android/app/src/*/AndroidManifest.xml','android/app/src/main/kotlin/dev/nearher/app/*.kt',
    'android/app/src/main/res/*/*.xml','android/app/src/main/res/*/*.png',
    'web/index.html','web/manifest.json','web/favicon.png','web/icons/*.png',
    'windows/CMakeLists.txt','windows/.gitignore','windows/flutter/CMakeLists.txt','windows/runner/*.cpp',
    'windows/runner/*.h','windows/runner/*.manifest','windows/runner/*.rc','windows/runner/CMakeLists.txt',
    'windows/runner/resources/app_icon.ico')
  foreach($optional in 'CHANGELOG.md','docs/MARKET.md'){
    if(Test-Path $optional){$paths+=$optional}
  }
  $files=Get-ChildItem -Path $paths -File -Force | Sort-Object FullName -Unique
  $apk=Get-Item "$target/*.apk"
  if(!$apk -or !$files -or ($files|Where-Object { $_.FullName -match '\\(lib|android|web)\\' -and $_.LastWriteTimeUtc -gt $apk.LastWriteTimeUtc })){throw 'Candidate and inputs differ'}
  foreach($file in $files){
    if($file.Attributes -band [IO.FileAttributes]::ReparsePoint){throw 'Unexpected file link'}
    if($file.Extension -notin '.png','.ico' -and (Select-String -LiteralPath $file.FullName -Quiet -Pattern 'BEGIN [A-Z ]*PRIVATE KEY|[A-Za-z]:[\\/]Users[\\/]|gh[pousr]_[A-Za-z0-9]{30,}|@gmail\.com|@yandex\.ru')){throw "Manual review required: $($file.Name)"}
  }
  Add-Type -AssemblyName System.IO.Compression
  Add-Type -AssemblyName System.IO.Compression.FileSystem
  $out=Join-Path $root "$target/NearHer-$version-source.zip"
  $zip=[IO.Compression.ZipFile]::Open($out,[IO.Compression.ZipArchiveMode]::Create)
  try{
    foreach($file in $files){
      $relative=$file.FullName.Substring($root.Length+1).Replace('\','/')
      [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,$file.FullName,$relative)|Out-Null
    }
  } finally { $zip.Dispose() }
  Write-Output "Source files: $($files.Count)"
  Get-FileHash $out
} finally { Pop-Location }
