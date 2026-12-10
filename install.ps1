# Token League setup for Windows.
# Downloads the usage collector into %USERPROFILE%\claude-usage-monitor, checks each file against the SHA-256
# hashes below (the same files as the GitHub release), links it to your league account with the one-time
# setup code, uploads your first totals, and adds a Task Scheduler job that runs it every 30 minutes while
# you're signed in.
# It reads your Claude and Codex logs on this computer to count usage. Connecting sends this computer's name and system, your
# Claude display name (or login name), plan, time zone, a one-way account code and up to 120 days of past usage; after that, usage
# only (token totals and plan limits). Never prompts, replies, code, or file or folder names. To see what it uploads: node "$HOME\claude-usage-monitor\collect.js" --preview
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 -Code <setup code>
param([Parameter(Mandatory = $true)][string]$Code)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Base = 'https://tokenleague.app'

# Release files and their SHA-256 hashes. Written by `node tools/stamp-installers.js`; don't edit by hand.
# @@HASHES-BEGIN
$Version = '2.9.3'
$Hashes = @{
  'collect.js'     = '8ed9c4f408bfed0eb879652ada7ab99a9518eeb96096969b41906fa8ff95fd85'
  'usage-model.js' = '06bf8be97ebe1c11a651c4c76afb3b4743a9fe07e1ef347e4ba3b25cf9bcadbf'
  'template.html'  = '4c43e017161d3196e5db801c673d3052d22eb6b2a0bf235b5f5e258496f1c4bf'
}
# @@HASHES-END

# Older Windows PowerShell can default to TLS versions the site doesn't accept.
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}

# A shell started before Node was installed has an old PATH. Reload it, then look in the usual install folders.
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User') + ';' + $env:Path
}
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  $dirs = @("$env:ProgramFiles\nodejs", "$env:LOCALAPPDATA\Programs\nodejs", "$env:APPDATA\nvm\current", "$env:LOCALAPPDATA\Volta\bin", "$env:ProgramFiles\Volta")
  $dirs += @(Get-ChildItem -Directory "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\OpenJS.NodeJS*\*" -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName })
  foreach ($d in $dirs) { if ($d -and (Test-Path (Join-Path $d 'node.exe'))) { $env:Path = "$d;$env:Path"; break } }
}
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  throw 'Node.js 18 or newer is required. Install it with: winget install OpenJS.NodeJS.LTS (or the installer from https://nodejs.org), then run this again.'
}
$major = [int]((node -p "process.versions.node.split('.')[0]") | Out-String).Trim()
if ($major -lt 18) { throw "Node.js 18 or newer is required (found $(node --version)). Install a newer one from https://nodejs.org." }

$Dir = Join-Path $HOME 'claude-usage-monitor'
New-Item -ItemType Directory -Force -Path $Dir | Out-Null
$Tmp = Join-Path ([IO.Path]::GetTempPath()) ('tokenleague-' + [guid]::NewGuid())
New-Item -ItemType Directory -Force -Path $Tmp | Out-Null
try {
  # Download and check every file first; nothing in $Dir is replaced unless all three match.
  foreach ($f in 'collect.js', 'usage-model.js', 'template.html') {
    $out = Join-Path $Tmp $f
    try { Invoke-WebRequest -UseBasicParsing -Uri "$Base/client/$f" -OutFile $out }
    catch { throw "Could not download $Base/client/$f ($($_.Exception.Message)). If this runs in a sandbox without network access, run it again outside the sandbox." }
    $got = (Get-FileHash -Algorithm SHA256 -Path $out).Hash.ToLowerInvariant()
    if ($got -ne $Hashes[$f]) {
      throw "Stopped: $f from $Base does not match collector $Version (expected sha256 $($Hashes[$f]), got $got). Nothing was installed. Get the installer for the current release from https://github.com/gordonwinnow/tokenleague-collector"
    }
  }
  foreach ($f in 'collect.js', 'usage-model.js', 'template.html') { Move-Item -Force -Path (Join-Path $Tmp $f) -Destination (Join-Path $Dir $f) }
} finally { Remove-Item -Recurse -Force -Path $Tmp -ErrorAction SilentlyContinue }
Write-Host "Collector $Version downloaded and verified."

$Collector = Join-Path $Dir 'collect.js'
node $Collector --link $Base $Code
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
node $Collector --install
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Host ''
Write-Host "Done. Collector: $Collector"
Write-Host "Your own dashboard: $(Join-Path $Dir 'dashboard.html')"
