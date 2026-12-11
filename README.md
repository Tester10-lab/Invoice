# Lalitpur Holidays — Invoice Generator

A single-page invoice app for a travel company. It works in two modes:

- **Offline** — double-click `index.html`. Everything is stored in the browser (localStorage). No internet needed.
- **Online (shared database)** — the same page, deployed on Vercel, syncing invoices, the company profile and the package catalog to a Supabase Postgres database, with one login per staff member.

The app detects the mode automatically: if `config.js` has Supabase keys, a sync chip and a **Sign in** button appear in the toolbar; if the keys are empty it behaves exactly like the offline file.

---

## 1. Set up the database (Supabase) — ~5 minutes

1. Go to [supabase.com](https://supabase.com) and open your project (or create one — the free tier is enough).
2. In the left sidebar open **SQL Editor** → **New query**, paste the whole contents of [`supabase-setup.sql`](supabase-setup.sql) and click **Run**. This creates the tables and security rules. Run the whole file again after every app update that changes it — it is safe to run repeatedly.
3. Create staff accounts: **Authentication → Users → Add user → Create new user**. Enter each staff member's email and a password, and tick **Auto Confirm User**. Repeat for every staff member.
4. Stop public sign-ups: **Authentication → Sign In / Providers → Email** and turn **off** "Allow new users to sign up" (name may vary slightly in the dashboard). Now only the accounts you created can log in.
5. Copy the connection values: **Project Settings (⚙) → API**:
   - **Project URL**
   - **Project API keys → `anon` / `public`**

## 2. Connect the app — 1 minute

Open [`config.js`](config.js) in this folder and paste the two values:

```js
window.SUPABASE_URL = 'https://YOUR-PROJECT.supabase.co';
window.SUPABASE_ANON_KEY = 'eyJhbGciOi...';
```

(The `anon` key is safe to publish — the database rules allow access only to signed-in staff.)

## 3. Put it online (GitHub → Vercel) — ~5 minutes

1. Create a repository on [github.com](https://github.com) (e.g. `lalitpur-invoices`) and upload the files: `index.html`, `book.html`, `config.js`, `vercel.json`, `supabase-setup.sql`, `README.md`. (On github.com use **Add file → Upload files** and drag the folder contents in.)
2. Go to [vercel.com](https://vercel.com) → **Add New → Project** → **Import** your new repository.
3. Framework preset: **Other** (no build settings needed) → **Deploy**.
4. Open the URL Vercel gives you (e.g. `lalitpur-invoices.vercel.app`), click **Sign in**, and log in with one of the staff accounts. The toolbar chip should turn green — **Synced**.

## 4. Bring your existing invoices over (optional)

1. Open the old **offline** file (`index.html` by double-click) → **Export** — this downloads a JSON backup.
2. On the live site, click **Import** and choose that file. Because you're signed in, everything is pushed straight into the database and appears on every staff member's device.

---

## How syncing works (short version)

- **While signed in**: every Save / Delete / company-setting / package change is written to the database immediately (the chip flashes *Syncing…* then *Synced*).
- **On sign-in / page load**: the app merges data — per invoice, the most recently updated copy wins; deletions propagate through tombstone records so nothing resurrects.
- **Signed out / no internet**: the app keeps working on this device's local copy and syncs the next time you sign in.
- The company profile and package catalog follow the database (server wins) once they exist there.

## Notes

- Staff accounts are managed in Supabase only — there is deliberately no self-signup.
- Changing a staff password: Supabase → Authentication → Users → select user.
- The JSON **Export** button always works as a manual backup of what's on the device.
- Costs: Supabase free tier and Vercel free tier (Hobby) are sufficient for a small office.

## Guest bookings — the Departures page

The app opens on **Departures** (`#departures`); the driver manifests are the **Drivers** tab (`#drivers`, see below) and the invoice editor is the **Invoice** tab (`#invoice`). Switching tabs keeps the invoice you are working on; anything that would replace unsaved changes asks first.

1. Run the **whole** `supabase-setup.sql` in the Supabase SQL Editor (safe to re-run) after every update that changes it. The guest form's PAX, room type, trip type, phone and email fields, the packages' single-room extra and private tour price, booking notes, vehicles and seats all need it. Until it has run, guest enquiries, package saves and the Drivers page fail.
2. On **Departures**, click **Copy guest form link** and send it to the guest (WhatsApp, email…). For one trip, use a package's **Copy booking link** or **Send on WhatsApp** (Packages), or **Copy link for this date** on a Departures date.
3. The guest fills name, phone / WhatsApp (with country code), email (optional), package, trip type (join a group departure, or a private tour — the whole jeep for their group), room type, travel date, number of travellers (PAX) and pick-up location, and lands on their own status page — they should bookmark it.
4. Departures lists every booking by travel date (upcoming first, then past). Each date shows its bookings, fixed departures, total PAX, couple and single rooms, private tours, and Total / Paid / Remaining, plus a **Manifest** button that opens that date on the Drivers page. Each booking shows the guest's phone (click it to chat on WhatsApp), email, room type and a **Private** badge for private tours. Search (name, phone, email, package, pick-up, note) and the Status / Payment filters narrow the list; the date totals follow them.
5. Type a booking's **Total** and **Paid** (saved when you leave the box). After payment, an admin clicks **Mark fixed** — the guest's link then shows **Departure confirmed**. **Guest link** copies the guest's status link; **Invoice** starts an invoice with the guest's name, phone, email, package, date and PAX (adults and seats) filled in, and the package cards preselect the booked room so **+ Add to invoice** adds its supplement.

### Trip links

| Link | What the guest sees |
|---|---|
| `/b` | The full form. |
| `/b?p=<package id>` | That package fixed at the top (name, duration, price); they pick the date. |
| `/b?p=<package id>&d=YYYY-MM-DD` | Package and departure date both fixed. |

A link whose package or date is unknown, past or mistyped opens the full form with the note "That link is out of date — please pick your trip below", so the guest can still book. Date links are offered only for upcoming dates that the package lists.

### Room types

Each package has a price per person (sharing) plus an optional **couple / private-room extra** and **single room extra** per person (Packages → Edit). The guest form offers Couple or Single only when that extra is set. A single room is for one traveller: with 2 or more, the form asks for Couple or Sharing.

### Private tours

A package's **Private tour price (whole vehicle)** (Packages → Edit) is one price for the whole jeep, not per person. When a guest picks **Private tour**, the form shows that price (plus any room extras); when it is 0 it shows "Price on request — we will confirm" and no total. A private tour has a jeep to itself: the database refuses to seat anyone else with it.

## Drivers — one date's manifest per vehicle

**Drivers** (`#drivers`) replaces the old "TOUR BOOKINGS MASTER" sheet. It opens on the next date with bookings; the date box moves between dates, and **Manifest** on a Departures date jumps straight to it.

- The date header shows bookings, passengers, private tours, Received and Remaining.
- **Unassigned** comes first: everyone still without a seat. Then one block per vehicle with its driver, phone, plate, **Seats used of capacity** (red when over) and that vehicle's Received / Remaining / Total.
- Rows are sorted by pickup: Destination, Name, Phone (WhatsApp link), Pax, Pickup, Received, Remaining, Total, Note. Received and Total save when you leave the box (Remaining is always Total − Received); so does the Note.
- **Seats:** in Unassigned, choose how many seats and a vehicle, then **Assign**. A group can be split across vehicles in any numbers; its money is counted once, in the vehicle carrying most of it. In a vehicle, change the number to move seats back, or click **×** to take the booking out. A booking never gets more seats than its PAX. Over capacity asks first and is allowed up to capacity + 4.
- **Auto-fill** suggests a vehicle for each booking — whole groups only, private tours into an empty vehicle, never over capacity. Nothing is saved until you click **Assign** or **Assign all chosen**; change any suggestion first if you like.
- **Copy for WhatsApp** (per vehicle) and **Copy whole date for WhatsApp** give plain text for the drivers. Tick **Include balance to collect** to add each guest's balance and the total to collect. People still in Unassigned are not in the text.
- **Vehicles** (admin only) adds and edits vehicles (name, plate, driver, phone, seats). A vehicle is never deleted: **Take out of use** keeps it off new seats.

## Invoice extras

- **Payment information** (bank, wallets, QR) is kept in Company Settings but printed only on invoices where **Show payment information** is ticked (Discount, VAT & Advance).
- **Booking Policy** and **Cancellation Policy** print on every invoice. An admin edits their text in **Company Settings → Invoice Policies**.
