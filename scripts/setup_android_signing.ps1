<#
.SYNOPSIS
  One-time setup of the Android release signing key for Mosix.

.DESCRIPTION
  Creates a keystore with random passwords in %USERPROFILE%\mosix-signing,
  then stores KEYSTORE_BASE64, KEY_ALIAS, KEYSTORE_PASSWORD and KEY_PASSWORD
  as Actions secrets of ZuanCrisp/Mosix-Music-Player. With the GitHub CLI
  installed and logged in (gh auth login) that happens automatically; without
  it the values are copied for you to paste in Settings > Secrets and
  variables > Actions, one at a time.

  An existing keystore is never overwritten. Back up the folder it creates:
  losing the key means installed apps can no longer be updated.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\setup_android_signing.ps1
#>
param(
  [string]$Repository = 'ZuanCrisp/Mosix-Music-Player',
  [string]$Directory = (Join-Path $env:USERPROFILE 'mosix-signing'),
  [string]$Alias = 'mosix'
)

$ErrorActionPreference = 'Stop'

function New-Secret([int]$Length = 32) {
  $alphabet = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'
  $bytes = New-Object byte[] $Length
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  -join ($bytes | ForEach-Object { $alphabet[$_ % $alphabet.Length] })
}

$keytool = (Get-Command keytool -ErrorAction SilentlyContinue).Source
if (-not $keytool -and $env:JAVA_HOME) {
  $candidate = Join-Path $env:JAVA_HOME 'bin\keytool.exe'
  if (Test-Path $candidate) { $keytool = $candidate }
}
if (-not $keytool) {
  throw 'keytool was not found. Install a JDK (for example Temurin 21 from https://adoptium.net) and run this again.'
}

$keystore = Join-Path $Directory 'mosix-release.jks'
if (Test-Path $keystore) {
  throw "A keystore already exists at $keystore. Not overwriting it; use that one."
}
New-Item -ItemType Directory -Force -Path $Directory | Out-Null

$password = New-Secret
& $keytool -genkeypair -keystore $keystore -alias $Alias -keyalg RSA -keysize 4096 `
  -validity 10000 -storepass $password -keypass $password `
  -dname 'CN=Mosix, O=ZuanCrisp'
if ($LASTEXITCODE -ne 0 -or -not (Test-Path $keystore)) { throw 'keytool failed.' }

$base64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($keystore))
$notes = Join-Path $Directory 'KEEP-THIS-SAFE.txt'
@(
  "Mosix release signing key - back this folder up and never share it.",
  "Keystore: $keystore",
  "Alias: $Alias",
  "Keystore password: $password",
  "Key password: $password"
) | Set-Content -Path $notes -Encoding UTF8

$secrets = [ordered]@{
  KEYSTORE_BASE64   = $base64
  KEY_ALIAS         = $Alias
  KEYSTORE_PASSWORD = $password
  KEY_PASSWORD      = $password
}

$gh = Get-Command gh -ErrorAction SilentlyContinue
$automatic = $false
if ($gh) {
  & gh auth status *> $null
  if ($LASTEXITCODE -eq 0) {
    foreach ($name in $secrets.Keys) {
      $secrets[$name] | & gh secret set $name --repo $Repository
      if ($LASTEXITCODE -ne 0) { throw "Could not set the secret $name." }
    }
    $automatic = $true
  }
}

if ($automatic) {
  Write-Host "`nDone. The four secrets are set on $Repository." -ForegroundColor Green
} else {
  Write-Host "`nGitHub CLI is not installed or not logged in, so add the secrets by hand:" -ForegroundColor Yellow
  Write-Host "https://github.com/$Repository/settings/secrets/actions/new"
  foreach ($name in $secrets.Keys) {
    Read-Host "`nPress Enter to copy the value of $name to the clipboard" | Out-Null
    Set-Clipboard -Value $secrets[$name]
    Write-Host "Copied. Paste it as the secret named $name."
  }
  Write-Host "`nDone. Add all four secrets, then you are set." -ForegroundColor Green
}
Write-Host "Back up this folder now: $Directory" -ForegroundColor Yellow
