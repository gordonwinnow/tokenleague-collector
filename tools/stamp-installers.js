#!/usr/bin/env node
// Writes the collector version and the SHA-256 of each release file into install.sh and install.ps1, so the
// installers refuse files that differ from this release. Run it before tagging a release, and publish the
// installers from the same commit:  node tools/stamp-installers.js
// With --check it changes nothing and exits 1 if the installers are out of date (for CI).
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');

const ROOT = path.join(__dirname, '..');
const FILES = ['collect.js', 'usage-model.js', 'template.html'];
const check = process.argv.includes('--check');

const version = (/const VERSION = '([\d.]+)'/.exec(fs.readFileSync(path.join(ROOT, 'collect.js'), 'utf8')) || [])[1];
if (!version) throw new Error('VERSION not found in collect.js');
const hash = f => crypto.createHash('sha256').update(fs.readFileSync(path.join(ROOT, f))).digest('hex');
const sums = Object.fromEntries(FILES.map(f => [f, hash(f)]));

const blocks = {
  'install.sh': [
    `VERSION="${version}"`,
    ...FILES.map(f => `SHA_${f.replace(/[.-]/g, '_')}="${sums[f]}"`),
  ],
  'install.ps1': [
    `$Version = '${version}'`,
    '$Hashes = @{',
    ...FILES.map(f => `  ${`'${f}'`.padEnd(16)} = '${sums[f]}'`),
    '}',
  ],
};

let stale = false;
for (const [file, lines] of Object.entries(blocks)) {
  // The installers sit next to collect.js here, and in server/install/ in the site's repository.
  const p = [path.join(ROOT, file), path.join(ROOT, 'server', 'install', file)].find(f => fs.existsSync(f));
  if (!p) throw new Error(`${file} not found`);
  const src = fs.readFileSync(p, 'utf8');
  const re = /(# @@HASHES-BEGIN\r?\n)[\s\S]*?(# @@HASHES-END)/;
  if (!re.test(src)) throw new Error(`hash block markers missing in ${file}`);
  const out = src.replace(re, (_, a, b) => a + lines.join('\n') + '\n' + b);
  if (out !== src) {
    stale = true;
    if (!check) { fs.writeFileSync(p, out); console.log(`updated ${file}`); }
    else console.log(`${file} is out of date`);
  }
}
for (const f of FILES) console.log(`${sums[f]}  ${f}`);
if (check && stale) process.exitCode = 1;
