-- 0.41.83: several game servers share one database (docs/context/ONLINE.md, "Several game servers"). Each one checks in
-- every second; an account belongs to the server its player is on, so nobody plays the same account on two at once.
-- Unused while there is one game server without a seat (Heroku): live_on stays null there.

create table servers (
  boot     text primary key,            -- one run of one game server (NetAccounts.boot)
  seat     int not null,                -- 1, 2, 3...: which of the servers on the host it is (/s/<seat> at the front door)
  seen_at  timestamptz not null default now(),
  drain    boolean not null default false,  -- asked to empty itself, before an update
  status   jsonb not null default '{}'
);
alter table accounts add column live_on text;
