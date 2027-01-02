-- The dev spectator (scripts/net_watch.gd): this account may watch raids with a free camera. Off for everyone; set by hand
-- on the server with admin.js spectator <username> (on the account, not its name: names can change hands).
alter table accounts add column spectator boolean not null default false;
