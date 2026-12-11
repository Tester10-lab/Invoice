# Project rules — Lalitpur Holidays invoicing & booking

Read this before changing anything. These rules come from problems that have
already bitten this project.

## What this is
A no-build web app, deployed on Vercel, backed by Supabase.

| File | Purpose |
|---|---|
| `index.html` | The whole app: Departures (home), Drivers (`#drivers`, the manifest per vehicle) and the invoice editor. One file, ~180 KB. |
| `book.html` | Public guest booking form. Reached at `/b`. No login. |
| `config.js` | Supabase URL, anon key, `window.ADMIN_EMAILS`. |
| `supabase-setup.sql` | The entire schema and all policies. |
| `vercel.json` | Rewrites `/b` to `book.html`. |

## Hard rules

1. **Deploy to the `vercel` remote, not `origin`.** `git push vercel main:main`.
   `origin` is `Tester10-lab/Invoice`, which Vercel does NOT build.
   Vercel builds `Tester10-lab/invoice2`, which is the `vercel` remote.
2. **Never edit `window.SUPABASE_URL`, `window.SUPABASE_ANON_KEY` or
   `window.ADMIN_EMAILS` in `config.js`.** They are live production values.
3. **`supabase-setup.sql` must stay safe to run top to bottom, repeatedly.**
   Use `create table if not exists`, `add column if not exists`,
   `drop policy if exists` before every `create policy`,
   `drop constraint if exists` before every `add constraint`.
   After any schema change, say clearly that it must be re-run in the Supabase
   SQL Editor before the feature works online.
4. **Permissions live in the database, not the UI.** Admin is
   `public.is_admin()`, which reads `public.admin_emails`. Hiding a button is
   not security. Staff write through `security definer` functions
   (`booking_set_payment`, `booking_set_note`, `booking_assign_seats`;
   `booking_set_status` is admin-only); the tables themselves stay admin-only
   for direct writes. `vehicles` is written directly, by admin only.
5. **Postgres grants `EXECUTE` to `PUBLIC` by default, and Supabase also
   grants it to `anon` directly.** Every new `security definer` function must
   `revoke execute ... from public, anon;` then
   `grant execute ... to authenticated;` — otherwise anonymous visitors on the
   guest form can call it. (`from public` alone was checked against the live
   project: the guest key could still run `booking_set_status`.) Keep the
   `auth.uid()` / `is_admin()` check inside the function as well.
6. **A guest can never set money, status or a staff note.** `book.html`
   submits an enquiry with amount 0, paid 0 and no note. The insert policy
   enforces it. Seats (`booking_seats`) have no write policy at all: they
   change only through `booking_assign_seats()`.

## Traps already hit here

- `booking_status(uuid)` **returns a table**, so its return type cannot be
  changed with `create or replace`. `drop function if exists` first, recreate,
  then re-run the `grant ... to anon, authenticated`.
- `vercel.json` must NOT set `cleanUrls` — it redirects `/book.html` to
  `/book`, which fights the `/b` rewrite and loops.
- `public.invoices_legacy_v1` and `invoice_deletions_legacy_v1` are an older
  app's tables, kept for data recovery. Do not read, write or drop them.
- Duplicate event handlers have shipped twice (New invoice; the Packages
  button, where a second admin-only handler told staff "Admin only" while
  the first still opened the catalog — removed). Grep for an existing
  `addEventListener` on an element before adding one.
- Invoice terms and the Booking/Cancellation policies both print. Keep payment
  and refund wording in the policies only, or invoices contradict themselves.
- The driver page offers the over-capacity override only when
  `booking_assign_seats()` refuses with a message ending in `over capacity.`
  Change that message and the page stops asking (it then just shows the
  refusal). Every other seat rule is the database's alone.
- An upsert checks NOT NULL before it finds the existing row, so a partial
  row (say `{ id, active }`) fails. Send the whole `vehicles` row.

## Conventions

- Plain HTML/CSS/JS in the existing files. No framework, no build step, no npm.
  Markup, styles and script stay in the one file they belong to.
- Reuse the existing CSS variables and visual style. Reuse helpers — `money()`
  in `book.html`, `formatMoney()` / `esc()` / `copyText()` / `toast()` in
  `index.html`. Do not add a second one of anything.
- Money is NPR with South Asian grouping: `Rs 1,25,000`, not `Rs 125,000`.
- Jeep capacity is 8. That is a soft limit, overridable with explicit
  confirmation. A booking's PAX is a hard limit and is never exceeded.
- Small, single-purpose commits with a message saying what broke and why.

## Before saying it works

- `node --check` the inline scripts after editing `index.html` or `book.html`.
- Local tests run against a stand-in, never the real Supabase. Say so. Never
  report a database change as verified when it has not run against the real
  project.
