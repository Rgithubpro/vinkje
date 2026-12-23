# Vinkje

A free, open source list app (PWA) built with Svelte and Supabase. Early development.

## Run it locally

You need Node.js, Git and Docker Desktop (running).

1. `npm install`
2. `npm run db:start` (the first time takes a while)
3. Copy `.env.example` to `.env.local` and paste the publishable key shown in step 2
4. `npm run dev` and open http://localhost:5173

## Make it your own

- `config/app.config.ts`: name, colours, default language, features
- `locales/`: one file per language; add or delete files as you like
- `branding/logo.svg`: the logo

## Licence

Apache 2.0, see `LICENSE` and `NOTICE`.
