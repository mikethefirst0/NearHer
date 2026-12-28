param([switch]$Publish)
$ErrorActionPreference='Stop'
$gh=if(Get-Command gh -ErrorAction SilentlyContinue){'gh'}else{"$env:ProgramFiles\GitHub CLI\gh.exe"}
$repo='mikethefirst0/NearHer'
$root=Split-Path -Parent $PSScriptRoot
function Read-GitHub([string]$path) {
  $raw=& $gh api $path
  if($LASTEXITCODE){throw "GitHub API unavailable: $path"}
  return ($raw|ConvertFrom-Json)
}
function Check-Scope {
  $remote=Read-GitHub "repos/$repo"
  if(!$remote.private -or $remote.full_name -cne $repo){throw 'Unexpected repository or visibility'}
}
function Read-Release([string]$tag) {
  $r=@((Read-GitHub "repos/$repo/releases") | Where-Object tag_name -eq $tag)
  if($r.Count -ne 1 -or $r[0].prerelease){throw "Expected one release for $tag"}
  return $r[0]
}
function Check-Assets($release,$files){
  foreach($a in $release.assets){
    $local=@($files|Where-Object Name -ceq $a.name)
    if($local.Count -ne 1 -or $a.state -ne 'uploaded' -or $local[0].Length -ne $a.size -or $a.digest -ne ('sha256:'+(Get-FileHash $local[0].FullName).Hash)){
      throw "Unexpected or mismatched asset: $($a.name)"
    }
  }
}
$plans=@(
  @{version='1.0.0';build=1;commit='132b24675b0615a6910b5be9281c4150ddf03255';sha='EA47491BFF77F8B015D000035404A810C4E15703F1182D21FC228A3244B14CAC'},
  @{version='1.1.0';build=2;commit='d5e01b39cde7f7f6fff7da533c5a62dc0fae15c8';sha='96032CAB62ECDEE82DED7642E4DE3C45ABA441D8A27013F77F4CDFCC678CA82E'}
)
Check-Scope
foreach($p in $plans){
  $v=$p.version
  $tag="v$v"
  $commit=Read-GitHub "repos/$repo/commits/$tag"
  if($commit.sha -ne $p.commit){throw "Tag mismatch: $tag"}
  $dir=Join-Path $root "build/releases/$v+$($p.build)"
  $apk=Get-Item "$dir/NearHer-$v-arm64.apk"
  $sums=Get-Item "$dir/SHA256SUMS.txt"
  if((Get-FileHash $apk.FullName).Hash -ne $p.sha -or (Get-Content $sums.FullName -Raw).Trim() -cne "$($p.sha)  $($apk.Name)"){throw "Local checksum mismatch: $tag"}
  $p.files=@($sums,$apk)
  $r=Read-Release $tag
  Check-Assets $r $p.files
  if(!$r.draft -and $r.assets.Count -ne 2){throw 'Incomplete non-draft release'}
  Write-Output "$tag : verified local APK, tag and $($r.assets.Count) remote files; draft=$($r.draft)"
}
if(!$Publish){return}
foreach($p in $plans){
  $tag='v'+$p.version
  foreach($file in $p.files){
    $r=Read-Release $tag
    Check-Assets $r $p.files
    if($r.assets.name -contains $file.Name){continue}
    if(!$r.draft){throw 'Not a draft'}
    & $gh release upload $tag $file.FullName --repo $repo
    if($LASTEXITCODE){throw "Upload failed for $tag. No files overwritten."}
  }
  $r=Read-Release $tag
  Check-Assets $r $p.files
  if($r.assets.Count -ne 2){throw 'Missing assets'}
}
Check-Scope
foreach($p in $plans){
  $tag='v'+$p.version
  $r=Read-Release $tag
  Check-Assets $r $p.files
  if($r.assets.Count -ne 2 -or (Read-GitHub "repos/$repo/commits/$tag").sha -ne $p.commit){throw 'Final verification failed'}
  if($r.draft){
    & $gh release edit $tag --repo $repo --draft=false
    if($LASTEXITCODE){throw "Publish failed for $tag"}
  }
  $r=Read-Release $tag
  Check-Assets $r $p.files
  if($r.draft -or $r.assets.Count -ne 2){throw 'Remote verification failed'}
  Write-Output $r.html_url
}
