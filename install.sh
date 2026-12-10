#!/bin/sh
# Token League setup for macOS and Linux.
# Downloads the usage collector into ~/claude-usage-monitor, checks each file against the SHA-256 hashes
# below (the same files as the GitHub release), links it to your league account with the one-time setup
# code, uploads your first totals, and schedules it every 30 minutes
# (launchd on macOS, a systemd user timer or crontab on Linux).
# It reads your Claude and Codex logs on this computer to count usage. Connecting sends this computer's name and system, your
# Claude display name (or login name), plan, time zone, a one-way account code and up to 120 days of past usage; after that, usage
# only (token totals and plan limits). Never prompts, replies, code, or file or folder names. To see what it uploads: `node ~/claude-usage-monitor/collect.js --preview`
# Usage: sh install.sh <setup code>
set -eu
BASE="https://tokenleague.app"
CODE="${1:-}"
if [ -z "$CODE" ]; then echo "Usage: sh install.sh <setup code>"; exit 1; fi

# Release files and their SHA-256 hashes. Written by `node tools/stamp-installers.js`; don't edit by hand.
# @@HASHES-BEGIN
VERSION="2.9.3"
SHA_collect_js="8ed9c4f408bfed0eb879652ada7ab99a9518eeb96096969b41906fa8ff95fd85"
SHA_usage_model_js="06bf8be97ebe1c11a651c4c76afb3b4743a9fe07e1ef347e4ba3b25cf9bcadbf"
SHA_template_html="4c43e017161d3196e5db801c673d3052d22eb6b2a0bf235b5f5e258496f1c4bf"
# @@HASHES-END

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
  if command -v curl >/dev/null 2>&1; then curl -fsSL --proto '=https' --tlsv1.2 "$1" -o "$2"
  elif command -v wget >/dev/null 2>&1; then wget -qO "$2" "$1"
  else echo "Neither curl nor wget is installed."; return 1; fi
}
# Node is already required, so it computes the hash: no dependence on sha256sum or shasum being present.
sha256() { node -e 'process.stdout.write(require("crypto").createHash("sha256").update(require("fs").readFileSync(process.argv[1])).digest("hex"))' "$1"; }

DIR="$HOME/claude-usage-monitor"
mkdir -p "$DIR"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# Download and check every file first; nothing in $DIR is replaced unless all three match.
for f in collect.js usage-model.js template.html; do
  fetch "$BASE/client/$f" "$TMP/$f" || { echo "Could not download $BASE/client/$f. If this runs in a sandbox without network access, run it again outside the sandbox."; exit 1; }
  var="SHA_$(echo "$f" | tr '.-' '__')"
  eval "want=\$$var"
  got="$(sha256 "$TMP/$f")"
  if [ "$got" != "$want" ]; then
    echo "Stopped: $f from $BASE does not match collector $VERSION (expected sha256 $want, got $got)."
    echo "Nothing was installed. Get the installer for the current release from https://github.com/gordonwinnow/tokenleague-collector"
    exit 1
  fi
done
for f in collect.js usage-model.js template.html; do mv "$TMP/$f" "$DIR/$f"; done
echo "Collector $VERSION downloaded and verified."
node "$DIR/collect.js" --link "$BASE" "$CODE"
node "$DIR/collect.js" --install
echo ""
echo "Done. Collector: $DIR/collect.js"
echo "Your own dashboard: $DIR/dashboard.html"
