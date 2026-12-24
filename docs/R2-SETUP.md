# Afzal Academy — Cloudflare R2 setup (safe order)

Status 2026-12-24: code ready, Cloudflare account/credentials pending (user step).
Repo must NOT go private until R2 is verified live. Play not submitted from here.

## What is ready in code
- `lib/features/prep/pack_manager.dart`: base URL configurable at build time
  `--dart-define=PACK_BASE_URL=https://<public-base>/packs/`
  GitHub Pages is the automatic fallback if R2 fails.
- `tools/upload_r2.py`: uploads `docs/packs/*` (packs, syllabus.json,
  pins.json, most-repeated) + `docs/privacy.html`, then verifies public URLs.
  Credentials only from env vars, never committed, never pasted in chat.

## User steps (exact)
1. cloudflare.com par account banayein (email + password password-manager mein).
2. Dashboard > R2 Object Storage > Enable (card/PayPal lagta hai, free tier
   10 GB ke andar bill $0; hamara data ~76 MB).
3. Create bucket: naam `afzal-academy` (ya jo pasand ho).
4. Bucket > Settings > Public access: r2.dev subdomain ON karein
   (testing ke liye theek; production ke liye apna domain baad mein).
   Public base URL note karein, maslan `https://pub-xxxx.r2.dev`.
5. R2 > Manage API tokens > Create token: Object Read & Write, sirf is bucket.
   Access Key ID + Secret milega — chat mein NA bhejein; secure entry /
   password manager mein rakhein, Muse ko sirf "ready hai" batayein.
6. Muse upload script chalayega, public URLs verify karega
   (syllabus.json + privacy.html khulna check).
7. Naya build R2 URL ke saath, phone par pack download test.
8. Play Console mein privacy URL R2 wale link se update (user khud final check).
9. Kuch din dono hosts rakhein. Sab se aakhir mein repo private — pehle kabhi nahi.

## Costs
R2 free tier: 10 GB storage, egress free. Expected Rs 0 at current scale.
