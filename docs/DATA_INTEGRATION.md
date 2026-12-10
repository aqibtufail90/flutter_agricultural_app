# GrowLedger — real data integration plan

Living checklist for Phases 2 and 3 (replacing local demo data with Firestore
and free public APIs). **Status (8 Dec 2026): done.** The app holds no demo,
mock or sample data. Every record comes from Firestore under the signed-in
user's uid, from Open-Meteo, or from the device (GPS). Section 1 is the
original audit, kept for history. Section 5 is the current state.

**Rule for every module:** no seeded, sample or fabricated records. When there
is no data, the screen shows an empty state with a call to action; when a
request fails, it shows an error state with Retry.

---

## 1. Audit — where data comes from today

Baseline before Phase 2: `flutter test` → 889 passed, 78 skipped.

Every module below is in-memory and seeded from `lib/data/mock/*`. The fixed
demo date `kDemoToday` (3 Dec 2026) drives every "today", greeting and
timeline.

| # | Module (screens) | Current source | Real source | Live updates | Notes |
|---|---|---|---|---|---|
| 1 | **Profile & setup** (`features/setup/*`, `profile_screen`, `edit_profile_screen`, settings: language, units, notifications) | `SetupState` defaults (pre-filled demo name, phone, farm, city) | Firestore `users/{uid}` | stream | Photo is held in memory only. Cloud Storage needs the Blaze plan, so a ≤256 px JPEG is stored as a Firestore blob. |
| 2 | **Farms & fields** (`features/farms/*`, dashboard farm switcher, farm picker sheets) | `MockData.farms` | `workspaces/{ws}/farms/{farmId}` (fields embedded) | stream | Setup creates the first farm. "Use my location" fills a **hardcoded sample address**; it becomes real GPS. |
| 3 | **Activities** (`features/activities/*`, dashboard "Today", calendar, crop activities) | `MockData.activities` | `workspaces/{ws}/activities` | stream, date-range query | Status `overdue` is derived from date, not stored. |
| 4 | **Crops & harvests** (`features/crops/*`, add-crop sheet) | `MockData.activeCrops`, `CropsMock.harvests`, `CropsMock.yields` | `workspaces/{ws}/crops`, `/harvests` | stream | Growth-stage templates (`CropsMock.stagesFor`) are agronomic reference text, not user data; they move to `data/catalog`. The "district average" yields have no source and are removed. |
| 5 | **Finance** (`features/finance/*`, dashboard money card) | `MockData.transactions`, `monthly`, `monthlyYear`, `expenseBreakdown`, `FinanceMock.budgets` | `workspaces/{ws}/transactions`, `/budgets` | stream, paginated history | Monthly totals, breakdowns and season summaries are **computed** from transactions, never stored as fixed numbers. |
| 6 | **Reports & analytics** (`features/reports/*`) | `MockData.monthly`, `cropProfits`, `seasons`, `CropsMock.yields` | computed from transactions, crops, harvests | derived | No collection of its own. |
| 7 | **Inventory** (`features/inventory/*`) | `MockData.inventory`, `OpsMock.movements`, `purchases`, `suppliers` | `workspaces/{ws}/inventory`, `/stockMovements`, `/purchases`, `/suppliers` | stream | Stock in/out is a transaction: movement + quantity in one atomic write. |
| 8 | **Workforce** (`features/workforce/*`) | `OpsMock.workers`, `attendanceToday`, `payments` | `workspaces/{ws}/workers`, `/attendance/{yyyy-MM-dd}`, `/laborPayments` | stream | Attendance: one document per day (map workerId → status), so one read per day viewed. |
| 9 | **Equipment** (`features/equipment/*`) | `OpsMock.equipment`, `maintenance` | `workspaces/{ws}/equipment`, `/maintenance` | stream | |
| 10 | **Irrigation** (`weather_screens.dart` irrigation part) | `OpsMock.irrigation`, `soilMoisture`, `waterByMonth` | `workspaces/{ws}/irrigation` | stream | Soil moisture % has **no sensor source**. Show the last-watered date per field (real), or Open-Meteo modelled soil moisture if that API is chosen. |
| 11 | **Weather** (`weather_screens.dart`, dashboard weather card, forecast day pages) | `MockData.weather`, `WeatherMock.daily/hourly/rainfallByMonth` | External weather API at the farm's coordinates | cached 30–60 min | See §3. |
| 12 | **Market prices** (`prices_screens.dart`, dashboard price strip, crop value) | `MarketMock.prices` (generated series), `mandis` | **No free API exists for Pakistani mandi prices** | — | See §3: decision needed. |
| 13 | **Marketplace** (`market_screens.dart`: listings, sellers, buyer requests, my listings, saved) | `MarketMock.products`, `sellers`, `requests` | top-level `listings`, `buyerRequests`, `publicProfiles` | paginated query | Listings are shared between users, so they are the only cross-account data. Listing photos need Storage (Blaze), or listings go without photos. |
| 14 | **Notifications** (`notifications_screen`, bell badge) | `MockData.notifications` | `users/{uid}/notifications` written by the app for real events (low stock, overdue task, wages due) | stream | No push messages without a backend; in-app only at first. |
| 15 | **Team members** (`settings_screens` members, invite) | `AccountMock.members` | `workspaces/{ws}/members/{uid}` + `invites/{email}` | stream | Invites are matched on the invitee's verified email, so no Cloud Function is needed. |
| 16 | **Plans / billing** (`profile/plans`) | `AccountMock.plans`, `currentPlanProvider` | — | — | There is no payment provider. Show the free plan only, or hide the screen, until billing exists. |
| 17 | **Security settings** (biometric, 2FA, login alerts toggles) | `securityProvider` flags | Firebase Auth (MFA needs Identity Platform) | — | Toggles change nothing today. Keep only what is real, such as password change and sign-out everywhere. |
| 18 | **Onboarding visuals** | `MockData.farms`, `monthly` in illustrations | constants inside the illustration | — | Marketing art, not the user's data. Values move into the widget so nothing reads demo data. |
| 19 | **Form reference lists** (countries, provinces, cities, languages, experience, crop catalog, soil/irrigation options, payment methods, categories) | `MockData`, `FinanceMock` | static catalog `lib/data/catalog/` | — | Option lists, not records. They stay bundled. |

Also simulated today and to be removed module by module:

* `await Future.delayed(...)` that pretends a save is happening (farm form,
  other forms, the dashboard pull-to-refresh).
* `kDemoToday` / `MockData.today` → `DateTime.now()`.
* Screens that assume at least one farm or field exists (`farms.first`,
  `fields.first`): activity sheet, inventory stock-out, irrigation log,
  workforce, settings. With real accounts these must handle "no farms yet".

## 2. Firestore design

Shared workspace model: a workspace's id is its owner's uid. Today every user
works only in their own workspace. Members (module 15) are added later without
moving any data.

```
users/{uid}                         profile + preferences (only that user)
users/{uid}/notifications/{id}      in-app notifications (module 14)

workspaces/{wsId}                   wsId == owner uid; name, ownerId, createdAt
workspaces/{wsId}/members/{uid}     role (module 15)
workspaces/{wsId}/farms/{farmId}    farm + embedded fields[] (≤ 200)
workspaces/{wsId}/activities/{id}
workspaces/{wsId}/crops/{id}
workspaces/{wsId}/harvests/{id}
workspaces/{wsId}/transactions/{id}
workspaces/{wsId}/budgets/{category}
workspaces/{wsId}/inventory/{id}
workspaces/{wsId}/stockMovements/{id}
workspaces/{wsId}/purchases/{id}
workspaces/{wsId}/suppliers/{id}
workspaces/{wsId}/workers/{id}
workspaces/{wsId}/attendance/{yyyy-MM-dd}
workspaces/{wsId}/laborPayments/{id}
workspaces/{wsId}/equipment/{id}
workspaces/{wsId}/maintenance/{id}
workspaces/{wsId}/irrigation/{id}
workspaces/{wsId}/priceNotes/{id}   crop prices the user noted (no free mandi API)
workspaces/{wsId}/savedListings/{listingId}   bookmarks (empty document)

listings/{id}                       marketplace: verified users read non-drafts;
                                    only sellerId == author writes
listings/{id}/offers/{uid}          one offer per user; sender + seller only
buyerRequests/{id}                  open ones readable by verified users
buyerRequests/{id}/offers/{uid}     sender + buyer only
feedback/{id}                       create-only (uid, message, createdAt)
```

`publicProfiles` was dropped: a listing carries the seller's display name and
(only if they choose to share it) a phone number, so no profile is exposed.

Conventions: `createdAt`/`updatedAt` are server timestamps; money is an
integer PKR amount; dates are Firestore `Timestamp`s; ids are Firestore
auto-ids (no client-made ids, so no duplicates). Rules validate types, sizes
and ownership: see `firestore.rules`.

Cost controls: one listener per collection a screen needs, kept alive only
while a screen watches it (Riverpod auto-dispose). Fields are embedded in
their farm, so a farm costs one read. Long histories (transactions, movements,
maintenance) page 30 at a time. Offline persistence is Firestore's default
on mobile.

## 3. External APIs

| Need | Candidate | Cost & terms (checked Dec 2026) | Decision (Phase 3) |
|---|---|---|---|
| Weather (current, hourly, 7–16 day, rain, wind, UV, sunrise) | **Open-Meteo**, no key | Free for **non-commercial** use, up to 10k calls/day. Apps with subscriptions or ads count as commercial and need a paid plan. CC BY 4.0, attribution required. | Fine while GrowLedger has no paid plans. If plans are sold, switch to MET Norway (free incl. commercial, CC BY 4.0, needs an identifying User-Agent) or buy an Open-Meteo plan. **Used: Open-Meteo** forecast + archive, no key. Attribution is in About. |
| Reverse geocoding (farm GPS → place name) | Platform geocoder (`geocoding` package) | Free, on-device (Android/iOS) | Used for "Use my location". Web falls back to coordinates. |
| Mandi prices (Pakistan) | Punjab AMIS (PITB), PBS, World Bank RTP | AMIS publishes daily rates on a website with **no documented API**. PBS = PDFs. World Bank RTP = monthly, partly modelled, 5 markets. | No free real-time source. Options: (a) prices the user records from their own sales, (b) monthly World Bank RTP clearly labelled "monthly estimate", (c) hide the module. | **(a)**: a per-user price log (`priceNotes`) plus the user's own harvest sales. No invented prices. |
| Images (profile, listings) | Cloud Storage | Requires the **Blaze** plan since Feb 2026 | Profile photo as a ≤ 140 KB Firestore blob (256 px). Listings use the bundled category photos until Blaze is enabled. |

No secret keys are needed for any API above, so no Cloud Functions are
required at this stage.

## 4. Order of work

1. ✅ Audit (this document)
2. ✅ Firestore structure, security rules, indexes, rules tests (emulator):
   `firestore.rules`, `firestore.indexes.json`, `firestore-tests/` (20 tests).
   Run: `firebase emulators:exec --only firestore --project demo-growledger-rules "npm --prefix firestore-tests test"`
   (needs Java 21+, e.g. Android Studio's `jbr`, on `JAVA_HOME`).
   **Not deployed yet**: `firebase deploy --only firestore:rules,firestore:indexes --project agricultural-app-24479`.
3. ✅ Module 1: profile & setup + farms & fields. Setup writes profile,
   workspace and first farm in one batch; farms/fields stream live with
   loading, empty, error/retry and offline-queued states; real GPS.
   `flutter test` → 918 passed, 78 skipped.
4. ✅ Location after login + weather (Open-Meteo), Phase 3 steps 1–2.
5. ✅ Activities, crops & harvests, finance, reports, inventory, workforce,
   equipment, irrigation, alerts, marketplace and prices on Firestore.
6. ✅ `lib/data/mock` deleted; test fixtures deleted too (tests seed real
   documents through the codecs in `test/support/fake_backend.dart`).

## 5. Current state (Phase 3, 8 Dec 2026)

**Location.** Location is requested right after an explicit sign-in
(`DeviceLocationNotifier.start(freshLogin: true)` opens the gate and the
router shows `/location-access`). It handles each permission state: allowed,
not yet asked, denied, denied forever (opens app settings), and location
services off (opens location settings). "Not now" always continues; the
app never blocks. Reopening the app with a saved session never prompts. The
position is town-level and foreground-only, and is saved to
`users/{uid}.lastLocation` when it moves more than 1 km or is over 12 hours old.

**Weather.** Uses the device position, else the last saved position, else
the selected farm's coordinates. Cached for 30 minutes per place, refreshed
on resume, and manual refresh is limited to once a minute. A failed refresh
keeps the last forecast and shows the error. With no place known, the screen
asks for location instead of showing numbers. Rain history comes from the
archive API and is cached for 12 hours.

**Alerts** (`state/alerts_state.dart`) are derived live from records and
the forecast. Only "read" ids are stored, on the profile.

**Tests.** `flutter analyze`: clean. `flutter test`: 971 passed, 80 skipped
(skips are the opt-in screenshot and live-network suites). Live weather:
`LIVE_WEATHER=1 flutter test test/live/open_meteo_live_test.dart` → 2/2.
Rules on the emulator: 37/37.

**Not deployed.** Rules and indexes go live only after
`firebase deploy --only firestore:rules,firestore:indexes --project agricultural-app-24479`
is run from the account that owns the project.

**Known limits (shown honestly in the UI):**

* Team members and invites: the rules tie a workspace to its owner's uid,
  so sharing needs a later migration.
* No push, SMS or email notifications. Alerts are in-app only.
* The Urdu translation is not done.
* The reminder-time setting is stored but does nothing, because there are
  no scheduled notifications.
* No photo uploads (needs the Blaze plan).
* There is no free live mandi price feed.

## 6. Production audit (9 Dec 2026)

Functional fixes in `lib/`:

* **Delete account** (Profile › Privacy & security, and Account settings):
  re-confirms the user (password, or the Google picker), then
  `AccountDeletion` (`lib/data/firestore/account_deletion.dart`) removes
  `workspaces/{uid}` and every sub-collection, the user's listings and buyer
  requests with the offers on them, offers they sent (collection-group query
  on `fromUid`), their feedback, and finally `users/{uid}`; then the Firebase
  user is deleted. Every step waits for the server, so nothing is queued
  offline. `accountClosingProvider` keeps the router from opening farm setup
  while the profile disappears.
* Offers now store `fromUid` (equal to their id). Deleting a listing or
  request deletes its offers in the same batch (they held other people's
  names and phone numbers and were left orphaned).
* "Export all farm records" (it only showed a fake "we'll email you a link"
  toast) and the Reports export sheet (all three options said "coming") now
  copy real CSV tables / a text summary to the clipboard.
* Measurement units: the choices changed nothing (weight, liquids and
  temperature weren't even saved). The screen now states the fixed units:
  acres, Rs, °C, km/h, mm.
* Setup step 5 and Notification settings no longer offer a reminder time or
  SMS/WhatsApp/email delivery; alerts are in-app only.
* Seasons chart scaled by revenue only: a season without sales drew a
  full-height revenue bar (0/0 → NaN → clamp → 1). Yield per acre skips crops
  with no area instead of dividing by zero.
* Weather requests send coordinates rounded to 2 decimals (~1 km) instead
  of 4 (~11 m).
* In-app privacy/terms summaries rewritten to match what the app does.
* Router: friendly "Page not found" instead of the raw error page.

**Needs deploying** (rules and indexes changed again):
`firebase deploy --only firestore:rules,firestore:indexes --project agricultural-app-24479`.
The live project had no composite indexes at all on 9 Dec, so the
marketplace queries fail in production until this runs. Rules tests: 41/41.
