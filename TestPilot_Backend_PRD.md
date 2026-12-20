# TestPilot Backend (Account Service) — Product Requirements Document

> **The phone does the testing. The backend only knows who you are.**

| Field | Value |
|---|---|
| Product | TestPilot Account Service (backend) |
| Document type | Backend PRD / technical design |
| Version | 1.0 (draft for review) |
| Companion docs | TestPilot PRD v2.0 · TestPilot Design Prompt (with accounts) · Round 1 pitch PDF |
| Team | SmoothOperator — Piyush Prajapat, Jayesh Chaudhary, Nirmit Angane |
| Date | 19 Dec 2026 · Round 2 submission deadline: 20 Dec 2026, 23:59 IST |
| Client | TestPilot Flutter app (Android), package `com.smoothoperator.testpilot` |
| Backend stack (decided) | **Node.js 22 + TypeScript · Express · PostgreSQL · Prisma · Nodemailer (SMTP) · Zod · JWT + rotating refresh tokens** |
| Status | Proposed. Values marked **(verify)** come from third-party pricing/docs and must be re-checked before launch |

---

## 1. Executive summary

TestPilot is an on-device AI tester. Every test, screen, recording, log and test password lives **on the phone**. The product's central promise is *"nothing leaves the phone unless you tap File on GitHub or Export."*

The design adds an **optional TestPilot account** (sign up, log in, verify email, reset password, Google and GitHub sign-in) so a developer can keep their **settings and plan** across phones. That is the only reason this backend exists.

So the backend is deliberately **small**:

1. **Identity:** sign-up, email verification, login, sessions, password reset, social sign-in, delete account.
2. **Email:** send verification codes and reset links through **Nodemailer over SMTP**.
3. **Light cloud data:** profile (name, email, plan) and a small, whitelisted **settings** document.
4. **Static metadata:** the AI model manifest (where to download the on-device model) and an app-update check.

> **Golden rule:** the backend is an *optional extra*. TestPilot must run every test, fully offline, with the backend switched off or the user logged out. A backend outage must never block testing.

### 1.1 What the backend is **not**

- Not a test runner. No AI inference happens on the server.
- Not storage for tests, bugs, screenshots, videos, logs, step history or screen maps.
- Not a store for test accounts (the passwords TestPilot types into the app under test) or GitHub tokens.
- Not a web dashboard (still out of scope, per PRD v2.0 §3.2).

---

## 2. Scope

### 2.1 In scope

| # | Capability | Priority |
|---|---|---|
| B1 | Email + password sign-up with **6-digit email verification code** | P0 |
| B2 | Login, access token + rotating refresh token, logout, "keep me logged in" | P0 |
| B3 | Forgot password → email link → set new password | P0 |
| B4 | Transactional email via **Nodemailer** (verification, reset, "password changed") | P0 |
| B5 | `GET /me`, edit name, change password | P0 |
| B6 | **Delete account** (two-step, required by design) | P1 (do before launch) |
| B7 | **Sign in with Google** (ID-token verification) | P1 |
| B8 | **Sign in with GitHub** (identity only) | P1 |
| B9 | Settings sync (whitelisted JSON, versioned) | P1 |
| B10 | AI model manifest + app update check | P1 |
| B11 | Plan field (Free / Pro / Team) readable by the app | P1 (manual assignment) |
| B12 | List / revoke my sessions ("Connected devices") | P2 |
| B13 | Link / unlink Google & GitHub to an existing account | P2 |
| B14 | Payments (Pro ₹299/mo, Team ₹999/mo) | P2 — roadmap |
| B15 | Team features (shared goals, shared history, dashboard) | P2 — roadmap, needs a PRD change |

### 2.2 Out of scope (this version)

Test data sync · cloud AI · web dashboard · push notifications · analytics/telemetry · admin UI (use SQL for now) · multi-tenant teams · SSO/SAML · phone-number/OTP login · iOS.

### 2.3 Data classification — what may and may not touch the server

| Data | Where it lives | Server may store? |
|---|---|---|
| Name, email, password hash, plan | Server | **Yes** |
| Settings (depth, never-tap words, toggles, retention days) | Phone + server copy | **Yes**, whitelisted fields only |
| Refresh-token hashes, session metadata (device name, last seen) | Server | **Yes** |
| Tests, steps, screenshots, recordings, crash logs, screen maps | Phone only | **Never** |
| App-under-test package names, app descriptions, expectations | Phone only | **No** (could reveal unreleased apps) |
| **Test accounts** (login for the app under test) | Phone secure storage | **Never** |
| GitHub personal access token (for filing issues) | Phone secure storage | **Never** |
| TestPilot password (plaintext) | Typed by user | Only in transit over HTTPS; stored as an **Argon2id hash** |

The server **rejects** any settings key outside the whitelist (§11), so a client bug cannot upload a secret by accident.

---

## 3. Changes this causes in the existing documents

The existing PRD says there is **no backend and no user accounts** (PRD v2.0 §3.2, header table, §19 privacy, §22 scoring). Adding accounts contradicts that. The team must pick one story and use it everywhere (deck, README, demo video).

| Document | Current statement | Needed change |
|---|---|---|
| PRD v2.0 §3.2 Non-goals | "No web dashboard, no backend server, no user accounts" | "No web dashboard. **An optional account service** (identity + settings only) exists. Tests never leave the phone." |
| PRD v2.0 §19 Privacy | "Data leaves the phone only on File on GitHub or Export" | Add: "…or when the user chooses to sign in (name, email, settings)." |
| Design Prompt — Privacy page, Welcome, Onboarding slide 3 | "No account, no server" (older file) | Use the account-aware wording (newer file already does). |
| Design Prompt — Welcome/Login captions | "keeps your settings **and GitHub connection** if you change phones" | **Change to "keeps your settings".** GitHub tokens never reach the server (§2.3). See §9.8. |
| Pitch deck / README | "100% on-device, no server" | "100% on-device testing. Optional account for settings. Tests stay on the phone." |

This is a small honest nuance, and it protects the privacy claim, which judges will check.

---

## 4. Users and what the backend does for each screen

| Persona | Backend value |
|---|---|
| Riya (student) | Log in on a new phone and get her defaults back |
| Arjun (freelancer) | Plan (Pro) follows him across phones |
| Startup team | Foundation for team plan later (not built now) |

### 4.1 Screen → endpoint map (from the Design Prompt)

| Screen (design ref) | Backend calls |
|---|---|
| Splash `C.1` | `POST /auth/refresh` (silent). Valid → Home. Fail → Login with banner "Your session expired. Log in again." |
| Welcome `C.3` | none ("Continue without an account" never calls the server) |
| Sign up `C.3a` | `POST /auth/signup`; social: `POST /auth/google`, GitHub flow (§7.3) |
| Verify email `C.3c` | `POST /auth/verify-email`, `POST /auth/resend-code` |
| Log in `C.3b` | `POST /auth/login`, social endpoints |
| Forgot password `C.3d` | `POST /auth/forgot-password` |
| Set new password `C.3e` | `POST /auth/reset-password` (token comes from the email link) |
| AI model setup `C.5` | `GET /model/manifest`, then the app downloads the file from the CDN URL |
| Home status chip | none (local) |
| Settings → Account `C.28` | `GET /me`, `PATCH /me`, `POST /me/password`, `GET /me/identities`, `POST /auth/logout`, `DELETE /me` |
| Settings → Test defaults, Vision checks, retention | `GET /me/settings`, `PUT /me/settings` |
| About / update banner (optional) | `GET /app/latest` |
| Everything else (testing, bugs, reports, GitHub filing, export) | **No backend** |

---

## 5. Tech stack

### 5.1 Decision table

| Layer | Choice | Why | Alternative if it fails |
|---|---|---|---|
| Runtime | **Node.js 22 LTS** (verify LTS status on deploy day) | Team already writes JS/Dart; Nodemailer is a Node library | — |
| Language | **TypeScript (strict)** | Catches API-shape bugs early; shared types in docs | — |
| HTTP framework | **Express 5** | Most familiar, huge ecosystem, simplest to debug | Fastify |
| Validation | **Zod** | One schema validates requests and produces typed data | — |
| Database | **PostgreSQL 16** | Relational fits users/sessions/identities; `jsonb` fits settings | — |
| ORM / migrations | **Prisma** | Fast schema → migration → typed client; good for a 3-person team under time pressure | Drizzle, Kysely |
| Passwords | **`argon2` (Argon2id)** | Current best-practice password hash | `bcrypt` (cost 12) if native build fails |
| Tokens | **`jsonwebtoken`** (HS256) for access tokens; **opaque random** refresh tokens | Simple, short-lived access token + revocable refresh | `jose` for EdDSA later |
| **Email** | **Nodemailer** → SMTP relay | **Chosen by the team.** Nodemailer is the client; it needs an SMTP server behind it (§5.2) | Brevo HTTP API if SMTP ports are blocked |
| Google verification | **`google-auth-library`** | Google recommends verifying ID tokens on the server with their library | — |
| Rate limiting | **`express-rate-limit`** + per-email counters in Postgres | No Redis needed on a single instance | `rate-limiter-flexible` + Redis when scaling |
| Security headers | **`helmet`** | Sensible defaults | — |
| Logging | **`pino`** with redaction | Fast, structured; redacts passwords/tokens | — |
| Tests | **Vitest + Supertest** | Quick, TypeScript-native | Jest |
| Container | **Docker** (multi-stage) | Same image locally and on host | — |
| Local dev mail catcher | **Mailpit** (Docker) | See emails without sending any | Ethereal |

### 5.2 Nodemailer needs an SMTP server

Nodemailer only *speaks* SMTP; it does not deliver mail by itself. Options:

| SMTP relay | Free allowance | Notes |
|---|---|---|
| **Brevo** (recommended) | 300 emails/day, free, no credit card **(verify)** | Highest free daily limit among common providers in 2026 comparisons; SMTP relay + API |
| Resend | 3,000/month but **100/day** **(verify)** | Nice API; daily cap is the catch |
| Gmail SMTP + App Password | ~500/day on a free Gmail **(verify)** | OK for *local dev only*: sends as a personal address, may be throttled, needs 2-step verification |
| Mailjet | 6,000/month, 200/day **(verify)** | Alternative |
| Amazon SES | 3,000/month for 12 months, then pay-per-use **(verify)** | Needs a verified domain and an account out of sandbox |

**Recommendation:** Nodemailer + **Brevo SMTP** in production/demo; **Mailpit** locally. Gmail App Password is the emergency fallback.

**Deliverability warning:** to keep verification codes out of spam, send from an address on a domain **you control** with **SPF + DKIM** records set. Without a domain, mail comes from a generic sender and often lands in spam or promotions. Buy or reuse a cheap domain (needed anyway for the reset link and legal pages, §9.9).

**Capacity check:** each sign-up = 1–2 emails, each reset = 1–2. At 300/day that is roughly 100–150 new users per day, plenty for a hackathon.

### 5.3 Hosting and database

| Piece | Recommendation | Caveats **(verify all before relying on them)** |
|---|---|---|
| API host | **Render** web service (Docker or Node) | Free instances sleep after inactivity, so the first request can be slow (cold start). Use a $7/mo instance or an uptime-ping for demo day. Railway is the paid alternative. Fly.io no longer has a free tier for new users. |
| PostgreSQL | **Supabase** (use it purely as managed Postgres) or **Neon** | Supabase free: 500 MB DB, and free projects **pause after one week of inactivity**. Do not rely on Render's free Postgres (time-limited). |
| Model file hosting | **Cloudflare R2** | Free tier: 10 GB storage, 1 M Class A, 10 M Class B ops, **zero egress fees**. A ~1.4 GB model fits. Public bucket needs a custom domain on Cloudflare. |
| Email | Brevo SMTP (see §5.2) | Daily cap 300 |
| DNS / domain | Any registrar + Cloudflare DNS | Needed for SPF/DKIM, the API URL, the reset-link redirect page |
| Backups | Nightly `pg_dump` via GitHub Actions to R2 | Free tier has no point-in-time recovery |

> **Why not Supabase Auth / Firebase Auth?** They would be quicker, but the team wants SMTP via Nodemailer and full control of the email flow and data. Building our own auth costs more time and demands more care. §13 lists every security rule we must then follow ourselves. If time runs out, Supabase Auth with custom SMTP is the documented fallback (Supabase's default mailer sends only to team members, so custom SMTP is required anyway).

---

## 6. Architecture

```
┌──────────────── TestPilot app (Flutter · GetX) ────────────────┐
│  Auth screens · Settings · Model setup                          │
│  dio (HTTPS) ── interceptor: attach access token, refresh on 401│
│  flutter_secure_storage: refresh token                          │
│  google_sign_in (ID token) · app_links (deep links)             │
└───────────────┬────────────────────────────────────────────────┘
                │ HTTPS  /v1/*   (JSON)
┌───────────────▼────────────────────────────────────────────────┐
│  TestPilot API  (Node 22 · TypeScript · Express)                │
│  routes → controllers → services → repositories (Prisma)        │
│  middleware: requestId · helmet · rate-limit · zod · auth · err │
│                                                                 │
│  AuthService  TokenService  PasswordService  SettingsService    │
│  MailService (Nodemailer + outbox)  GoogleVerifier  GitHubOAuth │
└───────┬─────────────────────┬──────────────────────┬───────────┘
        │ SQL                 │ SMTP 587 (STARTTLS)  │ HTTPS
┌───────▼───────┐     ┌───────▼────────┐     ┌───────▼───────────┐
│  PostgreSQL   │     │ Brevo SMTP     │     │ Google · GitHub   │
│ users, …      │     │ relay → inbox  │     │ (token verify,    │
└───────────────┘     └────────────────┘     │  OAuth)           │
                                             └───────────────────┘
          Model file download (not via the API):  App ── HTTPS ──▶ Cloudflare R2 / CDN
```

Design choices:
- **Single stateless API instance** (no Redis, no queue broker). Email sending goes through a small **Postgres outbox table** + in-process worker for retries.
- The API is **not** in the test path. If it is down, only sign-in and settings sync are affected.

---

## 7. Authentication design

### 7.1 Tokens

| Token | Format | Lifetime | Stored where |
|---|---|---|---|
| **Access token** | JWT (HS256): `sub` (user id), `sid` (session id), `iat`, `exp` | **15 minutes** | App memory only |
| **Refresh token** | 256-bit random, base64url | **30 days sliding** if "Keep me logged in" is on; **24 h absolute** if off | App: `flutter_secure_storage`. Server: **SHA-256 hash only** |

**Rotation with reuse detection:** every `/auth/refresh` returns a **new** refresh token and marks the old one used. If a used token is presented again, the whole session (token family) is revoked, which handles stolen tokens. The app must handle a rare race (two parallel refreshes) by serialising refresh calls in the dio interceptor.

### 7.2 Passwords

- Rule (matches the design checklist): **≥ 8 characters, at least one letter and one number**, max 128. Reject the most common passwords (use a small embedded list or `zxcvbn`).
- Hash with **Argon2id** (starting parameters: memory 19 MiB, 2 iterations, 1 lane, per OWASP guidance **(verify)**). Benchmark on the host; keep hash time ≈ 50–150 ms.
- Normalise email: trim + lowercase; unique index on the lowercased value.
- Never log, return or email a password.

### 7.3 Flows

**Email sign-up (C.3a → C.3c)**
1. `POST /auth/signup` → validate → create user (`email_verified=false`) → create a 6-digit code → queue email → `201 {email, resendAvailableInSec: 60}`. **No tokens yet.**
2. User types the code → `POST /auth/verify-email {email, code}` → on success mark verified → **issue tokens** (user lands in Permissions).
3. Code rules: generated with `crypto.randomInt`, stored as **HMAC-SHA256(code, server pepper)**, **10-minute expiry**, **5 wrong attempts** then the code is dead, **one active code per user**. Expired → the API returns `CODE_EXPIRED` **and sends a fresh code** (matches design copy "This code expired. We sent a new one.").
4. Resend: **60 s cooldown** (design shows "Resend in 0:42"), max 5 per hour.

**Login (C.3b)**
- `POST /auth/login {email, password, keepLoggedIn, deviceName}`.
- Unknown email and wrong password return the **same** error and take similar time (verify a dummy hash for unknown emails). Message never says which part was wrong.
- Unverified email → `EMAIL_NOT_VERIFIED` and a new code is sent (design: "Verify your email first. We sent a code to…").
- **Lockout:** 5 failed attempts per email per 5 minutes → `TOO_MANY_ATTEMPTS` with `retryAfterSec` (design: "Too many tries. Wait 5 minutes", countdown in the UI).
- Social-only accounts (no password) get the same generic error plus a hint to use Google/GitHub.

**Forgot / reset password (C.3d, C.3e)**
1. `POST /auth/forgot-password {email}` → **always `202`** with no hint whether the account exists (design: "If an account exists…"). If it exists, email a link.
2. Token: 32 random bytes, stored as SHA-256, **30-minute expiry**, **single use**. Rate limit 3/hour per email, 10/hour per IP.
3. The email contains an **HTTPS link**: `https://api.<domain>/r/reset?token=…`. That tiny server page redirects to `testpilot://reset?token=…` so the app opens; if the app is not installed it shows "Open this link on the phone where TestPilot is installed." (Android App Links need a verified domain; the redirect page works without them.)
4. `POST /auth/reset-password {token, newPassword}` → sets the hash, **revokes all sessions**, sends a "Your password was changed" email, returns `204`. Expired/used link → `RESET_TOKEN_EXPIRED` ("This link expired. Request a new one.").

**Google sign-in (C.3a/C.3b)**
1. App uses `google_sign_in`, requests an **ID token** with the **Web client ID** as server client ID.
2. `POST /auth/google {idToken}`. Server verifies signature, `aud`, `iss`, `exp` with `google-auth-library`; requires `email_verified=true`.
3. Identify the user by Google's **`sub`** (permanent id), never by email alone. First time: create user (already verified). If a password account with the same verified email exists, **link** it. Delete any *unverified* password-signup record for that email (pre-hijacking protection).
4. Returns our own tokens (same shape as login).

**GitHub sign-in (identity only)**
GitHub's web flow needs a **client secret**, which must not live in the app, so the server does the exchange:
1. App opens a Custom Tab to `GET /auth/github/start?state=<random>` → redirects to GitHub authorize with scopes **`read:user user:email` only**.
2. GitHub calls `GET /auth/github/callback?code&state` → server exchanges the code, calls `GET /user` and `GET /user/emails`, picks the **primary verified** email, creates/links the user.
3. Server redirects to `testpilot://auth/github?code=<one-time 60 s code>`.
4. App calls `POST /auth/github/exchange {code}` → our tokens. The one-time code is single-use and bound to the `state`.
- This token is **not** stored and **not** used to file issues. Issue filing stays on-device with the user's fine-grained PAT (PRD M19). See §9.8.

**Logout:** `POST /auth/logout {refreshToken}` revokes that session. `POST /auth/logout-all` revokes every session.

**Delete account (C.28)**: `DELETE /me {confirm: "DELETE", password?}` (password users must re-enter it; social users must have logged in within the last 5 minutes). Deletes user, identities, sessions, settings, codes and outbox rows in one transaction and sends a goodbye email. Tests on the phone are untouched (design copy).

### 7.4 Account linking rules

- Match by provider id first; link by email **only** when the provider asserts the email is verified.
- A user may have at most one identity per provider.
- Unlinking the last login method is blocked.

---

## 8. Email (Nodemailer) design

### 8.1 Transport

```ts
// mail/transport.ts
import nodemailer from "nodemailer";

export const transport = nodemailer.createTransport({
  host: process.env.SMTP_HOST,            // e.g. smtp-relay.brevo.com (verify in Brevo dashboard)
  port: Number(process.env.SMTP_PORT ?? 587),
  secure: false,                          // 587 = STARTTLS; use true only for 465
  requireTLS: true,
  auth: { user: process.env.SMTP_USER, pass: process.env.SMTP_PASS },
  pool: true, maxConnections: 3, maxMessages: 100,
});

// On boot: await transport.verify()  → fail fast with a clear log if SMTP is misconfigured.
```

### 8.2 Outbox pattern (reliability without a queue server)

1. The request handler inserts a row in `email_outbox` (`to`, `template`, `payload`, `status=pending`) in the **same transaction** as the code/token row.
2. A worker in the same process polls every 2 s, sends with Nodemailer, marks `sent`, or retries with backoff (30 s, 2 min, 10 min; max 5) then `failed`.
3. API responses never wait on SMTP. The user sees "Check your email" immediately.
4. Do **not** store the plaintext code/token in the outbox for longer than needed: the payload is deleted when the row is marked `sent`.

### 8.3 Templates (plain, no emoji, sentence case, matches app voice)

| Template | Subject | Body essentials |
|---|---|---|
| `verify_email` | "Your TestPilot code: 482913" | The 6-digit code in large text; "It expires in 10 minutes."; "If you didn't create a TestPilot account, ignore this email." |
| `reset_password` | "Reset your TestPilot password" | Button + plain link; "This link works once and expires in 30 minutes."; "If you didn't ask for this, you can ignore it." |
| `password_changed` | "Your TestPilot password was changed" | Time, approximate device; "Not you? Reset your password now." |
| `account_deleted` | "Your TestPilot account was deleted" | Confirmation only |

Each template has an **HTML and a plain-text** part, a fixed `From` (`TestPilot <no-reply@<domain>>`), and a `Reply-To` for support. No tracking pixels, no marketing content (this keeps deliverability high and respects the privacy promise).

### 8.4 Email safety

- Subject and body never include a password, access token or refresh token.
- Rate limits (§13.3) prevent using the API to spam someone's inbox.
- Hard cap: stop sending when the provider's daily quota is near (configurable `EMAIL_DAILY_CAP=280`) and return `503 EMAIL_TEMPORARILY_UNAVAILABLE`, so the app can say "Couldn't send the email. Try again later or continue without an account."

---

## 9. API specification

Base URL: `https://api.<domain>/v1` · JSON · UTF-8 · HTTPS only · `Authorization: Bearer <accessToken>` for protected routes · every response carries `X-Request-Id`.

### 9.1 Conventions

**Error shape**
```json
{ "error": { "code": "EMAIL_TAKEN", "message": "This email already has an account.", "fields": { "email": "…" }, "retryAfterSec": 300 } }
```
`message` is safe to show; the app may replace it with its own copy per `code`.

| HTTP | `code` | Meaning → app copy (from Design Prompt) |
|---|---|---|
| 422 | `VALIDATION_ERROR` | Field errors in `fields` → inline messages ("Enter a valid email, like riya@mail.com") |
| 409 | `EMAIL_TAKEN` | "This email already has an account." + "Log in instead" |
| 401 | `INVALID_CREDENTIALS` | "Email or password is wrong. Try again or reset your password." |
| 403 | `EMAIL_NOT_VERIFIED` | "Verify your email first. We sent a code to …" |
| 429 | `TOO_MANY_ATTEMPTS` | "Too many tries. Wait 5 minutes or reset your password." (`retryAfterSec`) |
| 400 | `CODE_INVALID` | "That code is wrong. Check the email and try again." |
| 410 | `CODE_EXPIRED` | "This code expired. We sent a new one." |
| 400 | `RESET_TOKEN_INVALID` | "This link isn't valid. Request a new one." |
| 410 | `RESET_TOKEN_EXPIRED` | "This link expired. Request a new one." |
| 401 | `TOKEN_EXPIRED` | Access token expired → app refreshes silently |
| 401 | `SESSION_REVOKED` | Refresh failed → "Your session expired. Log in again." |
| 401 | `SOCIAL_TOKEN_INVALID` | Social sign-in failed → "Sign-in failed. Try again." |
| 409 | `SETTINGS_CONFLICT` | Another phone changed settings → app merges / reloads |
| 503 | `EMAIL_TEMPORARILY_UNAVAILABLE` | See §8.4 |
| 500 | `INTERNAL` | "Something went wrong on our side. Try again." |

**Idempotency:** `POST /auth/signup` and `/auth/resend-code` are safe to retry (the same pending signup returns the same state; rate limits apply).

### 9.2 Auth endpoints

| Method & path | Auth | Request | Success response |
|---|---|---|---|
| `POST /auth/signup` | – | `{name, email, password, acceptedTerms:true}` | `201 {email, resendAvailableInSec}` |
| `POST /auth/verify-email` | – | `{email, code, deviceName?}` | `200 {accessToken, refreshToken, expiresIn, user}` |
| `POST /auth/resend-code` | – | `{email}` | `202 {resendAvailableInSec}` (same reply whether or not the email exists) |
| `POST /auth/login` | – | `{email, password, keepLoggedIn, deviceName}` | `200 {accessToken, refreshToken, expiresIn, user}` |
| `POST /auth/refresh` | – | `{refreshToken}` | `200 {accessToken, refreshToken, expiresIn}` (rotated) |
| `POST /auth/logout` | – | `{refreshToken}` | `204` |
| `POST /auth/logout-all` | Bearer | – | `204` |
| `POST /auth/forgot-password` | – | `{email}` | `202` always |
| `POST /auth/reset-password` | – | `{token, newPassword}` | `204` |
| `POST /auth/google` | – | `{idToken, deviceName}` | `200` same as login |
| `GET /auth/github/start` | – | query `state` | `302` to GitHub |
| `GET /auth/github/callback` | – | GitHub query | `302` to `testpilot://auth/github?code=…` |
| `POST /auth/github/exchange` | – | `{code, state, deviceName}` | `200` same as login |
| `GET /r/reset` | – | query `token` | HTML page → redirects to `testpilot://reset?token=…` |

`user` object: `{id, name, email, emailVerified, plan: "free"|"pro"|"team", identities: ["password","google","github"], createdAt}`.

### 9.3 Account endpoints (Bearer)

| Method & path | Request | Response |
|---|---|---|
| `GET /me` | – | `{user}` |
| `PATCH /me` | `{name}` | `{user}` |
| `POST /me/password` | `{currentPassword, newPassword}` | `204` (revokes all *other* sessions, emails a notice) |
| `GET /me/identities` | – | `[{provider, linkedAt, email}]` |
| `POST /me/identities/google` · `/github/...` | provider proof | `204` (P2) |
| `DELETE /me/identities/:provider` | – | `204` (P2, blocked if last method) |
| `GET /me/sessions` | – | `[{id, deviceName, lastSeenAt, current}]` (P2) |
| `DELETE /me/sessions/:id` | – | `204` (P2) |
| `GET /me/settings` | – | `{version, settings}` (`ETag`) |
| `PUT /me/settings` | `{baseVersion, settings}` | `{version, settings}` or `409 SETTINGS_CONFLICT` |
| `DELETE /me` | `{confirm:"DELETE", password?}` | `204` |

### 9.4 Public endpoints

| Method & path | Purpose | Response |
|---|---|---|
| `GET /health` | Uptime ping, DB check | `{status:"ok", time}` |
| `GET /model/manifest` | Which on-device model to download | see §12 |
| `GET /app/latest` | Update check | `{versionName, versionCode, minSupportedVersionCode, apkUrl?, notes}` |
| `GET /legal/terms`, `GET /legal/privacy` | Static pages linked from the sign-up checkbox | HTML |

### 9.5 Example: login

```http
POST /v1/auth/login
Content-Type: application/json

{ "email": "riya@mail.com", "password": "••••••••", "keepLoggedIn": true, "deviceName": "iQOO 16" }
```
```json
200 OK
{
  "accessToken": "eyJhbGciOi…",
  "refreshToken": "q3Zr…",
  "expiresIn": 900,
  "user": { "id": "usr_01J…", "name": "Riya Sharma", "email": "riya@mail.com",
            "emailVerified": true, "plan": "free", "identities": ["password"] }
}
```

### 9.6 Versioning and compatibility

All routes live under `/v1`. Breaking changes → `/v2`. `GET /app/latest` returns `minSupportedVersionCode` so an old app can be told to update.

### 9.7 CORS

The mobile app does not need CORS. Leave it **disabled** (no wildcard origins).

### 9.8 Open design decision: "GitHub connection across phones"

The design promises the GitHub connection follows the account. That would need the **GitHub token on the server** (or synced via our server), which contradicts "nothing sensitive leaves the phone." Options:

| Option | Privacy | Effort | Recommendation |
|---|---|---|---|
| A. Token stays on phone; user re-pastes it on a new phone. Sync only GitHub **username** (display) | Best | Lowest | **Choose A** |
| B. Sync token **end-to-end encrypted** with a user passphrase | Good | High | Roadmap |
| C. Store token on server | Poor | Medium | **Do not do this** |

---

## 10. Data model (PostgreSQL)

```sql
-- Extensions
CREATE EXTENSION IF NOT EXISTS citext;

CREATE TYPE plan_t AS ENUM ('free','pro','team');

CREATE TABLE users (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  name            text        NOT NULL CHECK (char_length(name) BETWEEN 1 AND 80),
  email           citext      NOT NULL UNIQUE,
  email_verified  boolean     NOT NULL DEFAULT false,
  password_hash   text,                         -- NULL for social-only accounts
  plan            plan_t      NOT NULL DEFAULT 'free',
  terms_accepted_at timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  updated_at      timestamptz NOT NULL DEFAULT now()
);                                              -- accounts are hard-deleted (see §14)

CREATE TABLE auth_identities (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id          uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  provider         text NOT NULL CHECK (provider IN ('google','github')),
  provider_user_id text NOT NULL,               -- Google 'sub' / GitHub numeric id
  provider_email   citext,
  created_at       timestamptz NOT NULL DEFAULT now(),
  UNIQUE (provider, provider_user_id),
  UNIQUE (user_id, provider)
);

CREATE TABLE sessions (                          -- one row = one logged-in device
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id       uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  device_name   text,
  keep_logged_in boolean NOT NULL DEFAULT true,
  created_at    timestamptz NOT NULL DEFAULT now(),
  last_seen_at  timestamptz NOT NULL DEFAULT now(),
  revoked_at    timestamptz
);

CREATE TABLE refresh_tokens (
  id           uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  session_id   uuid NOT NULL REFERENCES sessions(id) ON DELETE CASCADE,
  token_hash   bytea NOT NULL UNIQUE,           -- SHA-256 of the token
  expires_at   timestamptz NOT NULL,
  used_at      timestamptz,                     -- set on rotation; reuse => revoke session
  created_at   timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE email_codes (                       -- 6-digit verification codes
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  purpose     text NOT NULL CHECK (purpose IN ('verify_email')),
  code_hmac   bytea NOT NULL,
  attempts    int  NOT NULL DEFAULT 0,
  expires_at  timestamptz NOT NULL,
  consumed_at timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX one_active_code ON email_codes(user_id, purpose) WHERE consumed_at IS NULL;

CREATE TABLE password_resets (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash  bytea NOT NULL UNIQUE,
  expires_at  timestamptz NOT NULL,
  used_at     timestamptz,
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE oauth_handoffs (                    -- GitHub callback -> app one-time codes
  code_hash   bytea PRIMARY KEY,
  user_id     uuid NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  state_hash  bytea NOT NULL,
  expires_at  timestamptz NOT NULL,
  used_at     timestamptz
);

CREATE TABLE user_settings (
  user_id    uuid PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  version    int  NOT NULL DEFAULT 1,
  settings   jsonb NOT NULL DEFAULT '{}'::jsonb,
  updated_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE login_attempts (                    -- lockout + rate limiting
  id          bigserial PRIMARY KEY,
  email       citext,
  ip          inet,
  kind        text NOT NULL,                     -- login | forgot | resend | verify
  success     boolean NOT NULL,
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON login_attempts(email, kind, created_at);

CREATE TABLE email_outbox (
  id          bigserial PRIMARY KEY,
  to_email    citext NOT NULL,
  template    text   NOT NULL,
  payload     jsonb,                              -- cleared when sent
  status      text   NOT NULL DEFAULT 'pending',  -- pending | sent | failed
  attempts    int    NOT NULL DEFAULT 0,
  next_try_at timestamptz NOT NULL DEFAULT now(),
  created_at  timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE audit_events (                      -- security log, no secrets
  id         bigserial PRIMARY KEY,
  user_id    uuid,
  event      text NOT NULL,   -- signup, login, login_failed, password_reset, password_changed, account_deleted…
  ip         inet,
  user_agent text,
  created_at timestamptz NOT NULL DEFAULT now()
);
```

**Housekeeping job (hourly):** delete expired/consumed `email_codes`, `password_resets`, `oauth_handoffs`, expired `refresh_tokens`, `login_attempts` older than 24 h, `sent` outbox rows older than 7 days, `audit_events` older than 90 days, and **unverified users older than 7 days**.

---

## 11. Settings sync

The server stores a **small JSON document** and validates it against a **strict whitelist** (Zod `.strict()`); unknown keys are rejected with `422`.

```json
{
  "schema": 1,
  "testDefaults": {
    "depth": "quick",
    "trickyInputs": true,
    "rotationTest": false,
    "neverTap": ["Pay", "Buy", "Delete account", "Send", "Call", "Logout"]
  },
  "ai": { "visionChecks": false },
  "privacy": { "deleteTestsOlderThanDays": 30 },
  "ui": { "dismissedTips": ["add_test_account"] }
}
```

Rules:
- Max size **8 KB**. Max 50 never-tap words, each ≤ 40 chars.
- **Optimistic concurrency:** client sends `baseVersion`. If it differs from the stored `version` → `409 SETTINGS_CONFLICT` with the server copy; the app reloads or merges. Last-writer-wins is acceptable for these low-stakes values.
- **Never allowed in settings:** passwords, tokens, test accounts, app package names, app descriptions, expectations, GitHub repo names (until an opt-in feature is designed).
- The app keeps working from its local copy; sync is best-effort in the background after login, on settings change, and on app start.

---

## 12. AI model manifest and app update check

The 1.4 GB on-device model (Design C.5) must come from somewhere. The API does **not** serve the file; it serves a signed-off **manifest**, and the app downloads from a CDN.

```json
GET /v1/model/manifest
{
  "models": [{
    "id": "decision-llm",
    "name": "<model name and quantisation>",
    "version": "2026-12-19",
    "sizeBytes": 1503238553,
    "sha256": "<hex>",
    "url": "https://models.<domain>/decision-llm-2026-12-19.bin",
    "runtime": "mediapipe | llama.cpp",
    "minFreeStorageBytes": 2147483648,
    "license": "<license name + link>"
  }]
}
```

- The app verifies **sha256** after download and supports resume (HTTP range requests are provided by R2/CDN).
- The manifest can be a **static JSON file** committed to the repo and served by the API; no database table needed.
- The manifest is public: no login required (model setup happens before sign-in in the first-launch flow).
- **Check the licence of the chosen model** before redistributing it from your own bucket; if redistribution is not allowed, point `url` to the vendor's official host instead.
- `GET /app/latest` is likewise a static JSON file.

---

## 13. Security requirements

### 13.1 Checklist (must pass before launch)

| # | Requirement |
|---|---|
| S1 | HTTPS only; HSTS; reject plain HTTP |
| S2 | Passwords hashed with Argon2id; plaintext never logged |
| S3 | Refresh tokens, reset tokens, verification codes stored **hashed** only |
| S4 | Refresh-token rotation with reuse detection |
| S5 | Constant-time comparison for codes/tokens (`crypto.timingSafeEqual`) |
| S6 | No account-existence leaks on login, forgot-password, resend-code. **Known trade-off:** sign-up must say "email already has an account" (the design requires it); mitigate with sign-up rate limits |
| S7 | All input validated with Zod; body limit 16 KB (settings 8 KB) |
| S8 | SQL only through Prisma (parameterised); no string-built queries |
| S9 | Google ID tokens verified server-side (`aud`, `iss`, `exp`, `email_verified`); identify by `sub` |
| S10 | GitHub OAuth `state` parameter checked; one-time handoff code, 60 s, single use |
| S11 | Secrets only in environment variables (never in the repo or the APK); `.env` in `.gitignore`; rotate the JWT secret if it leaks |
| S12 | Logs redact `authorization`, `password`, `newPassword`, `refreshToken`, `idToken`, `code`, `token` |
| S13 | Dependencies pinned; `npm audit` clean of high/critical; Dependabot on |
| S14 | Settings whitelist enforced (§11) |
| S15 | Unit test that searches logs/emails/responses for a known test password and finds nothing (mirrors the PRD's masking test) |
| S16 | No secrets in the Flutter app: only the Google *Web client ID* and the API base URL (both public) |

### 13.2 Threats and controls

| Threat | Control |
|---|---|
| Credential stuffing / brute force | Per-email and per-IP limits, 5-minute lockout, Argon2id cost |
| Stolen refresh token | Short access tokens, rotation + reuse detection, per-device revocation, logout-all, revoke-all on password change/reset |
| Code guessing (6 digits) | 5 attempts per code, 10-minute expiry, per-email verify limit |
| Email bombing through forgot/resend | Cooldowns, per-email and per-IP caps, daily global cap |
| Account takeover via social-login email match | Link only on provider-verified email; identify by provider id; delete unverified duplicates |
| Open redirect on reset/GitHub pages | Redirect targets are fixed constants (`testpilot://…`), never taken from the request |
| Leaking secrets to the server by accident | Settings whitelist; app never has an API for tests/tokens |
| Database leak | Hashes only; no plaintext secrets; no test data stored |

### 13.3 Rate limits (starting values; tune after testing)

| Route / action | Limit |
|---|---|
| `POST /auth/signup` | 5 / hour / IP, 3 / day / email |
| `POST /auth/login` | 5 failures / 5 min / email → lock 5 min; 30 / 5 min / IP |
| `POST /auth/verify-email` | 5 attempts per code; 20 / hour / IP |
| `POST /auth/resend-code` | 60 s cooldown; 5 / hour / email |
| `POST /auth/forgot-password` | 3 / hour / email; 10 / hour / IP |
| `POST /auth/refresh` | 60 / hour / session |
| `PUT /me/settings` | 60 / hour / user |
| Global | 300 / 15 min / IP |

Behind Render/Cloudflare, set Express `trust proxy` correctly so the **real client IP** is used.

---

## 14. Privacy, compliance and data lifecycle

- **Data collected:** name, email, password hash (or provider id), plan, settings, session metadata (device name, last seen), security audit events. Nothing else. No analytics SDKs, no ad IDs.
- **Consent:** the sign-up checkbox "I agree to the Terms and Privacy policy" is mandatory; store `terms_accepted_at`. The links must open **real hosted pages** (`/legal/terms`, `/legal/privacy`), so write short, plain versions before launch.
- **Deletion:** `DELETE /me` is a **hard delete** in one transaction (account, identities, sessions, settings, codes). Audit rows keep only an anonymised event (user id set to NULL).
- **Retention:** see the housekeeping job (§10). Backups are deleted on a 30-day cycle.
- **India:** the Digital Personal Data Protection Act applies to personal data of users in India (name and email count). Keep consent records, offer deletion, and keep the privacy policy accurate. Have the exact obligations reviewed before a public launch **(verify with a legal professional; this PRD is not legal advice)**.
- **Hosting region:** choose the nearest region (Singapore or Mumbai if offered) for latency; state the region in the privacy policy.
- **Children:** the app targets developers; state a minimum age in the Terms.

---

## 15. Non-functional requirements

| Category | Requirement |
|---|---|
| Availability | Best effort for hackathon (single instance). App must function with the API down |
| Latency | p95 < 300 ms for non-hash routes; login/signup < 600 ms; cold start acceptable only on free hosting |
| Email | Verification email queued < 1 s; delivered typically within 30 s; failed sends retried |
| Capacity | Sized for hundreds of users; the design scales to thousands on one small instance |
| Security | §13 checklist |
| Observability | Structured JSON logs with request ids; `/health`; uptime monitor; error alerts to email/Discord |
| Backups | Nightly DB dump, 7 copies, restore tested once |
| Compatibility | Android 11+ clients; API versioned |
| Time | All timestamps UTC (ISO-8601); server clock via host NTP |
| Docs | OpenAPI file generated from Zod schemas or hand-written in `docs/openapi.yaml`; Postman collection committed |

---

## 16. Project structure and configuration

```
testpilot-backend/
├── src/
│   ├── server.ts                # boot: env check, DB, SMTP verify, start worker
│   ├── app.ts                   # express app, middleware, routes
│   ├── config/env.ts            # zod-validated environment
│   ├── routes/                  # auth.routes.ts · me.routes.ts · public.routes.ts
│   ├── controllers/
│   ├── services/                # auth · token · password · settings · identity
│   ├── mail/                    # transport.ts · outbox.worker.ts · templates/
│   ├── providers/               # google.ts · github.ts
│   ├── middleware/              # auth · rateLimit · validate · error · requestId
│   ├── schemas/                 # zod: auth, me, settings
│   ├── jobs/housekeeping.ts
│   └── utils/                   # crypto.ts (hmac, sha256, random) · logger.ts · errors.ts
├── prisma/schema.prisma · migrations/
├── static/                      # model-manifest.json · app-latest.json · legal pages · reset redirect html
├── test/                        # vitest + supertest
├── docs/                        # openapi.yaml · postman_collection.json · README
├── Dockerfile · docker-compose.yml (api + postgres + mailpit)
├── .env.example
└── .github/workflows/ci.yml · backup.yml
```

### 16.1 Environment variables

| Variable | Example / note |
|---|---|
| `NODE_ENV` | `production` |
| `PORT` | provided by host |
| `DATABASE_URL` | `postgresql://…` |
| `JWT_ACCESS_SECRET` | ≥ 32 random bytes |
| `CODE_PEPPER` | ≥ 32 random bytes (HMAC key for email codes) |
| `ACCESS_TOKEN_TTL_SEC` | `900` |
| `REFRESH_TTL_DAYS_KEEP` / `_SESSION_HOURS` | `30` / `24` |
| `SMTP_HOST`, `SMTP_PORT`, `SMTP_USER`, `SMTP_PASS` | from the SMTP provider |
| `MAIL_FROM` | `TestPilot <no-reply@yourdomain>` |
| `EMAIL_DAILY_CAP` | `280` |
| `GOOGLE_WEB_CLIENT_ID` | from Google Cloud Console |
| `GITHUB_CLIENT_ID`, `GITHUB_CLIENT_SECRET` | from a GitHub OAuth app |
| `PUBLIC_API_URL` | `https://api.yourdomain` |
| `APP_SCHEME` | `testpilot` |

---

## 17. Deployment and operations

1. **Local:** `docker compose up` → API + Postgres + Mailpit (all emails appear at `localhost:8025`). `npx prisma migrate dev`.
2. **CI (GitHub Actions):** lint → typecheck → test → build image. Block merges on failure.
3. **Production:** deploy the Docker image to Render (or Railway). Run `prisma migrate deploy` on release. Set env vars in the host dashboard.
4. **DNS:** `api.<domain>` → host; add SPF, DKIM (and DMARC) records for the SMTP provider; verify the sender in the provider dashboard.
5. **Third-party setup checklist:**
   - Google Cloud: create OAuth client IDs (Web + Android with the app's SHA-1 fingerprint); configure the consent screen. Production display name/logo needs Google's OAuth verification **(verify timeline)**.
   - GitHub: create an OAuth App; callback = `https://api.<domain>/v1/auth/github/callback`.
   - Brevo: create account, verify sender/domain, generate SMTP key.
   - Cloudflare R2: create bucket for the model, bind a custom domain.
6. **Monitoring:** free uptime monitor pinging `/health` every 5 minutes (also reduces cold starts on free hosts). Alerts to team chat.
7. **Backups:** nightly `pg_dump` workflow → R2; test a restore once.
8. **Runbook (one page):** how to rotate secrets, revoke all sessions (`UPDATE sessions SET revoked_at = now()`), manually set a plan (`UPDATE users SET plan='pro' WHERE email=…`), delete a user, and read logs.

---

## 18. Flutter integration notes (for the frontend developer)

| Topic | Guidance |
|---|---|
| HTTP | `dio` with a base URL from config; 10 s connect / 20 s receive timeouts |
| Interceptor | Add `Authorization` header; on `401 TOKEN_EXPIRED` call `/auth/refresh` **once** (serialise concurrent calls with a lock), retry the request; if refresh fails → clear tokens, route to `/auth/login` with the "session expired" banner |
| Storage | Refresh token in `flutter_secure_storage`; access token in memory (GetX `AuthService`) |
| GetX | `AuthService` (`GetxService`, permanent) holds `Rx<User?>`, `isLoggedIn`; `AuthBinding`/controllers per screen; route middleware redirects based on `AuthService` |
| Optional account | Every screen that works without an account must **not** require `AuthService.user`. "Continue without an account" sets a local flag only |
| Offline | Detect connectivity errors → show the design's offline banner; never block permissions/model/testing |
| Google | `google_sign_in` with `serverClientId` = Web client ID → send `idToken` to `/auth/google` |
| GitHub | Open Custom Tab (`flutter_web_auth_2` or `url_launcher`) → listen for `testpilot://auth/github?code=` with `app_links` → call `/auth/github/exchange` |
| Reset link | Register an intent filter for scheme `testpilot` and host `reset`; pass `token` to the Set-new-password screen |
| Verify-email boxes | Use the `email`/`code` from the sign-up response; show the cooldown from `resendAvailableInSec` |
| Biometric re-login (design: "Use fingerprint") | Local only: unlock the stored refresh token with `local_auth`; no backend change |
| Error mapping | Map `error.code` to the exact copy in Design Prompt C.3a–C.3e (§9.1 table) |
| Settings sync | On login: `GET /me/settings` and merge; on change: debounce 2 s then `PUT` |

**Android manifest additions:** deep-link intent filters for `testpilot://auth/github` and `testpilot://reset`; internet permission (already planned for GitHub/model download).

---

## 19. Testing strategy

| Area | Tests |
|---|---|
| Unit | password policy, Argon2 verify, token hashing, code generation/expiry/attempt limits, settings whitelist, error mapping |
| Integration (Supertest + test DB) | sign-up → verify → login → refresh (rotation) → reuse detection → logout; forgot → reset → old sessions revoked; lockout after 5 failures; settings conflict (409); delete account cascade |
| Email | Use Mailpit/Ethereal: subject/body correct, code present, link correct, **no password anywhere**, outbox retry on SMTP failure |
| Social | Mock Google verifier (valid, wrong `aud`, expired, unverified email); GitHub mock for primary-email selection; account-linking edge cases |
| Security | Secret-search test (S15); rate-limit tests; timing check that unknown-email login is not noticeably faster; `npm audit` |
| Contract | OpenAPI/Postman collection run in CI against the staging URL |
| End-to-end on a phone | Fresh install → sign up → code from real inbox → permissions → Home; reset link opens the app; session survives restart; logout; delete account |
| Load (light) | 50 concurrent logins on the chosen instance size (to size Argon2 cost) |
| Failure | API down → app still starts, tests still run; SMTP down → clear message, no crash |

---

## 20. Delivery plan

The Round 2 submission needs the **prototype APK, demo video, team video, repo and deck by 20 Dec 23:59 IST**. None of those requires the backend, and the core demo is deliberately offline. **Protect those five links first.** Treat the backend as a bonus layer built in the order below; if anything slips, hide the auth screens behind the "Continue without an account" path and ship.

| When | Deliverable | Done when |
|---|---|---|
| **Sat 19 Dec, afternoon** | Repo, Docker compose (Postgres + Mailpit), Prisma schema + migration, env validation, health route. `signup`, `verify-email`, `resend-code`, `login`, `refresh`, `logout`, `GET /me` with Argon2, JWT, rotation. Nodemailer + Mailpit | Flow works in Postman with codes visible in Mailpit |
| **Sat evening** | `forgot-password`, `reset-password`, reset redirect page, templates, rate limits, error codes. Deploy to Render + managed Postgres. Brevo SMTP live | Real email arrives in a real inbox from the deployed API |
| **Sun 20 Dec, morning** | Flutter integration (login, signup, verify, forgot, reset, interceptor), Google sign-in, `PUT /me/settings`, delete account | Fresh-phone end-to-end test passes |
| **Sun midday** | **Feature freeze.** Fix bugs, secret-search test, uptime ping, README + `.env.example`, Postman collection | Checklist §13.1 green |
| **Sun afternoon–evening** | Submit the five required links (backend only mentioned in README/deck as optional account service) | Submitted well before 23:59 |
| **Finale prep (22–25 Dec)** | GitHub sign-in, model manifest on R2, app-update check, sessions list, legal pages polished | — |
| **Post-hackathon** | Payments (Pro/Team), team features, admin tool, E2E-encrypted token sync, App Links | — |

---

## 21. Risks and mitigation

| Risk | Impact | Mitigation |
|---|---|---|
| Time (≈ 1.5 days left) | Backend half-done | Strict P0 order (§20); auth screens degrade gracefully; "Continue without an account" always works |
| Emails land in spam / not delivered | Users can't verify | Own domain + SPF/DKIM, verified sender, plain templates; test with Gmail and Outlook inboxes; show "Check spam" hint in the UI |
| SMTP daily cap (300) hit during demo | Verification fails | Daily cap guard + friendly error; keep a pre-verified demo account; add a second provider as fallback |
| Free hosting cold starts / DB pause | Slow or failed first request on demo day | Uptime ping; upgrade to a small paid instance for demo week; Supabase DB must be touched at least weekly |
| Building own auth incorrectly | Security incident, trust loss | §13 checklist, tests, short token lifetimes; fallback: Supabase Auth + custom SMTP |
| Privacy claim contradiction | Judges flag "no server" vs accounts | Update documents (§3); explain "optional account, tests never leave the phone" |
| Google sign-in config errors (SHA-1, client IDs) | Social login fails on device | Create client IDs early; test on the real phone with the release signing key |
| Model licence forbids re-hosting | Legal issue | Check licence; link to vendor host if needed |
| App/server clock or timezone bugs | Codes expire early | UTC everywhere; server-side expiry only |
| Credential leak (JWT secret in repo) | Full compromise | `.env` ignored; secret scanning on GitHub; rotate if exposed |

---

## 22. Open questions

1. **Domain name** for the API, email sender and legal pages? (Needed for SPF/DKIM and reset links.)
2. **Is the account feature definitely in the Round 2 build**, or only in the design for the finale? (Recommendation: demo is offline; account is a bonus.)
3. Which **Postgres host** (Supabase vs Neon) and which **API host** (Render vs Railway)? Who owns the accounts and billing?
4. Which **SMTP provider** — Brevo confirmed? Who owns the account and the sender domain?
5. Do we accept **option A** for GitHub (§9.8) and change the copy on Welcome/Login?
6. Should **sign-up be blocked for unverified emails from disposable domains**? (Optional.)
7. Is **Google sign-in** required for Round 2 or can it wait for the finale?
8. Where will the **model file** be hosted, and is it licensed for re-hosting?
9. Who writes and hosts the **Terms and Privacy** pages?
10. Pro/Team: will plans stay **manual** until after the hackathon? (Recommendation: yes.)

---

## 23. Glossary

| Term | Meaning |
|---|---|
| SMTP | The standard protocol for sending email between servers |
| Nodemailer | Node.js library that sends email through an SMTP server |
| SMTP relay | A service (e.g. Brevo) that accepts your email over SMTP and delivers it to inboxes |
| SPF / DKIM / DMARC | DNS records that prove an email really came from your domain |
| JWT | Signed token that carries who the user is; used here as a short-lived access token |
| Refresh token | Long-lived random token that gets a new access token; stored hashed on the server |
| Argon2id | Slow password-hashing algorithm that resists cracking |
| OAuth | Standard way to sign in with another service (Google, GitHub) |
| ID token | Signed proof from Google of who the user is; verified by our server |
| PKCE / state | Protections that bind an OAuth login to the app that started it |
| Outbox pattern | Save the email job in the database first, send it afterwards, retry on failure |
| Idempotent | Safe to repeat; the same request twice has the same effect as once |
| Test account | Login details TestPilot types *inside the app under test*; never sent to this backend |

---

## 24. References

Pricing and limits change often; re-check each before relying on it.

- Supabase pricing and free-tier limits (500 MB DB, project pause after a week of inactivity; default mailer limited to team members, custom SMTP required): https://supabase.com/pricing · https://supabase.com/changelog?types=policy
- Brevo free SMTP (300 emails/day): https://www.brevo.com/free-smtp-server
- Free SMTP comparison, 2026: https://sendlayer.com/blog/best-free-smtp-servers/
- Resend free plan (3,000/month, 100/day): https://wpmailsmtp.com/resend-review/
- Sign in with Google — verify ID tokens on the backend, use `sub`: https://developers.google.com/identity/siwg/best-practices
- Google: authenticate with a backend server: https://developers.google.com/identity/sign-in/android/backend-auth
- GitHub OAuth apps (web flow and device flow): https://docs.github.com/en/apps/oauth-apps/building-oauth-apps/authorizing-oauth-apps
- Cloudflare R2 pricing (zero egress, 10 GB free): https://www.cloudflare.com/r2/ · https://upstash.com/kb/cloudflare-r2-pricing-in-2026-storage-operations-and-real-monthly-bills
- Hosting free tiers 2026 (Render, Railway, Fly.io): https://render.com/articles/platforms-with-a-real-free-tier-for-developers-in-2026 · https://flaviocopes.com/hosting-free-tiers/
- OWASP Password Storage and Authentication cheat sheets (Argon2id parameters, session management): https://cheatsheetseries.owasp.org/
- Nodemailer docs: https://nodemailer.com/

---

> **Status:** v1.0 draft. Rate limits, token lifetimes and Argon2 parameters are starting values to tune after testing. Verify every third-party limit and price on the day you sign up.
>
> **TestPilot — Install your app. The phone tests it by itself.**
