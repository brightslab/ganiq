<#
  Downloads the speech recognition code and model for both apps
  (about 200 MB) and checks both against known fingerprints.

  .\tool\get_whisper.ps1
#>
param([string]$Dir = $(if ($env:OMNICALC_WHISPER_DIR) { $env:OMNICALC_WHISPER_DIR } else { 'C:\dev\whisper' }))
$ErrorActionPreference = 'Stop'
New-Item -ItemType Directory -Force $Dir | Out-Null

$onWindows = $env:OS -eq 'Windows_NT'
$curl = if ($onWindows) { 'curl.exe' } else { 'curl' }
$tar = if ($onWindows) { "$env:SystemRoot\System32\tar.exe" } else { 'tar' }

function Get-Verified([string]$Url, [string]$Name, [string]$Sha256) {
  $path = Join-Path $Dir $Name
  if ((Test-Path $path) -and (Get-FileHash $path -Algorithm SHA256).Hash -eq $Sha256) { return $path }
  Write-Host "Downloading $Name"
  # curl ships with Windows 10 and later, and resumes broken downloads.
  for ($try = 1; $try -le 8; $try++) {
    & $curl -sSL --fail -C - --retry 3 -o "$path.part" $Url
    if ($LASTEXITCODE -eq 0) { break }
    Start-Sleep -Seconds 3
  }
  if ($LASTEXITCODE -ne 0) { throw "Could not download $Name" }
  if ((Get-FileHash "$path.part" -Algorithm SHA256).Hash -ne $Sha256) {
    Remove-Item "$path.part"
    throw "$Name does not match its fingerprint, so it was not kept"
  }
  Move-Item -Force "$path.part" $path
  return $path
}

$source = Get-Verified 'https://github.com/ggml-org/whisper.cpp/archive/refs/tags/v1.9.6.tar.gz' `
  'whisper.cpp-1.9.6.tar.gz' '7ab15dc88022d2425ad94dcffd8abbf1b6d7018089b4e48d6b40780738e0b445'
Get-Verified 'https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-small.en-q5_1.bin' `
  'ggml-small.en-q5_1.bin' 'bfdff4894dcb76bbf647d56263ea2a96645423f1669176f4844a1bf8e478ad30' | Out-Null
if (-not (Test-Path (Join-Path $Dir 'whisper.cpp-1.9.6/CMakeLists.txt'))) {
  & $tar -xzf $source -C $Dir
  if ($LASTEXITCODE -ne 0) { throw 'Could not unpack whisper.cpp' }
}
Write-Host "Whisper is ready in $Dir"
