# Backend rules

TypeScript Cloudflare Worker, deployed with Wrangler. See `docs/day-notes-product-brief.md`.

- **At launch** this only serves the public pages in `public/` (home, support, privacy) through Workers Static Assets. No journal API, no D1, no R2, no accounts.
- Sync is **opt-in and not built**. When the user asks for it: versioned `/v1` API (`POST /v1/auth/apple`, `POST /v1/sync`, `PUT|GET /v1/photos/{id}`), D1 with versioned migrations, private R2 via Worker bindings, Sign in with Apple verified server-side, separate staging and production resources. Settle encryption key recovery and account deletion first.
- Never log note text, photos, or tokens.
- Public pages use the same pencil-on-paper look as the app: cream paper, graphite, tomato/marigold/sage/blush, hand-drawn feel, left-aligned, no blue or purple, no centered hero.
- Local dev: `npm install`, `npm run dev`. Deploy: `npm run deploy`.
