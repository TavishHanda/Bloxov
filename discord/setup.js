// Sets up the Bloxov Discord server once (discord/README.md). Plain Node, no packages. Safe to run again: it looks for
// each thing by name first, and it never deletes or renames anything. Logs are public, so it never lists channels.
//   DISCORD_BOT_TOKEN   the setup bot's token. Secret.
'use strict';

const GUILD = '1588740795047870556';
const INVITE = 'Fws9PYfqBT';
const API = 'https://discord.com/api/v10';

const bit = (...n) => n.reduce((sum, i) => sum | (1n << BigInt(i)), 0n);
const P = {
  KICK: bit(1), BAN: bit(2), MANAGE_CHANNELS: bit(4), MANAGE_GUILD: bit(5), VIEW: bit(10), SEND: bit(11),
  MANAGE_MESSAGES: bit(13), HISTORY: bit(16), MENTION_EVERYONE: bit(17), MANAGE_ROLES: bit(28), MANAGE_THREADS: bit(34),
  PUBLIC_THREADS: bit(35), PRIVATE_THREADS: bit(36), SEND_IN_THREADS: bit(38), TIMEOUT: bit(40),
};
const POSTING = P.SEND | P.SEND_IN_THREADS | P.PUBLIC_THREADS | P.PRIVATE_THREADS;
const MODERATOR = P.KICK | P.BAN | P.MANAGE_MESSAGES | P.MANAGE_THREADS | P.TIMEOUT;
// A bot can only hand out powers it has itself, so it needs the moderator ones too.
const BOT_NEEDS = Object.values(P).reduce((a, b) => a | b, 0n);
const TEXT = 0, VOICE = 2, CATEGORY = 4, NEWS = 5, FORUM = 15;

const tag = (name, moderated = false) => ({ name, moderated });
const LAYOUT = [
  { name: 'START HERE', channels: [
    { key: 'rules', name: 'rules', type: TEXT, readOnly: true, topic: 'Read this first.' },
    { key: 'news', name: 'news', type: NEWS, readOnly: true, topic: 'Updates and patch notes.' },
  ] },
  { name: 'HANG OUT', channels: [
    { key: 'general', name: 'general', type: TEXT, topic: 'Talk about Bloxov.' },
    { key: 'squad', name: 'find-a-squad', type: TEXT, topic: 'Say which map, PvE or PvP, and when. Ping @Squad pings.' },
    { key: 'clips', name: 'clips-and-screenshots', type: TEXT, topic: 'Your best raids and your worst deaths.' },
  ] },
  { name: 'HELP THE GAME', channels: [
    { key: 'bugs', name: 'bug-reports', type: FORUM,
      topic: 'One bug per post. Tell us: what happened, what you were doing, the map, web or Steam or phone, and the game version. A screenshot or clip helps a lot.',
      tags: [tag('Map'), tag('Guns'), tag('Enemies'), tag('Online'), tag('Other'), tag('Fixed', true)] },
    { key: 'ideas', name: 'ideas', type: FORUM, reaction: '👍',
      topic: 'One idea per post. Vote with 👍. Not every idea gets built.',
      tags: [tag('Gameplay'), tag('Maps'), tag('Looks'), tag('Planned', true), tag('Done', true)] },
  ] },
  { name: 'VOICE', channels: [
    { key: 'squad1', name: 'Squad 1', type: VOICE },
    { key: 'squad2', name: 'Squad 2', type: VOICE },
  ] },
  { name: 'TEAM', team: true, channels: [{ key: 'mod', name: 'mod-chat', type: TEXT, topic: "The team. Discord's own notices land here." }] },
];

const welcome = (c) => `**Welcome to Bloxov: No Man's Land.** A blocky extraction shooter. Drop in, grab what you can and make it out alive.
Play: https://bloxov.com
Found a bug? Post it in <#${c.bugs}>. Want a squad? Ask in <#${c.squad}>.
Contact: contact@bloxov.com`;

const RULES = `**Rules**
1. Be decent. No bullying, hate or slurs.
2. Keep it clean. No sexual or gory content. This is a game for teens and up.
3. No cheating talk. Don't share or sell cheats or exploits. Report them to the team privately.
4. No spam, scams or ads for other servers.
5. Keep private things private. Never post anyone's real name, address, photo or phone number, including your own.
6. Follow Discord's rules too. You must be 13 or older.

Breaking a rule can get your message removed, a time-out or a ban.`;

const BLOCK = [{ type: 1 }];
const AUTOMOD = [
  { name: 'Bad words', event_type: 1, trigger_type: 4, trigger_metadata: { presets: [1, 2, 3] }, actions: BLOCK },
  { name: 'Spam', event_type: 1, trigger_type: 3, actions: BLOCK },
  { name: 'Too many pings', event_type: 1, trigger_type: 5, trigger_metadata: { mention_total_limit: 5, mention_raid_protection_enabled: true }, actions: BLOCK },
  { name: 'Other servers', event_type: 1, trigger_type: 1, actions: BLOCK,
    trigger_metadata: { keyword_filter: ['*discord.gg/*', '*discord.com/invite/*', '*discordapp.com/invite/*'], allow_list: [`*${INVITE}*`] } },
];

function client(token, fetchImpl = fetch, sleep = (s) => new Promise((r) => setTimeout(r, s * 1000))) {
  return async function api(method, path, body) {
    for (let tries = 0; ; tries++) {
      const res = await fetchImpl(API + path, {
        method,
        headers: { authorization: `Bot ${token}`, 'content-type': 'application/json', 'user-agent': 'DiscordBot (https://bloxov.com, 1)' },
        body: body === undefined ? undefined : JSON.stringify(body),
      });
      const data = res.status === 204 ? null : await res.json().catch(() => null);
      if (res.status === 429 && tries < 5) { await sleep((data && data.retry_after) || 5); continue; }
      if (!res.ok) {
        const error = new Error(`${method} ${path}: ${res.status} ${JSON.stringify(data)}`);
        error.status = res.status;
        throw error;
      }
      return data;
    }
  };
}

const inviteLink = (appId) => `https://discord.com/oauth2/authorize?client_id=${appId}&scope=bot&permissions=${BOT_NEEDS}&guild_id=${GUILD}&disable_guild_select=true`;

async function setup(api, log = console.log) {
  const me = await api('GET', '/users/@me');
  let guild;
  try {
    guild = await api('GET', `/guilds/${GUILD}`);
  } catch (error) {
    if (error.status !== 403 && error.status !== 404) throw error;
    const app = await api('GET', '/oauth2/applications/@me');
    throw new Error(`The bot isn't in your server yet. Open this link, approve it, then run this again:\n${inviteLink(app.id)}`);
  }
  if (!guild.features.includes('COMMUNITY')) throw new Error('Turn on Community first: Server Settings > Enable Community. Then run this again.');

  // Roles.
  const roles = await api('GET', `/guilds/${GUILD}/roles`);
  const role = async (name, permissions, mentionable) =>
    roles.find((r) => r.name === name) ||
    api('POST', `/guilds/${GUILD}/roles`, { name, permissions: String(permissions), mentionable, hoist: name === 'Moderator' });
  const mod = await role('Moderator', MODERATOR, false);
  const squadPings = await role('Squad pings', 0n, true);
  const updatePings = await role('Update pings', 0n, false);
  const everyone = roles.find((r) => r.id === GUILD);
  await api('PATCH', `/guilds/${GUILD}/roles/${GUILD}`, { permissions: String(BigInt(everyone.permissions) & ~P.MENTION_EVERYONE) });
  log('Roles are ready.');

  // Channels. Existing ones are moved into place; their names and messages stay.
  const existing = await api('GET', `/guilds/${GUILD}/channels`);
  const overwrite = (id, type, allow, deny) => ({ id, type, allow: String(allow), deny: String(deny) });
  const teamOnly = [
    overwrite(GUILD, 0, 0n, P.VIEW),
    overwrite(mod.id, 0, P.VIEW, 0n),
    overwrite(me.id, 1, P.VIEW | P.SEND, 0n),
  ];
  const ids = {};
  for (const [position, group] of LAYOUT.entries()) {
    const category = existing.find((c) => c.type === CATEGORY && c.name === group.name) ||
      await api('POST', `/guilds/${GUILD}/channels`, { name: group.name, type: CATEGORY, position, permission_overwrites: group.team ? teamOnly : [] });
    for (const [i, want] of group.channels.entries()) {
      // The channel Community made for the rules counts, whatever it's called. A text channel stands in for #news.
      const found = (want.key === 'rules' && existing.find((c) => c.id === guild.rules_channel_id && c.name === 'rules')) ||
        existing.find((c) => c.name === want.name && (c.type === want.type || (want.type === NEWS && c.type === TEXT)));
      const fields = { name: want.name, type: want.type, parent_id: category.id, position: i };
      if (want.topic) fields.topic = want.topic;
      if (want.tags) fields.available_tags = want.tags;
      if (want.reaction) fields.default_reaction_emoji = { emoji_name: want.reaction };
      if (group.team) fields.permission_overwrites = teamOnly;
      const channel = found || await api('POST', `/guilds/${GUILD}/channels`, fields);
      if (found && found.parent_id !== category.id) await api('PATCH', `/channels/${found.id}`, { parent_id: category.id, position: i });
      ids[want.key] = channel.id;
    }
  }
  log('Channels are ready.');

  // The welcome and rules, once. The bot lets itself post first, because #rules is read-only.
  await api('PUT', `/channels/${ids.rules}/permissions/${me.id}`, { type: 1, allow: String(P.VIEW | P.SEND | P.HISTORY), deny: '0' });
  const posted = await api('GET', `/channels/${ids.rules}/messages?limit=20`);
  for (const content of [welcome(ids), RULES]) {
    const title = content.split('\n')[0];
    if (posted.some((m) => m.author.id === me.id && m.content.startsWith(title))) continue;
    await api('POST', `/channels/${ids.rules}/messages`, { content, flags: 4 }); // 4: no link preview
  }
  for (const key of ['rules', 'news']) {
    const current = (await api('GET', `/channels/${ids[key]}`)).permission_overwrites || [];
    const old = current.find((o) => o.id === GUILD) || { allow: '0', deny: '0' };
    await api('PUT', `/channels/${ids[key]}/permissions/${GUILD}`,
      { type: 0, allow: String(BigInt(old.allow) & ~POSTING), deny: String(BigInt(old.deny) | POSTING) });
    await api('PUT', `/channels/${ids[key]}/permissions/${mod.id}`, { type: 0, allow: String(P.SEND), deny: '0' });
  }
  log('Welcome and rules are posted.');

  // Server settings.
  await api('PATCH', `/guilds/${GUILD}`, {
    verification_level: 2, explicit_content_filter: 2, default_message_notifications: 1,
    rules_channel_id: ids.rules, public_updates_channel_id: ids.mod, safety_alerts_channel_id: ids.mod,
  });
  log('Safety settings are on.');

  // AutoMod. Discord allows one rule of most kinds, and may have made some itself: those get our settings.
  const rules = await api('GET', `/guilds/${GUILD}/auto-moderation/rules`);
  for (const want of AUTOMOD) {
    const found = rules.find((r) => (want.trigger_type === 1 ? r.name === want.name : r.trigger_type === want.trigger_type));
    const { trigger_type, ...changes } = want;
    if (found) await api('PATCH', `/guilds/${GUILD}/auto-moderation/rules/${found.id}`, { ...changes, enabled: true });
    else await api('POST', `/guilds/${GUILD}/auto-moderation/rules`, { ...want, enabled: true });
  }
  log('AutoMod is on.');

  // The "Want pings?" question for new members.
  const option = (id, title, roleId) => ({ id, title, role_ids: [roleId], channel_ids: [] });
  await api('PUT', `/guilds/${GUILD}/onboarding`, {
    enabled: true,
    mode: 0,
    default_channel_ids: ['rules', 'news', 'general', 'squad', 'clips', 'bugs', 'ideas'].map((k) => ids[k]),
    prompts: [{
      id: '1', type: 0, title: 'Want pings?', single_select: false, required: false, in_onboarding: true,
      options: [option('2', 'Squad pings', squadPings.id), option('3', 'Update pings', updatePings.id)],
    }],
  });
  log('The "Want pings?" question is on.');
  log('All done. Now remove the bot: discord/README.md.');
}

module.exports = { setup, client, inviteLink, LAYOUT, GUILD, P };

if (require.main === module) {
  const token = (process.env.DISCORD_BOT_TOKEN || '').trim();
  if (!token) {
    console.error('::error::Add the repository secret DISCORD_BOT_TOKEN first (discord/README.md).');
    process.exit(1);
  }
  setup(client(token)).catch((error) => {
    console.error(`::error::${error.message.replace(/\n/g, ' ')}`);
    process.exit(1);
  });
}
