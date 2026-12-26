-- Gem purchases in the phone stores (server/src/purchases.js, docs/context/WALLET.md): one row per purchase Apple or
-- Google confirmed. `store_ref` is Apple's transaction id or Google's purchase token, unique, so one purchase gives its
-- gems once whatever happens. Kept when an account is deleted (account_id goes null): money records.

create table purchases (
  id            bigserial primary key,
  account_id    uuid references accounts(id) on delete set null,
  store         text not null check (store in ('apple', 'google')),
  store_ref     text not null,
  order_id      text not null default '',
  product       text not null,
  gems          bigint not null check (gems > 0),
  test          boolean not null default false,
  state         text not null default 'paid' check (state in ('paid', 'refunded')),
  purchased_at  timestamptz,
  created_at    timestamptz not null default now(),
  checked_at    timestamptz not null default now(),
  refunded_at   timestamptz
);
create unique index purchases_ref on purchases (store, store_ref);
create index purchases_account on purchases (account_id, created_at desc);
create index purchases_checked on purchases (store, checked_at) where state = 'paid';

-- Gems from a refunded purchase that were already spent: taken off the next gems the account buys.
alter table wallets add column gems_owed bigint not null default 0 check (gems_owed >= 0);
