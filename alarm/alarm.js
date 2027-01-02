'use strict';
// The server alarm (alarm/README.md): asks the game server's /health every minute and sends a message when it stops
// answering and when it's back. It runs on a different host from the game server (Heroku), on purpose. Nothing in the
// game uses it: turn it off or delete it and the game is the same. Plain Node, no packages, so it runs anywhere.
//
// Settings (environment):
//   ALERT_URL      where messages go: a Discord webhook, or an ntfy topic (https://ntfy.sh/<long secret name>). Secret.
//   CHECK_URL      what to ask (https://play.bloxov.com/health)
//   CHECK_SECONDS  how often (60)
//   FAILS          how many checks in a row must fail before it says the server is down (3, so a blip says nothing)
//
//   node alarm.js          run forever
//   node alarm.js --test   send one test message and stop

const DEFAULT_CHECK_URL = 'https://play.bloxov.com/health';

// '' = the server is fine, otherwise what's wrong in plain words.
async function check(url, fetchFn = fetch) {
  try {
    const res = await fetchFn(url, { signal: AbortSignal.timeout(10000), cache: 'no-store' });
    if (res.status !== 200) return `it answered with error ${res.status}`;
    const body = await res.json();
    return body.ok === true ? '' : 'it says no game server is up';
  } catch (e) {
    return e && e.name === 'TimeoutError' ? 'no answer within 10 seconds' : "it can't be reached";
  }
}

async function send(alertUrl, text, fetchFn = fetch) {
  const discord = /^https:\/\/((ptb|canary)\.)?discord(app)?\.com\/api\/webhooks\//.test(alertUrl);
  const res = await fetchFn(alertUrl, {
    method: 'POST',
    signal: AbortSignal.timeout(10000),
    headers: { 'content-type': discord ? 'application/json' : 'text/plain; charset=utf-8' },
    // (@everyone so a phone rings; allowed_mentions lets a webhook do it)
    body: discord ? JSON.stringify({ content: `@everyone ${text}`, allowed_mentions: { parse: ['everyone'] } }) : text,
  });
  if (!res.ok) throw new Error(`the message was refused (${res.status})`);
}

function howLong(ms) {
  const minutes = Math.max(1, Math.round(ms / 60000));
  if (minutes < 60) return `${minutes} min`;
  return `${Math.floor(minutes / 60)} h ${minutes % 60} min`;
}

class Alarm {
  constructor({ checkNow, tell, fails = 3, now = Date.now, log = console.log }) {
    Object.assign(this, { checkNow, tell, fails, now, log });
    this.bad = 0; // failed checks in a row
    this.since = 0; // when the first of them was
    this.told = false; // a "down" message got through and no "back" one yet
  }

  // One check. A message that doesn't get through is tried again at the next one.
  async tick() {
    const why = await this.checkNow();
    if (why) {
      if (this.bad === 0) this.since = this.now();
      this.bad += 1;
      this.log(`alarm: check failed (${why}), ${this.bad} in a row`);
      if (!this.told && this.bad >= this.fails) {
        this.told = await this.say(`🔴 The Bloxov server is DOWN: ${why} (for ${howLong(this.now() - this.since)} now).`);
      }
      return;
    }
    if (this.told) {
      if (!await this.say(`🟢 The Bloxov server is back up (it was down about ${howLong(this.now() - this.since)}).`)) return;
      this.told = false;
    }
    this.bad = 0;
  }

  async say(text) {
    try {
      await this.tell(text);
      return true;
    } catch (e) {
      // (never the address: it's a secret and this goes in the host's log)
      this.log(`alarm: couldn't send a message (${e && e.message && e.message.startsWith('the message') ? e.message : 'no connection'})`);
      return false;
    }
  }
}

async function main() {
  const alertUrl = (process.env.ALERT_URL || '').trim();
  if (!alertUrl.startsWith('https://')) {
    console.error('alarm: ALERT_URL is needed (a Discord webhook or an ntfy topic address)');
    process.exit(1);
  }
  if (process.argv.includes('--test')) {
    await send(alertUrl, '🔔 Test from the Bloxov server alarm. Messages arrive here.');
    return;
  }
  const url = process.env.CHECK_URL || DEFAULT_CHECK_URL;
  const seconds = Number(process.env.CHECK_SECONDS) || 60;
  const alarm = new Alarm({ checkNow: () => check(url), tell: (text) => send(alertUrl, text), fails: Number(process.env.FAILS) || 3 });
  console.log(`alarm: checking every ${seconds} s`);
  process.on('SIGTERM', () => process.exit(0));
  const again = async () => {
    await alarm.tick();
    setTimeout(again, seconds * 1000);
  };
  await again();
}

if (require.main === module) main().catch((e) => { console.error(`alarm: ${e.message}`); process.exit(1); });

module.exports = { Alarm, check, send, howLong };
