<#
.SYNOPSIS
  One-time setup of the Discord Social SDK for Mosix Android builds.

.DESCRIPTION
  Takes the official Discord Social SDK download (the ZIP from the Mosix
  application's Social SDK > Downloads page in the Discord Developer Portal),
  keeps only the Android files Mosix needs (the AAR, the C++ header and the
  license notices), encrypts them with a new random passphrase and stores:

    third_party/discord/discord-android-<version>.zip.gpg   (encrypted SDK)
    third_party/discord/discord-android-sdk.json           (SHA-256 pins)

  and the Actions secret DISCORD_MOBILE_SDK_PASSPHRASE. With the GitHub CLI
  installed and logged in (gh auth login) the two files are committed to main
  and the secret is set automatically. Without it, the files are left in
  %USERPROFILE%\mosix-discord for you to upload, and the passphrase is copied
  to the clipboard for you to paste as the secret.

  Needs GnuPG. Git for Windows includes it (C:\Program Files\Git\usr\bin\gpg.exe).
  The SDK is never uploaded unencrypted.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\setup_discord_sdk_windows.ps1 -SdkZip "$env:USERPROFILE\Downloads\DiscordSocialSdk-1.10.19337.zip"
#>
param(
  [Parameter(Mandatory = $true)][string]$SdkZip,
  [string]$Version = '',
  [string]$Repository = 'ZuanCrisp/Mosix-Music-Player',
  [string]$Branch = 'main',
  [string]$Directory = (Join-Path $env:USERPROFILE 'mosix-discord')
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$required = @(
  'License-Notices.txt',
  'include/discordpp.h',
  'lib/release/discord_partner_sdk.aar'
)

# Windows PowerShell 5.1 turns anything a program writes to stderr into an
# error, which 'Stop' makes fatal even when the program succeeds. Run external
# programs with 'Continue' and judge them by their exit code instead.
function Invoke-Native([scriptblock]$Block) {
  $ErrorActionPreference = 'Continue'
  & $Block
}

# UTF-8 without a byte order mark, which Windows PowerShell 5.1 would add.
function Write-Utf8([string]$Path, [string]$Text) {
  [IO.File]::WriteAllText($Path, $Text, (New-Object Text.UTF8Encoding $false))
}

function New-Secret([int]$Length = 48) {
  $alphabet = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789'
  $bytes = New-Object byte[] $Length
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($bytes)
  -join ($bytes | ForEach-Object { $alphabet[$_ % $alphabet.Length] })
}

$SdkZip = (Resolve-Path $SdkZip).Path
if (-not $Version) {
  $match = [regex]::Match([IO.Path]::GetFileName($SdkZip), '\d+\.\d+\.\d+')
  if ($match.Success) { $Version = $match.Value }
}
if (-not $Version) {
  $Version = Read-Host 'SDK version (for example 1.10.19337, shown on the Discord download page)'
}
if ($Version -notmatch '^\d+\.\d+\.\d+$') { throw "Not a version number: $Version" }

$gpg = (Get-Command gpg -ErrorAction SilentlyContinue).Source
if (-not $gpg) {
  foreach ($candidate in @("$env:ProgramFiles\Git\usr\bin\gpg.exe", "${env:ProgramFiles(x86)}\GnuPG\bin\gpg.exe", "$env:ProgramFiles\GnuPG\bin\gpg.exe")) {
    if ($candidate -and (Test-Path $candidate)) { $gpg = $candidate; break }
  }
}
if (-not $gpg) { throw 'GnuPG was not found. Install Git for Windows (https://git-scm.com) and run this again.' }

New-Item -ItemType Directory -Force -Path $Directory | Out-Null
$work = Join-Path $Directory "work-$Version"
if (Test-Path $work) { Remove-Item -Recurse -Force $work }
New-Item -ItemType Directory -Force -Path $work | Out-Null

# Copy exactly the three Android files out of the official download.
$pins = [ordered]@{}
$archive = [IO.Compression.ZipFile]::OpenRead($SdkZip)
try {
  foreach ($relative in $required) {
    $entries = @($archive.Entries | Where-Object {
      $_.Name -ne '' -and ($_.FullName -eq $relative -or $_.FullName.EndsWith('/' + $relative))
    })
    if ($entries.Count -ne 1) { throw "The SDK ZIP must contain exactly one $relative (found $($entries.Count))." }
    $target = Join-Path $work $relative
    New-Item -ItemType Directory -Force -Path (Split-Path $target) | Out-Null
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entries[0], $target, $true)
    $pins[$relative] = (Get-FileHash -Algorithm SHA256 $target).Hash.ToLowerInvariant()
  }
} finally {
  $archive.Dispose()
}

$payload = Join-Path $Directory "discord-android-$Version.zip"
if (Test-Path $payload) { Remove-Item -Force $payload }
$zip = [IO.Compression.ZipFile]::Open($payload, 'Create')
try {
  foreach ($relative in $required) {
    [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, (Join-Path $work $relative), $relative) | Out-Null
  }
} finally {
  $zip.Dispose()
}
Remove-Item -Recurse -Force $work

$passphrase = New-Secret
$encrypted = "$payload.gpg"
if (Test-Path $encrypted) { Remove-Item -Force $encrypted }
# A file without a trailing newline, so the passphrase is exactly what CI gets.
$passFile = Join-Path $Directory 'passphrase.tmp'
[IO.File]::WriteAllText($passFile, $passphrase)
Invoke-Native {
  & $gpg --batch --yes --quiet --no-symkey-cache --pinentry-mode loopback `
    --passphrase-file $passFile --symmetric --cipher-algo AES256 --output $encrypted $payload 2>&1 |
    ForEach-Object { Write-Host "$_" }
}
$encryptFailed = $LASTEXITCODE -ne 0
Remove-Item -Force $passFile
if ($encryptFailed -or -not (Test-Path $encrypted)) { throw 'GnuPG could not encrypt the SDK.' }
Remove-Item -Force $payload

$pinFile = Join-Path $Directory 'discord-android-sdk.json'
Write-Utf8 $pinFile ((([ordered]@{ version = $Version; files = $pins }) | ConvertTo-Json -Depth 3) + "`n")
Write-Utf8 (Join-Path $Directory 'KEEP-THIS-SAFE.txt') ((@(
  'Mosix Discord SDK passphrase - keep it private, it is also the GitHub secret',
  'DISCORD_MOBILE_SDK_PASSPHRASE. You only need it again to re-encrypt the SDK.',
  "Passphrase: $passphrase"
) -join "`r`n") + "`r`n")

$sizeMb = [math]::Round((Get-Item $encrypted).Length / 1MB, 1)
Write-Host "Encrypted Android SDK $Version ($sizeMb MB): $encrypted"

$gh = Get-Command gh -ErrorAction SilentlyContinue
$automatic = $false
if ($gh) {
  Invoke-Native { & gh auth status *> $null }
  if ($LASTEXITCODE -eq 0) { $automatic = $true }
}

if ($automatic) {
  Invoke-Native { & gh secret set DISCORD_MOBILE_SDK_PASSPHRASE --repo $Repository --body $passphrase 2>&1 | ForEach-Object { Write-Host "$_" } }
  if ($LASTEXITCODE -ne 0) { throw 'Could not set the secret DISCORD_MOBILE_SDK_PASSPHRASE.' }
  foreach ($file in @($encrypted, $pinFile)) {
    $name = [IO.Path]::GetFileName($file)
    $path = "third_party/discord/$name"
    $body = Join-Path $Directory "$name.upload.json"
    $existing = Invoke-Native { & gh api "repos/$Repository/contents/${path}?ref=${Branch}" --jq .sha 2>$null }
    $found = $LASTEXITCODE -eq 0
    $request = [ordered]@{
      message = "chore: add the Discord SDK for Android ($name)"
      content = [Convert]::ToBase64String([IO.File]::ReadAllBytes($file))
      branch  = $Branch
    }
    if ($found -and $existing) { $request.sha = "$existing".Trim() }
    Write-Utf8 $body ($request | ConvertTo-Json -Compress)
    $output = Invoke-Native { & gh api -X PUT "repos/$Repository/contents/$path" --input $body 2>&1 }
    $failed = $LASTEXITCODE -ne 0
    Remove-Item -Force $body
    if ($failed) { $output | ForEach-Object { Write-Host "$_" }; throw "Could not upload $path." }
    Write-Host "Uploaded $path to $Branch."
  }
  Write-Host "`nDone. The secret is set and the SDK files are on $Branch. Tell your assistant to rebuild." -ForegroundColor Green
} else {
  Write-Host "`nGitHub CLI is not installed or not logged in. Two steps by hand:" -ForegroundColor Yellow
  Write-Host "1. Upload these two files into the folder third_party/discord on branch ${Branch}:"
  Write-Host "   $encrypted"
  Write-Host "   $pinFile"
  Write-Host "   https://github.com/$Repository/upload/$Branch/third_party/discord"
  if ($sizeMb -ge 25) {
    Write-Host "   The encrypted file is over 25 MB, which the website refuses. Install the GitHub CLI" -ForegroundColor Yellow
    Write-Host "   (https://cli.github.com), run 'gh auth login', then run this script again." -ForegroundColor Yellow
  }
  Write-Host "2. Add the secret: https://github.com/$Repository/settings/secrets/actions/new"
  Read-Host "`nPress Enter to copy the passphrase to the clipboard" | Out-Null
  Set-Clipboard -Value $passphrase
  Write-Host 'Copied. Paste it as the secret named DISCORD_MOBILE_SDK_PASSPHRASE.'
}
Write-Host "The passphrase is also saved in $Directory\KEEP-THIS-SAFE.txt" -ForegroundColor Yellow
