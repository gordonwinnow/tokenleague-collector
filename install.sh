#!/bin/sh
# Token League setup for macOS and Linux.
# Downloads the usage collector into ~/claude-usage-monitor, links it to your league account with
# the one-time setup code, uploads your first totals, and schedules it every 30 minutes
# (launchd on macOS, a systemd user timer or crontab on Linux).
# It only reads the local usage logs of Claude Code and Codex (token counts and plan usage, never prompts or files); what it uploads: `node ~/claude-usage-monitor/collect.js --preview`
# Usage: sh install.sh <setup code>
set -eu
BASE="https://tokenleague.app"
CODE="${1:-}"
if [ -z "$CODE" ]; then echo "Usage: sh install.sh <setup code>"; exit 1; fi

# Shells started by AI apps often skip the login profile, so Node installed by Homebrew, nvm, Volta or
# fnm can be missing from PATH. Look in those places before giving up.
PATH="$PATH:/opt/homebrew/bin:/usr/local/bin:$HOME/.volta/bin:$HOME/.local/bin"
if ! command -v node >/dev/null 2>&1 && [ -s "$HOME/.nvm/nvm.sh" ]; then . "$HOME/.nvm/nvm.sh" >/dev/null 2>&1 || true; fi
if ! command -v node >/dev/null 2>&1; then
  for d in "$HOME"/.nvm/versions/node/*/bin "$HOME"/.local/share/fnm/node-versions/*/installation/bin "$HOME"/Library/Application\ Support/fnm/node-versions/*/installation/bin; do
    if [ -x "$d/node" ]; then PATH="$d:$PATH"; fi
  done
fi
export PATH
if ! command -v node >/dev/null 2>&1; then
  echo "Node.js 18 or newer is required (macOS: brew install node or the installer from https://nodejs.org; Linux: your package manager or https://nodejs.org)."
  exit 1
fi
node -e 'process.exit(+process.versions.node.split(".")[0] >= 18 ? 0 : 1)' || { echo "Node.js 18 or newer is required (found $(node --version)). Install a newer one from https://nodejs.org."; exit 1; }

fetch() {
  if command -v curl >/dev/null 2>&1; then curl -fsSL "$1" -o "$2"
  elif command -v wget >/dev/null 2>&1; then wget -qO "$2" "$1"
  else echo "Neither curl nor wget is installed."; return 1; fi
}
DIR="$HOME/claude-usage-monitor"
mkdir -p "$DIR"
for f in collect.js usage-model.js template.html; do
  fetch "$BASE/client/$f" "$DIR/$f.tmp" || { echo "Could not download $BASE/client/$f. If this runs in a sandbox without network access, run it again outside the sandbox."; exit 1; }
  mv "$DIR/$f.tmp" "$DIR/$f"
done
node "$DIR/collect.js" --link "$BASE" "$CODE"
node "$DIR/collect.js" --install
echo ""
echo "Done. Collector: $DIR/collect.js"
echo "Your own dashboard: $DIR/dashboard.html"
