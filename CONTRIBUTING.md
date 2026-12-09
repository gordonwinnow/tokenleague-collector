# Contributing

Fixes and improvements are welcome, especially anything that makes the collector safer or sends less.

## Pull requests

1. Fork this repository and make your change on a branch.
2. Check it runs: `node --check collect.js`, then `node collect.js --preview` (sends nothing, prints exactly what
   would be uploaded).
3. Open a pull request saying what changed and why. If it changes what is uploaded, show the `--preview` output
   before and after.

Keep it dependency-free: the collector uses only Node.js 18+ built-ins, so anyone can read all of it.

## Security issues

Please don't open a public issue for a security problem. Use
[a private report](https://github.com/gordonwinnow/tokenleague-collector/security/advisories/new) instead.

## Releases

Each npm release of `tokenleague` matches a commit here: the files on npm are the same `collect.js`,
`usage-model.js` and `template.html`. Accepted changes ship in the next version.
