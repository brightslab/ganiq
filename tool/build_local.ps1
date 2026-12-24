<#
  Builds OmniCalc outside this folder and copies the results to dist\.

  Flutter and Gradle create thousands of temporary files. Building in a
  mirror keeps them out of OneDrive, which can lock files mid-build.

  .\tool\build_local.ps1 -Target windows
  .\tool\build_local.ps1 -Target apk
#>
param(
  [ValidateSet('windows', 'apk', 'appbundle')] [string]$Target = 'windows',
  [string]$WorkDir = (Join-Path $env:SystemDrive "\dev\build\omnicalc-$Target")
)
$ErrorActionPreference = 'Stop'
$source = Split-Path $PSScriptRoot -Parent
$marker = Join-Path $WorkDir '.omnicalc-build-mirror'

# robocopy /MIR deletes extra files, so only ever mirror into our own folder.
if ((Test-Path $WorkDir) -and -not (Test-Path $marker) -and (Get-ChildItem $WorkDir -Force)) {
  throw "$WorkDir already has other files in it. Choose another -WorkDir."
}
New-Item -ItemType Directory -Force $WorkDir | Out-Null
New-Item -ItemType File -Force $marker | Out-Null

robocopy $source $WorkDir /MIR /R:5 /W:1 /NFL /NDL /NJH /NJS /NP `
  /XD build .dart_tool .gradle ephemeral dist .git .idea .cxx .kotlin `
  /XF .omnicalc-build-mirror local.properties GeneratedPluginRegistrant.java gradlew gradlew.bat gradle-wrapper.jar | Out-Null
if ($LASTEXITCODE -ge 8) { throw "Copying the project failed (robocopy $LASTEXITCODE)" }

if ($Target -ne 'windows') {
  & (Join-Path $PSScriptRoot 'build_whisper_android.ps1') -AppDir (Join-Path $WorkDir 'android\app')
}

Push-Location $WorkDir
try {
  flutter build $Target --release
  if ($LASTEXITCODE -ne 0) { throw "flutter build $Target failed" }
} finally { Pop-Location }

$dist = Join-Path $source 'dist'
New-Item -ItemType Directory -Force $dist | Out-Null
switch ($Target) {
  'windows' {
    $release = Join-Path $WorkDir 'build\windows\x64\runner\Release'
    Compress-Archive "$release\*" (Join-Path $dist 'OmniCalc-windows-portable.zip') -Force
    $out = Join-Path $dist 'OmniCalc-windows'
    robocopy $release $out /MIR /R:2 /W:1 /NFL /NDL /NJH /NJS /NP | Out-Null
    if ($LASTEXITCODE -ge 8) { throw 'Copying the app failed. Is OmniCalc still open?' }
  }
  'apk' { Copy-Item (Join-Path $WorkDir 'build\app\outputs\flutter-apk\app-release.apk') (Join-Path $dist 'OmniCalc.apk') -Force }
  'appbundle' { Copy-Item (Join-Path $WorkDir 'build\app\outputs\bundle\release\app-release.aab') (Join-Path $dist 'OmniCalc.aab') -Force }
}
Get-ChildItem $dist | Select-Object Name, Length
exit 0
