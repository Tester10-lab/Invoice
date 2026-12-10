The rules for this project are in AGENTS.md. Read it in full before making any change.

Three that cause real damage if missed:

1. Deploy with `git push vercel main:main`. The `origin` remote is NOT what Vercel builds.
2. Never edit the Supabase keys or ADMIN_EMAILS in config.js — they are live production values.
3. supabase-setup.sql must stay re-runnable, and must be re-run in Supabase after any schema change.
