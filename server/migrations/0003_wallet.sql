-- 0.40.0: the wallet (docs/context/WALLET.md). Tokens (the free cosmetic currency, earned by playing) and gems (the
-- bought one), the cosmetics an account owns and its battle pass. Account-wide: an expedition's wipe never touches it.
-- The game server works out every change (WalletRules in GDScript); this keeps the balances, refuses one that would go
-- below zero, and writes one ledger line per change. A change with a `ref` it has seen before is not applied twice.

create table wallets (
  account_id  uuid primary key references accounts(id) on delete cascade,
  tokens      bigint not null default 0 check (tokens >= 0),
  gems        bigint not null default 0 check (gems >= 0),
  owned       jsonb not null default '[]',
  pass        jsonb not null default '{}',
  updated_at  timestamptz not null default now()
);

-- Append-only. Kept when an account is deleted (account_id goes null): bought gems are money records.
create table wallet_ledger (
  id             bigserial primary key,
  account_id     uuid references accounts(id) on delete set null,
  ref            text not null,
  reason         text not null,
  tokens_delta   bigint not null default 0,
  gems_delta     bigint not null default 0,
  tokens_after   bigint not null,
  gems_after     bigint not null,
  detail         jsonb not null default '{}',
  created_at     timestamptz not null default now()
);
create unique index wallet_ledger_ref on wallet_ledger (ref);
create index wallet_ledger_account on wallet_ledger (account_id, created_at desc);
