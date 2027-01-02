'use strict';
// deploy/update.sh: which game server it restarts first. Runs the real script with a made-up `docker` that plays the
// servers, so nothing here touches a real one.
const test = require('node:test');
const assert = require('node:assert');
const fs = require('node:fs');
const os = require('node:os');
const path = require('node:path');
const { spawnSync } = require('node:child_process');

// State: one file per seat: "<running 0/1> <image> <boot> <online> <raids>". Draining a seat empties it.
const DOCKER = `#!/usr/bin/env bash
S="$STATE"
all="$*"; last="\${!#}"
seat() { read -r run image boot online raids < "$S/$1"; }
case "$all" in
  "pull "*) ;;
  "image inspect"*) case "$last" in bloxov/*) cat "$S/old";; *) echo new;; esac;;
  "inspect -f"*) seat "$last"; echo "$image";;
  "tag "*) echo new > "$S/old";;
  "image prune"*) ;;
  "run "*) echo samehash;;
  *"ps --status running --services") echo db; echo api; echo door
    for f in 1 2 3 4; do seat $f; [ "$run" = 1 ] && echo "game$f"; done; true;;
  *"ps -q game"*) echo "\${last#game}";;
  *"admin.js servers") for f in 1 2 3 4; do seat $f; [ "$run" = 1 ] && echo "$f boot=$boot online=$online raids=$raids/2 version=x"; done; true;;
  *"admin.js drain "*) seat "$last"; echo "drain $last raids=$raids" >> "$S/log"; echo "1 $image $boot 0 0" > "$S/$last";;
  *"--force-recreate game"*) n="\${last#game}"; echo "up $n" >> "$S/log"
    seat "$n"; [ -e "$S/broken" ] && exit 0; echo "1 new $((boot + 100)) 0 0" > "$S/$n";;
esac
`;

function run(seats, args = [], extra = {}) {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), 'bloxov-update-'));
  try {
    const state = path.join(root, 'state');
    for (const dir of ['bin', 'state', 'pools/pc']) fs.mkdirSync(path.join(root, dir), { recursive: true });
    fs.writeFileSync(path.join(root, 'bin/docker'), DOCKER, { mode: 0o755 });
    fs.writeFileSync(path.join(root, 'bin/sleep'), '#!/bin/sh\n', { mode: 0o755 });
    fs.writeFileSync(path.join(root, 'pools/pc/.env'), 'POOL=pc\nGAMES=4\nIMAGE=example/game:live\n');
    fs.writeFileSync(path.join(state, 'old'), 'old\n');
    fs.writeFileSync(path.join(state, 'log'), '');
    if (extra.broken) fs.writeFileSync(path.join(state, 'broken'), '');
    seats.forEach((line, i) => fs.writeFileSync(path.join(state, String(i + 1)), line + '\n'));
    const out = spawnSync('bash', [path.join(__dirname, '../../deploy/update.sh'), ...args], {
      env: { ...process.env, PATH: path.join(root, 'bin') + ':' + process.env.PATH, BLOXOV_ROOT: root, STATE: state },
      encoding: 'utf8', timeout: 30000,
    });
    const log = fs.readFileSync(path.join(state, 'log'), 'utf8').trim().split('\n').filter(Boolean);
    return { code: out.status, out: out.stdout + out.stderr, log, up: log.filter((l) => l.startsWith('up')).map((l) => Number(l.slice(3))) };
  } finally {
    fs.rmSync(root, { recursive: true, force: true });
  }
}

test('an update starts with the empty servers, and the busiest goes last', () => {
  const r = run(['1 old 1 12 2', '1 old 2 6 1', '1 old 3 2 0', '1 old 4 0 0']);
  assert.equal(r.code, 0, r.out);
  assert.deepEqual(r.up, [4, 3, 2, 1]);
  assert.deepEqual(r.log.slice(0, 2), ['drain 4 raids=0', 'up 4'], 'one at a time: emptied, then restarted');
});

test('a server that is down comes before one that is up', () => {
  const r = run(['1 old 1 0 0', '1 old 2 0 0', '0 old 3 0 0', '1 old 4 6 1']);
  assert.equal(r.code, 0, r.out);
  assert.deepEqual(r.up, [3, 1, 2, 4]);
});

test('servers already on the new version are left alone, but the nightly restart does them all', () => {
  const seats = ['1 new 1 6 1', '1 old 2 0 0', '1 new 3 0 0', '1 new 4 0 0'];
  assert.deepEqual(run(seats).up, [2]);
  assert.deepEqual(run(seats, ['pc', '--restart']).up, [2, 3, 4, 1]);
});

test('a new version that does not come up stops after one server', () => {
  const r = run(['1 old 1 6 1', '1 old 2 0 0', '1 old 3 0 0', '1 old 4 0 0'], [], { broken: true });
  assert.equal(r.code, 1, r.out);
  assert.deepEqual(r.up, [2]);
});
