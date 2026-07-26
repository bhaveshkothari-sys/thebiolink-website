# TheBioLink Marketplace — Setup Guide

Your marketplace (`marketplace.html`) is now wired into the rest of the site — nav links, "Join the Platform," "Sell Biomass," and "Source Verified Supply" all point to it. It runs real signup/login, RFQs, quotes, awards and orders, backed by a free Supabase project (Postgres database + authentication). Nothing works yet until you connect it — that takes about 5 minutes.

## 1. Create a Supabase project

1. Go to [supabase.com](https://supabase.com) and sign up (free tier is enough to launch).
2. Click **New Project**. Pick any name/region, set a database password (save it somewhere), and wait ~2 minutes for it to spin up.

## 2. Run the database schema

1. In your new project, open **SQL Editor** (left sidebar) → **New query**.
2. Open `supabase-schema.sql` (included in this folder), copy its entire contents, paste into the SQL editor, and click **Run**.
3. This creates four tables (`profiles`, `rfqs`, `quotes`, `orders`), the security rules that keep users' data private from each other, and a trigger that automatically creates a profile whenever someone signs up.

## 3. Connect config.js

1. In Supabase, go to **Settings → API**.
2. Copy the **Project URL** and the **anon public** key.
3. Open `config.js` in this folder and paste them in:
   ```js
   window.THEBIOLINK_CONFIG = {
     SUPABASE_URL: "https://xxxxxxxx.supabase.co",
     SUPABASE_ANON_KEY: "eyJhbGciOi...",
   };
   ```
4. Save. `marketplace.html` loads this file automatically — until it's filled in, the page shows a "Marketplace isn't connected yet" message instead of the app.

## 4. (Recommended for testing) Turn off email confirmation

By default Supabase makes new users click a confirmation link before they can log in. While you're testing:

1. Go to **Authentication → Providers → Email**.
2. Turn **Confirm email** off.
3. Save.

You can turn this back on later once you're ready for real public signups (recommended for production, so people can't sign up with someone else's email).

## 5. Make yourself an Admin

Nobody can pick "Admin" on the public signup form — that's on purpose. To create your own admin account:

1. Go to `marketplace.html` on your site and sign up normally as a Buyer or Supplier with your own email.
2. Back in Supabase, open **SQL Editor** and run:
   ```sql
   update public.profiles set role = 'admin' where email = 'you@example.com';
   ```
3. Log out and back in on the marketplace — you'll now land in the Admin Verification Queue.

## 6. Approve test accounts

New Buyer/Supplier accounts start **Pending Verification** — this is intentional, it's the platform's core trust promise. They can browse, but can't publish RFQs or submit quotes until an Admin approves them. As Admin, go to **Verification Queue** and click **Approve Company** on any accounts you want to test with.

## 7. Upload to GoDaddy

Once `config.js` is filled in and the schema is run, upload every file in this folder to your GoDaddy hosting (same folder as your existing `index.html`, `styles.css`, etc.) via GoDaddy's File Manager or FTP. `marketplace.html` and `config.js` just need to sit next to the rest of your site's files — no server-side setup required on GoDaddy's end, since Supabase handles the backend.

If you'd rather push this to GitHub first and deploy from there, this folder is a normal static site — `git init`, commit these files, push to a new repo, and either deploy from GitHub Pages or pull the repo down and upload it to GoDaddy the same way.

## What's real vs. what's next

**Working now:** signup/login (buyer, supplier; admin via SQL), company verification workflow, posting RFQs, browsing verified suppliers, submitting quotes, awarding a quote (creates an order), and manually advancing an order's logistics stage. All of it is stored in your Supabase database — it survives refreshes and works across different browsers/devices/users.

**Not built yet (flagged honestly in the app as "Coming in a later phase"):** document upload for verification (currently just admin notes), email notifications, payments, GPS tracking, lab certificates, and the Companies/Reports admin screens. Happy to build any of these next — just say which one matters most.
