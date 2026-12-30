create table public.novelica_trial (
  owner_id uuid not null default auth.uid(),
  run_id text not null,
  event text not null check (event = 'block_started'),
  segment_id text not null,
  block_id text not null,
  created_at timestamptz not null default now(),
  primary key (owner_id, run_id)
);
alter table public.novelica_trial enable row level security;
revoke all on public.novelica_trial from public, anon, authenticated;
grant insert (run_id, event, segment_id, block_id)
  on public.novelica_trial to authenticated;
create policy trial_insert on public.novelica_trial
  for insert to authenticated with check (owner_id = auth.uid());
