# 12 — Terra Crest Redesign

Date: 26 November 2026

## Source

Two user-supplied mockups (desktop + mobile) for the resident home. They define the target visual language for every role dashboard and service page.

## Visual language

- **Background:** warm cream `#F6F3ED`; surfaces `#FDFBF7`, muted tiles `#F1EDE4`, pale sage `#E9F0E5`.
- **Primary:** deep forest green `#1F5C3A`; ink `#1E2A22`; muted `#7C857A`; amber `#B8873B`; danger `#B44A3E`.
- **Type:** serif (Georgia) for display headings and large amounts; sans-serif for labels and body. Small uppercase labels with wide letter spacing.
- **Shape:** 18px cards, 14px tiles, 12px buttons, soft borders `#E6E0D4`, no shadows.

## Shared implementation

- `client/lib/core/design/terra_theme.dart` — `TerraTheme.light()`, `TerraColors`, `TerraCard`, `TerraBadge`, `TerraLabel`, `TerraSectionTitle`, `TerraMetric`, `TerraEmpty`, `TerraQuickServicesGrid`.
- `client/lib/core/design/terra_shell.dart` — `TerraTopBar`, `TerraStatus`, `TerraWalletCard`, `TerraWalletAction`, `TerraServiceTile`.
- `client/lib/core/design/service_page_scaffold.dart` — light Terra shell for all service pages.

## Resident home

Matches the mockups: top status bar, profile greeting card, deep-green wallet card with Add Money / Pay Bills / History, 12-tile Quick Services grid, Outstanding Payments with Pay Now, and the right-hand Terminal Gateway Login, Housing Archetype Telemetry and Multi-Gen Kinship Status cards. Mobile uses a Home / Access / Services / Kinship bottom bar.

## Rebranding

The live demo estate is now **Terra Crest** (Emerald Living Sanctuary, Cluster Alpha-A); primary resident **Dr. Funke Adeyemi**, property **A-104 / Villa Lotus 12**, wallet **₦125,000.00** in a GTBank escrow account. Applied by `npm run seed:terra-crest -- --confirm-terra-crest --allow-remote-demo-seed`.

## Estate Chairman role

An `ESTATE_CHAIRMAN` role was added as the distinct payout approver. The chairman account is `chairman@testlancon.com` / `lancon123`; the previous demo approver account is now an estate administrator so initiation and approval are held by different people. Only `ESTATE_CHAIRMAN` can decide a payout. The single sign-in page routes this role to `/admin/`.

## Demo-data policy

Per the user's decision: keep the simulated funding/payment flows working, but remove demo-only wording from the UI. No "DEMO MODE" badges, no `DEMO-…` voucher text, no "demo service" suffixes. Paystack activation remains the final step and is unchanged.

## Stitch design-library screens (2026-11-29 batch)

The expanded library at `stitch_real_estate_fintech_app/` was used as a UI guide for the following screens. Every figure and record is read from the live API; where the Stitch mockup showed a fabricated value (telemetry percentages, meter tokens, facility prices, QR tickets) the implementation either uses the real field or omits the claim rather than presenting invented data as fact.

| Stitch design | Implemented screen | Route / location | Live data source |
|---|---|---|---|
| `gate_01_turnstile_terminal_qr_pin_scan` | `terra_gate_terminal_page.dart` | `/security/` | gates, visitors, check-in, incidents, patrol log |
| `customer_dashboard_terra_crest_resident_profile` | `terra_resident_page.dart` | `/web/` | wallets, invoices, household, visitor passes |
| `sign_in_auth_gateway` | `login.html` | `/login/` | auth + role-based destination routing |
| `estate_overview_operations_command` | `terra_operations_command_page.dart` | Manager → Operations command | dashboard, treasury, reports, access requests, tenancies, rent schedule, maintenance, gate events |
| `estate_treasury_sub_ledgers_overview` | `terra_treasury_page.dart` | Manager → Treasury | treasury summary, six history feeds, expense positions |
| `bank_reconciliation_settlement_audits` | `terra_reconciliation_page.dart` | Manager → Reconciliation | wallet statement, settlement records, exceptions, audit log |
| `landlord_portfolio_overview_yield` | `terra_yield_page.dart` | Landlord → Yield & portfolio | portfolio, rent summary, rent schedule, maintenance |
| `generate_new_visitor_pass_incoming_guest` | `terra_visitor_pass_page.dart` | Resident Community Essentials → Visitor Pass | visitor properties, gates, pass issuance (credential shown once) |
| `estate_services_utility_vending` | `terra_utility_vending_page.dart` | Resident Community Essentials → Power Vending | estate services, orders, wallet balance |
| `facility_bookings_services` | `terra_facility_booking_page.dart` | Resident Community Essentials → Facility Booking | facilities, availability slots, booking requests |
| `resident_kyc_identity_verification` | `terra_identity_verification_page.dart` | Resident Services → Identity verification | identity verification submissions and history |
| `estate_onboarding_applications_approval_console` | `terra_approval_console_page.dart` | Platform → Approval console | application dossiers, documents, review decisions |
| `estate_registration_onboarding_wizard` | `terra_estate_onboarding_wizard.dart` | `/onboarding/` | application draft, document vault, submission |

### Notes on deliberate deviations

- **Utility vending** has no STS/meter endpoint in the backend. The screen records an estate service request and shows the returned fulfilment reference; it never displays a fabricated token or claims a meter was credited.
- **Facility bookings** show real capacity, duration, approval mode, policy version and available slots. No price breakdown is shown because facilities carry no price.
- **Treasury sub-ledgers** are logical views over the single estate ledger (collections, outstanding, settlements, exceptions), not invented ring-fenced bank accounts.
- **Reconciliation** compares the internal wallet statement with recorded settlement entries and the exception queue. No "zero drift" or certification claim is made.
- **Login** no longer carries unverifiable certification wording; it identifies the workspace instead.
- Utility and service orders may be fulfilled locally by the estate provider. They are presented as recorded requests with a reference, not as confirmed bank payments.

## Role model change (2026-11-30)

LANCON is operated centrally by us as the platform super admin. There is no longer a separate estate administrator role in the product:

- **Platform super admin** (`sa@testlancon.com`) oversees the whole platform from `/platform/`: estate applications, approvals, the estate directory, platform staff and balances. It does not switch between estates from inside `/admin/`. Estate-scoped API endpoints still accept platform super admins without a membership (shared helper `backend/src/platform-access/platform-access.ts`) so it can oversee any estate when needed. It holds all management and payout powers, with the two-person payout rule still enforced — a super admin cannot approve a payout they initiated.
- **Each approved estate has its own login**: the applicant's account. On approval the applicant receives `ESTATE_CHAIRMAN` for that estate and signs in at `/login/` to reach `/admin/`, where the rail and drawer only show their own estate's operations. There is no estate switcher. `chairman@testlancon.com` is the chairman for the seeded Terra Crest estate.
- Existing `ESTATE_ADMINISTRATOR` memberships were converted to `ESTATE_CHAIRMAN` on the hosted database with `npm run migrate:admin-to-chairman -- --confirm-admin-to-chairman --allow-remote-demo-seed` (2 converted, 0 remaining).
- On super-admin approval of a new estate application, the applicant automatically receives `ESTATE_CHAIRMAN` for that estate; the super admin may override the assignee with an explicit choice. Only the platform super admin can approve an estate.

Login routing: platform super admin → `/platform/`. Everyone else enters under their estate: `/estate/<slug>/` — for example `/estate/terra-crest/`. The serverless function `api/estate-route.js` reads the session cookie, resolves the actor's role for that estate from the API, and serves the matching bundle (chairman → admin, security → security, landlord → landlord-live, resident → web). It works immediately for a newly approved estate; no per-estate static build or redeploy is needed. The old role URLs (`/web/`, `/admin/`, `/security/`, `/landlord-live/`) still load the bundles directly. Estate administrator is no longer routed anywhere.

## Platform fee and customer support (2026-11-30)

- A configurable **2% platform fee** is deducted from resident payments (rent, levies/wallet invoice payments, rent schedules, wallet funding and wallet-funded service orders) and credited to `PLATFORM_REVENUE:NGN` via platform-level ledger journals (`estateId = null`). Estates/landlords receive the net; residents pay the stated amount. The rate is stored in `platform_settings` and editable at **Platform → Balances → Change fee rate**. Super-admin overview now shows `platformRevenue`.
- **Platform → Customers** lists residents/landlords across all estates with estate filter and search. Opening a customer shows a full dossier: estates/roles, properties, tenancies, ownership, household, wallets and transactions, invoices/receipts, rent payments, service orders, visitor passes, maintenance, KYC and notifications. Super admins can edit the customer's name, **login email** and phone; every edit is audited.

## Login and theming (2026-11-30)

- `/login/` now uses the supplied family photo as a **full-page background** with a soft overlay and a light/dark toggle in the corner. The mode is saved in `localStorage` as `lancon_theme_mode`.
- Estate chairmen and staff sign in with the **estate shortform** (e.g. `TERRA-CREST`) and their existing password; residents and landlords keep email login. Shortforms are generated from the estate name at approval and stored in `Estate.loginShortform`; existing estates were backfilled with `npm run seed:estate-shortforms`.
- All main Flutter apps have a **light/dark toggle in the top bar** (resident, chairman, security, landlord, platform, onboarding). `ThemeAwareApp` applies the saved preference at the root; local light-theme overrides were removed and Scaffold backgrounds now follow the active color scheme. `TerraTheme.dark()` provides the deep green-black palette.

### Navigation additions

- Manager rail/drawer: **Operations command**, **Treasury**, **Reconciliation** (in addition to the existing sections).
- Landlord rail/drawer: **Yield & portfolio**.
- Resident Community Essentials: Visitor Pass, Power Vending, Facility Booking, Maintenance. Services tab now includes **Identity verification**.
- Platform rail: **Approval console** alongside Applications, Estates, Plans, Platform team and Balances.

