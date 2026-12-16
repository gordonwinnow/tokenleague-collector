# Token League setup for Windows.
# Downloads the usage collector into %USERPROFILE%\claude-usage-monitor, checks each file against the SHA-256
# hashes below (the same files as the GitHub release), links it to your league account with the one-time
# setup code, uploads your first totals, and adds a Task Scheduler job that runs it every 4 hours while
# you're signed in.
# It reads your Claude and Codex logs on this computer to count usage. Connecting sends this computer's name and system, your
# display name, Claude and ChatGPT plans, time zone, one-way codes of your Claude and ChatGPT account IDs and up to 120 days of past usage; after that, usage
# only (token totals and plan limits). Never prompts, replies, code, or file or folder names. To see what it uploads: node "$HOME\claude-usage-monitor\collect.js" --preview
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1 -Code <setup code>
param([Parameter(Mandatory = $true)][string]$Code)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$Base = '__BASE__'

# Release files and their SHA-256 hashes. Written by `node tools/stamp-installers.js`; don't edit by hand.
# @@HASHES-BEGIN
$Version = '2.10.7'
$Hashes = @{
  'collect.js'     = '5d64febc824a63a0d377636d0df715f9bc8e44b39cf070ff98a58f0543c9030a'
  'usage-model.js' = 'edc88947bfce14fbe2bb0c2ed08e48540e9597db0cdc403677ed9e5ded6e06af'
  'template.html'  = '423f132eaa1ee52a4521709b88edce5ee13a21fc394bc26e4eff26430ed1c890'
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
