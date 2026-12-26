-- Gems bought through Steam (server/src/purchases.js SteamStore, docs/context/WALLET.md "Steam purchases"). Unlike the
-- phone stores, we open the order: one row per order, until it's paid (then `purchases` has it) or came to nothing.

alter table purchases drop constraint purchases_store_check;
alter table purchases add constraint purchases_store_check check (store in ('apple', 'google', 'steam'));

create table steam_orders (
  id            text primary key,
  account_id    uuid not null references accounts(id) on delete cascade,
  product       text not null,
  test          boolean not null default false,
  state         text not null default 'open' check (state in ('open', 'paid', 'dropped')),
  created_at    timestamptz not null default now(),
  checked_at    timestamptz not null default now()
);
create index steam_orders_open on steam_orders (checked_at) where state = 'open';
