-- ============================================================
-- TheBioLink Marketplace — Supabase schema
-- Run this whole file once in: Supabase Dashboard → SQL Editor → New query → Run
-- Safe to re-run (uses IF NOT EXISTS / OR REPLACE where possible).
-- ============================================================

create extension if not exists "pgcrypto";

-- ----------------------------------------------------------------
-- 1. PROFILES  (one row per user, created automatically on signup)
-- ----------------------------------------------------------------
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  email text,
  role text not null default 'buyer' check (role in ('buyer','supplier','admin')),
  company_name text not null default '',
  phone text default '',
  location text default '',
  verification_status text not null default 'pending'
    check (verification_status in ('pending','approved','needs_clarification','rejected')),
  verification_notes text default '',
  -- supplier marketplace-listing fields (ignored for buyers)
  product text default '',
  gcv numeric,
  moisture numeric,
  capacity text default '',
  price_per_mt numeric,
  created_at timestamptz not null default now()
);

alter table public.profiles enable row level security;

-- Helper: is the current user an admin? SECURITY DEFINER avoids RLS recursion.
create or replace function public.is_admin()
returns boolean
language sql
security definer
set search_path = public
as $$
  select exists (
    select 1 from public.profiles where id = auth.uid() and role = 'admin'
  );
$$;

drop policy if exists "profiles_select_all_authenticated" on public.profiles;
create policy "profiles_select_all_authenticated"
  on public.profiles for select
  to authenticated
  using (true);

drop policy if exists "profiles_insert_own" on public.profiles;
create policy "profiles_insert_own"
  on public.profiles for insert
  to authenticated
  with check (auth.uid() = id);

drop policy if exists "profiles_update_own_or_admin" on public.profiles;
create policy "profiles_update_own_or_admin"
  on public.profiles for update
  to authenticated
  using (auth.uid() = id or public.is_admin())
  with check (auth.uid() = id or public.is_admin());

-- Auto-create a profile row whenever someone signs up.
-- Reads role / company_name / product etc. from the signUp() "options.data" metadata.
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  insert into public.profiles (id, email, role, company_name, phone, location, product, gcv, moisture, capacity, price_per_mt)
  values (
    new.id,
    new.email,
    coalesce(new.raw_user_meta_data->>'role', 'buyer'),
    coalesce(new.raw_user_meta_data->>'company_name', ''),
    coalesce(new.raw_user_meta_data->>'phone', ''),
    coalesce(new.raw_user_meta_data->>'location', ''),
    coalesce(new.raw_user_meta_data->>'product', ''),
    nullif(new.raw_user_meta_data->>'gcv','')::numeric,
    nullif(new.raw_user_meta_data->>'moisture','')::numeric,
    coalesce(new.raw_user_meta_data->>'capacity', ''),
    nullif(new.raw_user_meta_data->>'price_per_mt','')::numeric
  )
  on conflict (id) do nothing;
  return new;
end;
$$;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ----------------------------------------------------------------
-- 2. RFQs  (buyers post these)
-- ----------------------------------------------------------------
create table if not exists public.rfqs (
  id uuid primary key default gen_random_uuid(),
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  product text not null,
  qty text not null,
  min_gcv numeric,
  max_moisture numeric,
  destination text not null,
  delivery_by text not null,
  notes text default '',
  status text not null default 'open' check (status in ('open','awarded','closed')),
  created_at timestamptz not null default now()
);

alter table public.rfqs enable row level security;

drop policy if exists "rfqs_select_all_authenticated" on public.rfqs;
create policy "rfqs_select_all_authenticated"
  on public.rfqs for select
  to authenticated
  using (true);

drop policy if exists "rfqs_insert_own" on public.rfqs;
create policy "rfqs_insert_own"
  on public.rfqs for insert
  to authenticated
  with check (auth.uid() = buyer_id);

drop policy if exists "rfqs_update_own_or_admin" on public.rfqs;
create policy "rfqs_update_own_or_admin"
  on public.rfqs for update
  to authenticated
  using (auth.uid() = buyer_id or public.is_admin())
  with check (auth.uid() = buyer_id or public.is_admin());

-- ----------------------------------------------------------------
-- 3. QUOTES  (suppliers bid on an RFQ)
-- ----------------------------------------------------------------
create table if not exists public.quotes (
  id uuid primary key default gen_random_uuid(),
  rfq_id uuid not null references public.rfqs(id) on delete cascade,
  supplier_id uuid not null references public.profiles(id) on delete cascade,
  price_per_mt numeric not null,
  lead_time text default '',
  validity text default '',
  remarks text default '',
  status text not null default 'submitted' check (status in ('submitted','awarded','rejected')),
  created_at timestamptz not null default now(),
  unique (rfq_id, supplier_id)
);

alter table public.quotes enable row level security;

drop policy if exists "quotes_select_visible" on public.quotes;
create policy "quotes_select_visible"
  on public.quotes for select
  to authenticated
  using (
    auth.uid() = supplier_id
    or auth.uid() = (select buyer_id from public.rfqs where rfqs.id = quotes.rfq_id)
    or public.is_admin()
  );

drop policy if exists "quotes_insert_own" on public.quotes;
create policy "quotes_insert_own"
  on public.quotes for insert
  to authenticated
  with check (auth.uid() = supplier_id);

drop policy if exists "quotes_update_buyer_or_admin" on public.quotes;
create policy "quotes_update_buyer_or_admin"
  on public.quotes for update
  to authenticated
  using (
    auth.uid() = (select buyer_id from public.rfqs where rfqs.id = quotes.rfq_id)
    or public.is_admin()
  )
  with check (
    auth.uid() = (select buyer_id from public.rfqs where rfqs.id = quotes.rfq_id)
    or public.is_admin()
  );

-- ----------------------------------------------------------------
-- 4. ORDERS  (created automatically when a buyer awards a quote)
-- ----------------------------------------------------------------
create table if not exists public.orders (
  id uuid primary key default gen_random_uuid(),
  rfq_id uuid not null references public.rfqs(id) on delete cascade,
  quote_id uuid not null references public.quotes(id) on delete cascade,
  buyer_id uuid not null references public.profiles(id) on delete cascade,
  supplier_id uuid not null references public.profiles(id) on delete cascade,
  stage int not null default 0,
  vehicle text default '',
  created_at timestamptz not null default now()
);

alter table public.orders enable row level security;

drop policy if exists "orders_select_participants" on public.orders;
create policy "orders_select_participants"
  on public.orders for select
  to authenticated
  using (auth.uid() = buyer_id or auth.uid() = supplier_id or public.is_admin());

drop policy if exists "orders_insert_buyer" on public.orders;
create policy "orders_insert_buyer"
  on public.orders for insert
  to authenticated
  with check (auth.uid() = buyer_id);

drop policy if exists "orders_update_participants" on public.orders;
create policy "orders_update_participants"
  on public.orders for update
  to authenticated
  using (auth.uid() = buyer_id or auth.uid() = supplier_id or public.is_admin())
  with check (auth.uid() = buyer_id or auth.uid() = supplier_id or public.is_admin());

-- ============================================================
-- Done. Next steps (see SETUP.md):
--   1. Settings → API → copy the Project URL and anon public key into config.js
--   2. Settings → Auth → (optional) turn OFF "Confirm email" while you're testing,
--      so new signups can log in immediately without clicking an email link.
--   3. After you sign up your own account once, run:
--        update public.profiles set role = 'admin' where email = 'you@example.com';
--      to make yourself an Admin (admin is never selectable from the public signup form).
-- ============================================================
