# Building OmniCalc

## What you need

| Tool | Version used | On this PC |
|---|---|---|
| Flutter | 3.50.4 | `C:\dev\flutter` |
| JDK (Android) | Temurin 17 | `C:\dev\jdk` |
| Android SDK | Platform 36, build tools 36.0.0, NDK 28.2 | `C:\dev\android-sdk` |
| C++ tools (Windows) | VS Build Tools 2022, "Desktop development with C++" | installed |

Add Flutter to your PATH once, then open a new terminal:

```powershell
[Environment]::SetEnvironmentVariable('Path', [Environment]::GetEnvironmentVariable('Path','User') + ';C:\dev\flutter\bin', 'User')
```

## Speech recognition files

Both apps use them. Download them once, about 200 MB. They go in
`C:\dev\whisper`, not in this repository:

```powershell
powershell -ExecutionPolicy Bypass -File tool\get_whisper.ps1
```

Without them both apps still build, with the less accurate speech recognition of
Windows or the phone.

## Windows .exe

```powershell
powershell -ExecutionPolicy Bypass -File tool\build_local.ps1 -Target windows
```

This creates `dist\OmniCalc-windows\OmniCalc.exe` and a portable zip. The .exe
needs the files beside it, so share the zip, not the .exe alone. The script
builds in `C:\dev\build` because OneDrive can lock files during a build. In a
folder outside OneDrive, plain `flutter build windows --release` works too.

**Single-file installer.** Install [Inno Setup 6](https://jrsoftware.org/isinfo.php), then:

```powershell
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" "/DSourceDir=..\dist\OmniCalc-windows" installer\omnicalc.iss
```

This creates `dist\OmniCalc-Setup.exe`, which installs without administrator
rights. GitHub Actions builds the same installer for you.

**SmartScreen and signing.** The app is unsigned, so on other PCs Windows may
show "Windows protected your PC". People can choose More info, then Run anyway.
To avoid that, sign both `OmniCalc.exe` and the installer:

- **Azure Artifact Signing** (formerly Trusted Signing) is usually the cheapest
  route and works in CI. Availability depends on your country.
- **An OV or EV certificate** from a certificate authority. Keys are kept on a
  hardware token or cloud HSM.
- **Microsoft Store** packages are signed by Microsoft.

Signing shows your name as publisher, but SmartScreen may still warn until the
app has built up a reputation. With a certificate installed:

```powershell
signtool sign /fd SHA256 /tr http://timestamp.digicert.com /td SHA256 /a dist\OmniCalc-windows\OmniCalc.exe
```

## Android .apk

```powershell
powershell -ExecutionPolicy Bypass -File tool\build_local.ps1 -Target apk
```

This first builds Whisper for phones (`tool\build_whisper_android.ps1`), then
creates `dist\OmniCalc.apk` for 32-bit ARM, 64-bit ARM and x86-64, Android 7.0 or
later. It is about 240 MB, mostly the speech model. Until you add a key it is signed with this PC's **debug key**: fine
for your own phone, not for publishing.

### Create your signing key (once)

Run this yourself and choose the password. Keep the file outside OneDrive and
back it up: **without it you cannot update an app you have shipped.**

```powershell
& C:\dev\jdk\bin\keytool.exe -genkeypair -v -keystore C:\dev\omnicalc-release.jks -alias omnicalc -keyalg RSA -keysize 4096 -validity 10000
```

Then create `android\key.properties`. Git ignores it.

```properties
storeFile=C:/dev/omnicalc-release.jks
storePassword=your password
keyAlias=omnicalc
keyPassword=your password
```

Build again and the APK uses your key. A phone that has the debug-signed app must
uninstall it first, because Android refuses updates signed with a different key.

### Google Play (.aab)

Play requires an app bundle instead of an APK:

```powershell
powershell -ExecutionPolicy Bypass -File tool\build_local.ps1 -Target appbundle
```

The speech model may take the bundle past Play's size limit for an app's base
module. Check the current limit; if it is over, move `assets/speech` to an
install-time asset pack.

Before the first upload, choose your permanent `applicationId` in
`android/app/build.gradle.kts`. It cannot be changed afterwards.

## Web app for iPhones

```powershell
python tool\update_funds.py
python tool\build_web.py
```

The first command refreshes the mutual fund prices, which browsers cannot
download themselves. The second creates `dist\web`, about 19 MB. Any host that
serves plain files over **https** will do; Safari blocks the microphone and
sensors without it. If the app is not at the top of the site, name its folder:
`--base /omnicalc/`.

`.github/workflows/web.yml` publishes to GitHub Pages after every push to `main`
and once a day with new fund prices. Turn it on under Settings, Pages, by choosing
GitHub Actions as the source. GitHub pauses daily jobs after 60 days without a
push; it emails you first.

To try it on this PC:

```powershell
python -m http.server 8791 --directory dist\web
```

## GitHub Actions

`.github/workflows/build.yml` tests every push to `main` and every pull request,
then builds:

- `OmniCalc-windows`: installer and portable zip
- `OmniCalc-android`: `.apk` and `.aab`

Download them from the run's Artifacts section. Pushing a tag such as `v1.0.0`
also creates a draft release with the files attached.

For release-signed Android builds, add these repository secrets under Settings,
Secrets and variables, Actions:

| Secret | Value |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Output of the command below |
| `ANDROID_KEYSTORE_PASSWORD` | Keystore password |
| `ANDROID_KEY_ALIAS` | `omnicalc` |
| `ANDROID_KEY_PASSWORD` | Key password |

```powershell
[Convert]::ToBase64String([IO.File]::ReadAllBytes('C:\dev\omnicalc-release.jks')) | Set-Clipboard
```

## Releasing a new version

Raise `version` in `pubspec.yaml` (`1.0.1+2`; the number after `+` must increase
every time) and `appVersion` in `lib/features/settings/settings_screen.dart`.

## Checks

```powershell
flutter analyze
flutter test
flutter test tool\screenshots_test.dart
```
