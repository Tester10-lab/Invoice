-- ============================================================
-- Lalitpur Holidays — invoicing schema (Supabase SQL Editor).
-- Safe to run top to bottom as often as needed: every step is
-- "if not exists", "or replace", or dropped first.
-- ============================================================
-- Tables:
--   invoices          one row per invoice; key fields as real columns for
--                     reporting/search, full document in `data` (jsonb)
--   company_settings  single row (id = 1) with the shared company profile
--   tour_packages     the package catalog shown on the Packages page
--   invoice_deletions tombstones so deletes propagate to every device

-- ------------------------------------------------------------
-- Guard: refuse to run against the v1 tables (different app, uuid ids).
-- Move them aside first — nothing is deleted:
--   alter table public.invoices          rename to invoices_legacy_v1;
--   alter table public.invoice_deletions rename to invoice_deletions_legacy_v1;
-- ------------------------------------------------------------
do $$
begin
  if exists (
    select 1 from information_schema.columns
    where table_schema = 'public' and table_name = 'invoices'
      and column_name = 'id' and data_type = 'uuid'
  ) then
    raise exception
      'Legacy invoices table found (id is uuid, this app uses text). Rename public.invoices and public.invoice_deletions to *_legacy_v1 first, then re-run this file.';
  end if;
end $$;

create table if not exists public.company_settings (
  id         int primary key,
  data       jsonb not null,
  updated_at timestamptz not null default now()
);

create table if not exists public.invoices (
  id            text primary key,
  number        text,
  customer_name text,
  invoice_date  date,
  total         numeric,
  status        text,
  currency      text,
  saved_at      timestamptz,
  data          jsonb not null,
  updated_at    timestamptz not null default now()
);

create table if not exists public.tour_packages (
  id           text primary key,
  name         text not null,
  duration     text,
  price        numeric not null default 0,
  couple_extra numeric not null default 0,
  dates        text,
  sort_order   int not null default 0,
  updated_at   timestamptz not null default now()
);

create table if not exists public.invoice_deletions (
  id         text primary key,
  deleted_at timestamptz not null default now()
);

-- ------------------------------------------------------------
-- Reconcile older installs. If these tables were created by an earlier
-- version, `create table if not exists` above left them untouched, so a
-- column the app writes may be missing. Added nullable (or with a default),
-- so existing rows survive untouched.
-- ------------------------------------------------------------
alter table public.invoices add column if not exists number        text;
alter table public.invoices add column if not exists customer_name text;
alter table public.invoices add column if not exists invoice_date  date;
alter table public.invoices add column if not exists total         numeric;
alter table public.invoices add column if not exists status        text;
alter table public.invoices add column if not exists currency      text;
alter table public.invoices add column if not exists saved_at      timestamptz;
alter table public.invoices add column if not exists data          jsonb;
alter table public.invoices add column if not exists updated_at    timestamptz not null default now();

alter table public.tour_packages add column if not exists name         text;
alter table public.tour_packages add column if not exists duration     text;
alter table public.tour_packages add column if not exists price        numeric not null default 0;
alter table public.tour_packages add column if not exists couple_extra numeric not null default 0;
alter table public.tour_packages add column if not exists dates        text;
alter table public.tour_packages add column if not exists sort_order   int not null default 0;
alter table public.tour_packages add column if not exists updated_at   timestamptz not null default now();

alter table public.company_settings  add column if not exists data       jsonb;
alter table public.company_settings  add column if not exists updated_at timestamptz not null default now();
alter table public.invoice_deletions add column if not exists deleted_at timestamptz not null default now();

-- keep updated_at accurate on every update
create or replace function public.touch_updated_at() returns trigger as $$
begin
  new.updated_at = now();
  return new;
end $$ language plpgsql;

drop trigger if exists company_settings_touch on public.company_settings;
create trigger company_settings_touch before update on public.company_settings
  for each row execute function public.touch_updated_at();

drop trigger if exists invoices_touch on public.invoices;
create trigger invoices_touch before update on public.invoices
  for each row execute function public.touch_updated_at();

drop trigger if exists tour_packages_touch on public.tour_packages;
create trigger tour_packages_touch before update on public.tour_packages
  for each row execute function public.touch_updated_at();

-- ------------------------------------------------------------
-- Row Level Security: Admin (configured email) has full access.
-- Staff (all other authenticated users) can create/edit invoices and read
-- everything. Only admin can delete invoices or change packages/company.
-- ------------------------------------------------------------
alter table public.company_settings  enable row level security;
alter table public.invoices          enable row level security;
alter table public.tour_packages     enable row level security;
alter table public.invoice_deletions enable row level security;

drop policy if exists "staff_company"  on public.company_settings;
drop policy if exists "staff_invoices" on public.invoices;
drop policy if exists "staff_packages" on public.tour_packages;
drop policy if exists "staff_deletions" on public.invoice_deletions;
drop policy if exists "admin_all"      on public.company_settings;
drop policy if exists "admin_all"      on public.invoices;
drop policy if exists "admin_all"      on public.tour_packages;
drop policy if exists "admin_all"      on public.invoice_deletions;
-- the current names too, so this file can be run again on top of itself
drop policy if exists "staff_company_read"   on public.company_settings;
drop policy if exists "staff_invoices_read"  on public.invoices;
drop policy if exists "staff_packages_read"  on public.tour_packages;
drop policy if exists "staff_deletions_read" on public.invoice_deletions;
drop policy if exists "admin_company_all"    on public.company_settings;
drop policy if exists "admin_invoices_all"   on public.invoices;
drop policy if exists "admin_packages_all"   on public.tour_packages;
drop policy if exists "admin_deletions_all"  on public.invoice_deletions;

-- STAFF: Read-only access to everything
create policy "staff_company_read"  on public.company_settings
  for select to authenticated using (true);
create policy "staff_invoices_read" on public.invoices
  for select to authenticated using (true);
drop policy if exists "staff_invoices_insert" on public.invoices;
drop policy if exists "staff_invoices_update" on public.invoices;
create policy "staff_invoices_insert" on public.invoices
  for insert to authenticated with check (true);
create policy "staff_invoices_update" on public.invoices
  for update to authenticated using (true) with check (true);
create policy "staff_packages_read" on public.tour_packages
  for select to authenticated using (true);
create policy "staff_deletions_read" on public.invoice_deletions
  for select to authenticated using (true);

-- ------------------------------------------------------------
-- WHO IS ADMIN  — edit this ONE place (and window.ADMIN_EMAILS in config.js)
-- ------------------------------------------------------------
create table if not exists public.admin_emails (
  email text primary key
);
alter table public.admin_emails enable row level security;
-- no policies: nobody can read or change this list from the browser.
-- is_admin() is security definer, so it can still check it.

create or replace function public.is_admin() returns boolean
language sql stable security definer set search_path = public as $$
  select exists (
    select 1 from public.admin_emails
    where lower(email) = lower(coalesce(auth.jwt() ->> 'email', ''))
  )
$$;
grant execute on function public.is_admin() to authenticated;

-- >>> PUT YOUR REAL ADMIN LOGIN HERE (the Supabase user you sign in as) <<<
insert into public.admin_emails (email) values
  ('maharjandiplon@gmail.com'),
  ('admin@lalitpurholidays.com')
on conflict (email) do nothing;
-- to retire an admin later:  delete from public.admin_emails where email = '...';
--                            and remove it from window.ADMIN_EMAILS in config.js

-- ADMIN: Full access (INSERT, UPDATE, DELETE) on everything
create policy "admin_company_all" on public.company_settings
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy "admin_invoices_all" on public.invoices
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy "admin_packages_all" on public.tour_packages
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

create policy "admin_deletions_all" on public.invoice_deletions
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- optional helper: invoices by year (for future reporting)
create index if not exists invoices_number_idx on public.invoices (number);
create index if not exists invoices_date_idx   on public.invoices (invoice_date);

-- ============================================================
-- Guest booking form (book.html) — run this block too.
-- Guests (no login) can submit an enquiry and read ONLY their own booking
-- via its secret link (book.html?id=<uuid>). Staff see all bookings;
-- admin marks a booking as a fixed departure after payment.
-- ============================================================
create table if not exists public.bookings (
  id          uuid primary key default gen_random_uuid(),
  name        text not null check (length(name) between 1 and 120),
  contact     text not null check (length(contact) between 3 and 120),
  package     text not null check (length(package) between 1 and 200),
  travel_date date not null,
  pickup      text not null check (length(pickup) between 1 and 200),
  status      text not null default 'enquiry' check (status in ('enquiry', 'fixed')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

drop trigger if exists bookings_touch on public.bookings;
create trigger bookings_touch before update on public.bookings
  for each row execute function public.touch_updated_at();

alter table public.bookings enable row level security;
drop policy if exists "guest_insert_booking" on public.bookings;
drop policy if exists "staff_read_bookings"  on public.bookings;
drop policy if exists "admin_all_bookings"   on public.bookings;

-- anyone can submit: policy "guest_insert_booking" is created below, once
-- the amount/paid columns exist (a new booking must start unpaid).
create policy "staff_read_bookings" on public.bookings
  for select to authenticated using (true);
create policy "admin_all_bookings" on public.bookings
  for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- guests look up ONE booking by its unguessable id: booking_status(),
-- defined once at the end of this file (after the pax column exists).

-- the guest form lists packages (and their room supplements), so the
-- public may read the catalog; only admin can change it (admin_packages_all)
drop policy if exists "public_packages_read" on public.tour_packages;
create policy "public_packages_read" on public.tour_packages
  for select to anon using (true);

-- ============================================================
-- Booking payments + date grouping (re-runnable)
-- amount = agreed trip total, paid = received so far.
-- Remaining is NOT stored: the app shows amount - paid, so the two
-- numbers can never disagree with each other.
-- ============================================================
alter table public.bookings add column if not exists amount numeric not null default 0;
alter table public.bookings add column if not exists paid   numeric not null default 0;
alter table public.bookings
  drop constraint if exists bookings_amounts_sane;
alter table public.bookings
  add constraint bookings_amounts_sane
  check (amount >= 0 and paid >= 0 and paid <= amount);

-- Anyone (guest form) can submit, but only as a new, unpaid enquiry:
-- they cannot self-confirm, and cannot arrive already marked as paid.
-- Money is recorded by staff through booking_set_payment() below.
drop policy if exists "guest_insert_booking" on public.bookings;
create policy "guest_insert_booking" on public.bookings
  for insert to anon, authenticated
  with check (status = 'enquiry' and amount = 0 and paid = 0);

create index if not exists bookings_travel_date_idx on public.bookings (travel_date);

-- Staff record payments; only admin confirms a fixed departure.
-- Both go through these functions, so the table itself stays admin-only
-- for writes and a guest can never touch either.
create or replace function public.booking_set_payment(p_id uuid, p_amount numeric, p_paid numeric)
returns void language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is null then raise exception 'Sign in first.'; end if;
  if p_amount is null or p_paid is null or p_amount < 0 or p_paid < 0 then
    raise exception 'Amounts cannot be negative.';
  end if;
  if p_paid > p_amount then raise exception 'Paid cannot be more than the total.'; end if;
  update public.bookings set amount = p_amount, paid = p_paid where id = p_id;
  if not found then raise exception 'Booking not found.'; end if;
end $$;

create or replace function public.booking_set_status(p_id uuid, p_status text)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not public.is_admin() then raise exception 'Admin only: confirm departures.'; end if;
  if p_status not in ('enquiry', 'fixed') then raise exception 'Unknown status.'; end if;
  update public.bookings set status = p_status where id = p_id;
  if not found then raise exception 'Booking not found.'; end if;
end $$;

-- Postgres grants EXECUTE to PUBLIC by default, which would hand these to
-- anonymous visitors. Take that back, then grant only to signed-in users.
revoke execute on function public.booking_set_payment(uuid, numeric, numeric) from public;
revoke execute on function public.booking_set_status(uuid, text)              from public;
grant  execute on function public.booking_set_payment(uuid, numeric, numeric) to authenticated;
grant  execute on function public.booking_set_status(uuid, text)              to authenticated;

-- ============================================================
-- Travellers per booking (PAX) — re-runnable.
-- Existing bookings get pax = 1.
-- ============================================================
alter table public.bookings add column if not exists pax int not null default 1;
alter table public.bookings
  drop constraint if exists bookings_pax_range;
alter table public.bookings
  add constraint bookings_pax_range check (pax between 1 and 50);

-- ============================================================
-- Room type, phone and email — re-runnable.
-- Packages get a single-room supplement beside the couple one. A booking
-- records the room the guest asked for, a phone number in international
-- form (+9779800000000) and an optional email. The old one-box `contact`
-- column is kept for old bookings; new bookings leave it empty.
-- ============================================================
alter table public.tour_packages add column if not exists single_extra numeric not null default 0;

alter table public.bookings add column if not exists room_type text not null default 'sharing';
alter table public.bookings drop constraint if exists bookings_room_type_check;
alter table public.bookings add constraint bookings_room_type_check
  check (room_type in ('sharing', 'couple', 'single'));
alter table public.bookings add column if not exists phone text;
alter table public.bookings add column if not exists email text;
alter table public.bookings alter column contact drop not null;

-- one-time backfill of old rows (matches nothing on later runs)
update public.bookings set phone = contact
  where phone is null and contact is not null and contact not like '%@%';
update public.bookings set email = contact
  where email is null and contact is not null and contact like '%@%';

-- Like the other guest fields: a length limit. And now that contact may be
-- empty, every booking must still have some way to reach the guest.
alter table public.bookings drop constraint if exists bookings_phone_len;
alter table public.bookings add constraint bookings_phone_len check (length(phone) between 3 and 120);
alter table public.bookings drop constraint if exists bookings_email_len;
alter table public.bookings add constraint bookings_email_len check (length(email) between 3 and 254);
alter table public.bookings drop constraint if exists bookings_reachable;
alter table public.bookings add constraint bookings_reachable check (phone is not null or contact is not null);

-- "guest_insert_booking" (above) pins only status, amount and paid, so the
-- guest form may send room_type, phone and email: none is money or status.

-- The guest's own status link (book.html?id=<uuid>): one booking by its
-- unguessable id, read-only, no contact and no money.
-- It returns a table, and `create or replace` cannot change the columns of
-- an existing table-returning function, so drop it and create it again.
drop function if exists public.booking_status(uuid);
create function public.booking_status(p_id uuid)
returns table (name text, package text, travel_date date, pickup text, status text, pax int, room_type text)
language sql stable security definer set search_path = public as $$
  select b.name, b.package, b.travel_date, b.pickup, b.status, b.pax, b.room_type
  from public.bookings b where b.id = p_id
$$;
grant execute on function public.booking_status(uuid) to anon, authenticated;
