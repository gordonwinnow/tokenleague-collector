# Token League collector

[![npm version](https://img.shields.io/npm/v/tokenleague)](https://www.npmjs.com/package/tokenleague) [![npm downloads](https://img.shields.io/npm/dm/tokenleague)](https://www.npmjs.com/package/tokenleague)

The program that runs on your computer for [Token League](https://tokenleague.app), a leaderboard of AI token usage.
It reads the local usage logs of Claude Code and Codex and uploads your usage. One file, Node 18+, no dependencies.

This repository is the source of what `https://tokenleague.app/client/collect.js` and the install scripts serve,
so you can read it before running it.

## What it reads, and what it sends

It reads these on your computer:

| Reads | For |
|---|---|
| Claude Code and Cowork logs (`~/.claude/projects` and the Claude app's sessions) | Tokens, models, times and limit hits |
| The Claude app's plan usage history | Plan usage % |
| Codex logs (`~/.codex/sessions` and `archived_sessions`) | Tokens, models, plan and plan usage % |
| `~/.claude.json` | Your plan, display name and account ID, and whether an API key is set up (never the key itself) |

Your local `dashboard.html` also shows project names. They stay on your computer.

## What it sends

**Once, when you connect a computer**

- Its name and system, a display name, your Claude and ChatGPT plans and time zone. The computer's name is visible
  only to you and the league owner. To send a label instead, set `TOKENLEAGUE_DEVICE_NAME` (for example `laptop`).
- One-way SHA-256 codes of your Claude and ChatGPT account IDs, so each account counts once.
- Up to 120 days of past usage.
- If you agree to a profile when joining, your AI writes public roles and a one-line status from your recent project
  folder names. Only the finished profile is sent, not the folder names.

**After that, every 4 hours while the computer is on: usage only**

- Token totals by day and model family, with reply counts and estimated cost.
- Plan limits: timed readings of % used, resets, limit hits and the estimated limit size.
- The collector version, for update reminders.

Each upload refreshes up to the last 120 days. To change how often, run `npx tokenleague --every 1h`
(30m, 1h, 2h, 4h, 6h, 8h, 12h or 24h). Versions before 2.9.4 upload every 30 minutes; to switch, run
`npx tokenleague@2.10.6 --install`. If you set up the Claude app's plan-usage check, it adds a reading on its own
schedule (every 4 hours). A check-in code you make with `--code` also holds the plan, time zone, system and computer name.

**Never sent:** prompts, replies, code, or file or folder names. The collector opens your usage logs in full on your
computer to find the token counts. It doesn't update itself: the background job keeps running the version you installed.

Run `node collect.js --preview` to print the exact upload without sending anything.

## One command

With Node.js 18 or newer:

```sh
npx tokenleague@2.10.6 --preview    # see what would be sent; sends nothing
npx tokenleague@2.10.6 --connect
```

Name the version: plain `npx tokenleague` runs whatever was published last, and the background job then runs
that copy. Run with no options on a computer that isn't connected, it asks before sending anything.
It prints a link and a code and opens the link. Approve it on the site (or join there), and it uploads.
Run in a terminal, it then offers to upload every 4 hours (`npx tokenleague --install` does the same).
It keeps its history in `~/.tokenleague`, or in `~/claude-usage-monitor` if you set it up there before.

The same works from a copy of this repository: `node collect.js --connect`.

## Install it yourself

You need Node.js 18 or newer and a setup code from <https://tokenleague.app/connect> (or the join page).

```sh
mkdir tokenleague && cd tokenleague
curl -fsSLO https://tokenleague.app/client/collect.js
curl -fsSLO https://tokenleague.app/client/usage-model.js
curl -fsSLO https://tokenleague.app/client/template.html

node collect.js --preview                                 # see exactly what would be sent; sends nothing
node collect.js --link https://tokenleague.app <setup code>   # connect and upload once
node collect.js --install                                 # optional: upload every 4 hours
```

On Windows, use `curl.exe` in PowerShell (plain `curl` there is a different command). Or clone this repository
and run the same `node collect.js` commands from it.

`install.sh` and `install.ps1` check each file against the SHA-256 hashes written into them for the release
(`node tools/stamp-installers.js` writes them) and install nothing if one differs.

To send a label of your choosing instead of the computer's name, set `TOKENLEAGUE_DEVICE_NAME` (for example
`TOKENLEAGUE_DEVICE_NAME=laptop`) when connecting or making a check-in code.

Check that what the site serves matches this repository:

```sh
curl -fsSL https://tokenleague.app/client/collect.js | diff - collect.js && echo "same"
```

## Stop or remove it

```sh
node collect.js --uninstall    # remove the background job
node collect.js --unlink       # disconnect from the league (stops uploads)
```

Then delete the folder. To delete what was uploaded, remove the computer (or your account) in Settings on the site.

## Other commands

```
node collect.js                     scan, update your local dashboard.html, upload if linked
node collect.js --code              print a check-in code to paste on the site, for computers that can't upload
node collect.js --signin            print a one-time sign-in link for the site
node collect.js --every 1h          change how often it uploads (30m, 1h, 2h, 4h, 6h, 8h, 12h or 24h)
node collect.js --country CA        set the country/region flag next to your name (or "none")
```

## License

MIT, see [LICENSE](LICENSE).
