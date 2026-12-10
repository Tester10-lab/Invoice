/* Lalitpur Holidays — online database connection (Supabase).
   See README.md for the full setup walkthrough.

   1. supabase.com  →  your project  →  Project Settings → API
   2. Copy "Project URL"       →  window.SUPABASE_URL
   3. Copy "anon public" key   →  window.SUPABASE_ANON_KEY
   4. Run supabase-setup.sql once in the Supabase SQL editor.

   Leave both empty ('') to use the app purely offline (localStorage). */
window.SUPABASE_URL = 'https://qwmeedfxvzwwklotghkk.supabase.co';
window.SUPABASE_ANON_KEY = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InF3bWVlZGZ4dnp3d2tsb3RnaGtrIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTE0MzgzNzgsImV4cCI6MjEwNzAxNDM3OH0.3swhyBUxMRgz6iIK2_69qxXllhPMsBEk--s87SHRlrg';

/* Admin email(s). Everyone else who signs in is staff.
   Admin can: mark fixed departures, delete invoices, manage packages & company settings.
   Use the SAME address(es) you insert into public.admin_emails in supabase-setup.sql. */
window.ADMIN_EMAILS = ['maharjandiplon@gmail.com', 'admin@lalitpurholidays.com'];
