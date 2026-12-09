# Token League collector

The program that runs on your computer for [Token League](https://tokenleague.app), a leaderboard of AI token usage.
It reads the local usage logs of Claude Code and Codex and uploads daily totals. One file, Node 18+, no dependencies.

This repository is the source of what `https://tokenleague.app/client/collect.js` and the install scripts serve,
so you can read it before running it.

## What it reads, and what it sends

| Reads (on your computer) | Sends to the league |
|---|---|
| Claude Code transcripts in `~/.claude/projects` (only the token-usage fields of each reply) | Daily totals per app: tokens (input, output, cache), replies, API-price value, model families |
| Codex session logs in `~/.codex/sessions` (token counts and plan-limit percentages) | Plan usage: 5-hour and weekly % with their reset times |
| `~/.claude.json`, the `oauthAccount` entry only | Plan name; a suggested display name when you join; when linking only, a one-way SHA-256 fingerprint of the account id (never printed or put in check-in codes) |
| | Your time zone (also a first guess at the country flag next to your name), the computer's name (shown only to you), the collector version |

Never sent: prompts, replies, files, code, project or folder names. Run `node collect.js --preview` to print the
exact upload without sending anything.

## One command

Once the `tokenleague` package is on npm:

```sh
npx tokenleague@2.9.2 --preview    # see what would be sent; sends nothing
npx tokenleague@2.9.2 --connect
```

Name the version: plain `npx tokenleague` runs whatever was published last, and the background job then runs
that copy. Run with no options on a computer that isn't connected, it asks before sending anything.
It prints a link and a code and opens the link. Approve it on the site (or join there), and it uploads.
Run in a terminal, it then offers to upload every 30 minutes (`npx tokenleague --install` does the same).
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
node collect.js --install                                 # optional: upload every 30 minutes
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
node collect.js --uninstall    # remove the 30-minute background job
node collect.js --unlink       # disconnect from the league (stops uploads)
```

Then delete the folder. To delete what was uploaded, remove the computer (or your account) in Settings on the site.

## Other commands

```
node collect.js                     scan, update your local dashboard.html, upload if linked
node collect.js --code              print a check-in code to paste on the site, for computers that can't upload
node collect.js --signin            print a one-time sign-in link for the site
node collect.js --country CA        set the country/region flag next to your name (or "none")
```

## License

MIT, see [LICENSE](LICENSE).
