<#
  Creates the permanent key that signs the Android app. Run it once, yourself.
  It asks for a password and shows nothing while you type.

  The key and password go in .omnicalc in your user folder: not in this project,
  OneDrive or GitHub. Back up both files. If they are lost, people who have the
  app can never update it.

  .\tool\create_signing_key.ps1
#>
param(
  [string]$Folder = (Join-Path $env:USERPROFILE '.omnicalc'),
  [string]$Jdk = $(if ($env:JAVA_HOME) { $env:JAVA_HOME } else { 'C:\dev\jdk' }),
  [securestring]$Password
)
$ErrorActionPreference = 'Stop'
$key = Join-Path $Folder 'omnicalc-release.jks'
$settings = Join-Path $Folder 'key.properties'
$keytool = Join-Path $Jdk 'bin\keytool.exe'
if (-not (Test-Path $keytool)) { throw "No keytool in $Jdk" }
if ((Test-Path $key) -or (Test-Path $settings)) {
  Write-Host "You already have a signing key in $Folder. Nothing was changed." -ForegroundColor Yellow
  exit 0
}

function Get-PlainText([securestring]$s) { [Net.NetworkCredential]::new('', $s).Password }
$plain = ''
while (-not $plain) {
  $first = if ($Password) { $Password } else { Read-Host 'Choose a password (8 or more characters)' -AsSecureString }
  $again = if ($Password) { $Password } else { Read-Host 'Type it again' -AsSecureString }
  $try = Get-PlainText $first
  $problem = if ($try -cne (Get-PlainText $again)) { 'The two did not match.' }
  elseif ($try.Length -lt 8) { 'Use 8 or more characters.' }
  elseif ($try -notmatch '^[\x21-\x7E]+$') { 'Use only English letters, digits and symbols, without spaces.' }
  if (-not $problem) { $plain = $try }
  elseif ($Password) { throw $problem }
  else { Write-Host "$problem Please try again." -ForegroundColor Yellow }
}

New-Item -ItemType Directory -Force $Folder | Out-Null
try {
  # Through the environment, so the password is not visible in the process list.
  $env:OMNICALC_KEY_PASSWORD = $plain
  $ErrorActionPreference = 'Continue' # keytool reports progress as if it were an error.
  & $keytool -genkeypair -keystore $key -storetype PKCS12 -alias omnicalc -keyalg RSA -keysize 4096 `
    -validity 10000 -dname 'CN=OmniCalc' -storepass:env OMNICALC_KEY_PASSWORD 2>$null
  $ErrorActionPreference = 'Stop'
  if ($LASTEXITCODE -ne 0 -or -not (Test-Path $key)) { throw 'The key could not be created' }
} finally {
  Remove-Item Env:\OMNICALC_KEY_PASSWORD -ErrorAction SilentlyContinue
}
$escaped = $plain -replace '\\', '\\'
$text = "storeFile=$($key -replace '\\', '/')`nstorePassword=$escaped`nkeyAlias=omnicalc`nkeyPassword=$escaped`n"
[IO.File]::WriteAllText($settings, $text, [Text.Encoding]::ASCII)
Write-Host ''
Write-Host "Done. Your signing key is in $Folder" -ForegroundColor Green
Write-Host 'Copy that folder to a USB stick or another safe place, and keep the password in a password manager.'
