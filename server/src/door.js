'use strict';
// The front door (0.41.82; docs/context/ONLINE.md, "Several game servers"): players connect to one address, and this
// hands each connection to one of the game servers on the host. Caddy (deploy/Caddyfile) does the TLS in front of it.
//
//   /          the first server with room: they fill up one after the other, so people who are on at the same time
//              share a queue. (A server where every raid is taken comes after those with one free.)
//   /s/<seat>  that server: a player another server sent on (ServerRing in the game). Gone? Then like "/".
//   /health    for an uptime checker: 200 while at least one game server is up, with the player counts.
//
// It never looks inside the traffic: once a server is picked it copies bytes both ways. It asks the Stash API once a
// second how full the servers are, and keeps using the last answer if that stops answering. It keeps one address from
// taking all the room (PER_IP connections at once, NEW_PER_MINUTE new ones).
//
// Settings (environment): STASH_API_URL, STASH_API_TOKEN, DOOR_PORT (9000), DOOR_HOST (0.0.0.0), DOOR_TARGET (where the
// server on a seat is, "game%d:9080"), DOOR_PER_IP (24), DOOR_NEW_PER_MINUTE (60).

const http = require('node:http');
const net = require('node:net');

const STALE_MS = 20000; // the last answer about the servers is used this long

class Door {
  constructor({ list, target = 'game%d:9080', perIp = 24, newPerMinute = 60, now = Date.now, log = console.log }) {
    Object.assign(this, { list, target, perIp, newPerMinute, now, log });
    this.servers = [];
    this.heardAt = 0;
    this.open = new Map(); // address -> connections now
    this.recent = new Map(); // address -> [minute, new connections in it]
    this.sent = new Map(); // seat -> players sent there since we last heard how full it is
    this.bad = new Map(); // seat -> time until which it's passed over (it didn't take a connection)
  }

  async refresh() {
    try {
      const reply = await this.list();
      if (!Array.isArray(reply.servers)) return;
      this.servers = reply.servers.map((s) => ({ seat: Number(s.seat), drain: s.drain === true, ...pickCounts(s.status || {}) }));
      this.heardAt = this.now();
      this.sent.clear();
    } catch { /* (the last answer stands) */ }
    const minute = Math.floor(this.now() / 60000);
    for (const [ip, [m]] of this.recent) if (m !== minute) this.recent.delete(ip);
  }

  known() {
    return this.now() - this.heardAt < STALE_MS ? this.servers : [];
  }

  // Which server a new connection goes to (0 = none has room). `wanted`: the seat in /s/<seat>. `not`: seats that
  // have just failed this connection.
  // `version`: the game's net version (docs/context/ONLINE.md): during an update there are servers of both.
  pick(wanted = 0, not = [], version = 0) {
    let up = this.known().filter((s) => !not.includes(s.seat) && !(this.bad.get(s.seat) > this.now()));
    if (up.some((s) => s.seat === wanted)) return wanted; // (even full or emptying: its raid may be the one they're in)
    const same = up.filter((s) => s.net_version === version);
    if (same.length) up = same; // (none: any server, which tells the player to update or to wait)
    // (one that's being emptied only when there's no other: it sends them on as soon as there is)
    const room = up.filter((s) => s.online + (this.sent.get(s.seat) || 0) < s.max_online);
    room.sort((a, b) => a.drain - b.drain || (b.raids < b.max_raids) - (a.raids < a.max_raids) || a.seat - b.seat);
    return room.length ? room[0].seat : 0;
  }

  // Why this address can't open another connection ('' = it can). Counts it.
  admit(ip) {
    const minute = Math.floor(this.now() / 60000);
    const [m, n] = this.recent.get(ip) || [minute, 0];
    const count = m === minute ? n + 1 : 1;
    this.recent.set(ip, [minute, count]);
    if (count > this.newPerMinute) return 'too many connections a minute';
    if ((this.open.get(ip) || 0) >= this.perIp) return 'too many connections';
    return '';
  }

  health() {
    const servers = this.known();
    const sum = (key) => servers.reduce((t, s) => t + s[key], 0);
    return { ok: servers.length > 0, servers: servers.length, online: sum('online'), raids: sum('raids'), max_raids: sum('max_raids') };
  }

  upgrade(req, socket, head) {
    socket.on('error', () => socket.destroy());
    const refuse = (status, why) => {
      socket.end(`HTTP/1.1 ${status}\r\nConnection: close\r\nContent-Length: 0\r\n\r\n`);
      this.log(`door: turned a connection away (${why})`); // (never the address: privacy)
    };
    const ip = clientIp(req);
    const why = this.admit(ip);
    if (why) return refuse('429 Too Many Requests', why);
    const [path, query] = req.url.split('?');
    const wanted = Number((/^\/s\/(\d{1,3})\/?$/.exec(path) || [])[1] || 0);
    const version = Number(new URLSearchParams(query).get('net')) || 0;
    this.open.set(ip, (this.open.get(ip) || 0) + 1);
    let counted = true;
    socket.on('close', () => {
      if (!counted) return;
      counted = false;
      const left = this.open.get(ip) - 1;
      if (left > 0) this.open.set(ip, left);
      else this.open.delete(ip);
    });
    this.connect(req, socket, head, wanted, [], refuse, version);
  }

  connect(req, socket, head, wanted, failed, refuse, version) {
    const seat = this.pick(wanted, failed, version);
    if (!seat) return refuse('503 Service Unavailable', 'no server has room');
    const [host, port] = this.target.replace('%d', seat).split(':');
    const back = net.connect({ host, port: Number(port), noDelay: true });
    let up = false;
    const timer = setTimeout(() => back.destroy(new Error('timeout')), 5000);
    back.on('connect', () => {
      up = true;
      clearTimeout(timer);
      this.sent.set(seat, (this.sent.get(seat) || 0) + 1);
      const lines = [`GET / HTTP/1.1`];
      for (let i = 0; i < req.rawHeaders.length; i += 2) lines.push(`${req.rawHeaders[i]}: ${req.rawHeaders[i + 1]}`);
      back.write(`${lines.join('\r\n')}\r\n\r\n`);
      if (head.length) back.write(head);
      socket.setNoDelay(true);
      socket.setTimeout(0);
      socket.pipe(back);
      back.pipe(socket);
    });
    back.on('error', () => {
      clearTimeout(timer);
      if (up) return socket.destroy();
      this.bad.set(seat, this.now() + 3000);
      if (!socket.destroyed) this.connect(req, socket, head, wanted, [...failed, seat], refuse, version);
    });
    back.on('close', () => { if (up) socket.destroy(); });
    socket.on('close', () => back.destroy());
  }

  server() {
    const server = http.createServer((req, res) => {
      if (req.url === '/health') {
        const body = this.health();
        res.writeHead(body.ok ? 200 : 503, { 'content-type': 'application/json', 'cache-control': 'no-store' });
        return res.end(JSON.stringify(body));
      }
      res.writeHead(404, { 'content-type': 'text/plain' });
      return res.end('This is the Bloxov game server. Play at https://bloxov.com\n');
    });
    server.on('upgrade', (req, socket, head) => this.upgrade(req, socket, head));
    server.headersTimeout = 10000;
    return server;
  }
}

function pickCounts(status) {
  const out = {};
  for (const key of ['online', 'max_online', 'raids', 'max_raids', 'net_version']) out[key] = Number(status[key]) || 0;
  return out;
}

// Only Caddy reaches the door, and it writes this header itself (it drops one a player sends).
function clientIp(req) {
  return String(req.headers['x-forwarded-for'] || req.socket.remoteAddress || '').split(',').pop().trim();
}

async function main() {
  const { STASH_API_URL, STASH_API_TOKEN } = process.env;
  if (!STASH_API_URL || !STASH_API_TOKEN) {
    console.error('door: STASH_API_URL and STASH_API_TOKEN are needed');
    process.exit(1);
  }
  const door = new Door({
    target: process.env.DOOR_TARGET || 'game%d:9080',
    perIp: Number(process.env.DOOR_PER_IP || 24),
    newPerMinute: Number(process.env.DOOR_NEW_PER_MINUTE || 60),
    list: async () => (await fetch(`${STASH_API_URL}/v1/servers`, { method: 'POST', body: '{}',
      headers: { 'content-type': 'application/json', 'x-service-token': STASH_API_TOKEN }, signal: AbortSignal.timeout(3000) })).json(),
  });
  const again = async () => {
    await door.refresh();
    setTimeout(again, 1000);
  };
  await again();
  const port = Number(process.env.DOOR_PORT || 9000);
  door.server().listen(port, process.env.DOOR_HOST || '0.0.0.0', () => console.log(`door: open on ${port}`));
  process.on('SIGTERM', () => process.exit(0));
}

if (require.main === module) main();

module.exports = { Door };
