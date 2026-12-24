<#
  Builds Whisper for 64-bit Android phones and puts it, with the speech model,
  where Gradle picks it up. Needs tool\get_whisper.ps1 to have run.

  .\tool\build_whisper_android.ps1 -AppDir android\app
#>
param(
  [string]$AppDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'android/app'),
  [string]$Whisper = $(if ($env:OMNICALC_WHISPER_DIR) { $env:OMNICALC_WHISPER_DIR } else { 'C:\dev\whisper' }),
  [string]$Sdk = $(if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { 'C:\dev\android-sdk' }),
  [string]$BuildDir = (Join-Path $Whisper 'android-build')
)
$ErrorActionPreference = 'Stop'
$onWindows = $env:OS -eq 'Windows_NT'
$source = Join-Path $Whisper 'whisper.cpp-1.9.6'
$model = Join-Path $Whisper 'ggml-small.en-q5_1.bin'
if (-not (Test-Path $model) -or -not (Test-Path $source)) {
  Write-Warning "Whisper is not in $Whisper, so Android will use the phone's own speech app. Run tool\get_whisper.ps1 to add it."
  return
}
$ndk = Get-ChildItem (Join-Path $Sdk 'ndk') -Directory | Sort-Object { [version]$_.Name } | Select-Object -Last 1
if (-not $ndk) { throw "No Android NDK in $Sdk" }

if ($onWindows) {
  # The copies that come with Visual Studio Build Tools.
  $vs = & "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe" -latest -products * -property installationPath
  $tools = Join-Path $vs 'Common7\IDE\CommonExtensions\Microsoft\CMake'
  $cmake = Join-Path $tools 'CMake\bin\cmake.exe'
  $ninja = Join-Path $tools 'Ninja\ninja.exe'
} else {
  $cmake = (Get-Command cmake).Source
  $ninja = (Get-Command ninja).Source
}
$cpus = 'android_armv8.0_1', 'android_armv8.2_1', 'android_armv8.2_2', 'android_armv8.6_1'
$here = Join-Path (Split-Path $PSScriptRoot -Parent) 'native/android'
& $cmake -S $here -B $BuildDir -G Ninja "-DCMAKE_MAKE_PROGRAM=$ninja" `
  "-DCMAKE_TOOLCHAIN_FILE=$(Join-Path $ndk.FullName 'build/cmake/android.toolchain.cmake')" `
  -DANDROID_ABI=arm64-v8a -DANDROID_PLATFORM=android-24 -DANDROID_STL=c++_shared `
  -DCMAKE_BUILD_TYPE=Release "-DWHISPER_SOURCE=$($source -replace '\\', '/')" --log-level=WARNING
if ($LASTEXITCODE -ne 0) { throw 'Configuring Whisper failed' }
& $cmake --build $BuildDir --target omnicalc_speech @($cpus | ForEach-Object { "ggml-cpu-$_" })
if ($LASTEXITCODE -ne 0) { throw 'Building Whisper failed' }

$libs = Join-Path $AppDir 'src/main/jniLibs/arm64-v8a'
$assets = Join-Path $AppDir 'src/main/assets/speech'
New-Item -ItemType Directory -Force $libs, $assets | Out-Null
$names = @('libomnicalc_speech.so', 'libwhisper.so', 'libggml.so', 'libggml-base.so') + ($cpus | ForEach-Object { "libggml-cpu-$_.so" })
foreach ($name in $names) {
  $built = Get-ChildItem $BuildDir -Recurse -Filter $name | Select-Object -First 1
  if (-not $built) { throw "$name was not built" }
  Copy-Item $built.FullName $libs -Force
}
$stl = Get-ChildItem (Join-Path $ndk.FullName 'toolchains/llvm/prebuilt') -Recurse -Filter 'libc++_shared.so' |
  Where-Object { $_.FullName -match 'aarch64-linux-android' } | Select-Object -First 1
Copy-Item $stl.FullName $libs -Force
Copy-Item $model $assets -Force
Copy-Item (Join-Path $source 'LICENSE') (Join-Path $assets 'LICENSE-whisper.txt') -Force
Write-Host "Whisper for Android is ready in $AppDir"
