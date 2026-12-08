# ClinicPilot Development Progress & Sprint Tracker

This document is a live tracking ledger of ClinicPilot's implementation status, active milestone, technical debt register, test suite composition, and upcoming delivery sprints.

> **Accuracy policy**: every claim below is verifiable against code in this checkout. If you change behaviour, change this file in the same PR. Claims that cannot be verified from code are marked **unverified** rather than stated as fact.

*Last verified against code: 2026-12-08 (commit `8f1e8b9`).*

---

## Table of Contents
1. [Executive Status Dashboard](#1-executive-status-dashboard)
2. [Module Implementation Status](#2-module-implementation-status)
3. [Active Development: Current Milestone](#3-active-development-current-milestone)
4. [Known Gaps: Documented but Not Built](#4-known-gaps-documented-but-not-built)
5. [Technical Debt & Optimization Register](#5-technical-debt--optimization-register)
6. [Automated Test Suite Composition](#6-automated-test-suite-composition)
7. [Upcoming Sprints & Roadmap Trajectory](#7-upcoming-sprints--roadmap-trajectory)

---

## 1. Executive Status Dashboard

```
┌────────────────────────────────────────────────────────────────────────┐
│                     CLINICPILOT STATUS SNAPSHOT                        │
├──────────────────────────────┬─────────────────────────────────────────┤
│ Version (pubspec.yaml)       │ 0.8.9+11                                │
│ Dart SDK constraint          │ ^3.7.2                                  │
│ Drift Schema Version         │ v18 (17 onUpgrade branches, v2–v18)     │
│ Drift tables registered      │ 15                                      │
│ Automated tests declared     │ 620 cases across 90 files               │
│ Database Engine              │ SQLite via Drift + SQLCipher AES-256    │
│ Platform dirs present        │ android, ios, web, windows              │
│ Platform actually targeted   │ Android (split-ABI APK + Play AAB)      │
│ State Management             │ Riverpod 2.x + GoRouter (21 routes)     │
│ Payment / entitlement        │ Manual UPI deep-link + self-reported UTR│
└──────────────────────────────┴─────────────────────────────────────────┘
```

**Not verified in this checkout**: test pass rate and `flutter analyze` cleanliness. No Flutter SDK is installed on the current machine (`where.exe flutter` finds nothing; `PATH` carries two dead entries). Treat "0 failures / 0 warnings" as a claim to re-establish on a machine with the SDK, not as a known-good state.

---

## 2. Module Implementation Status

Feature slices live in `lib/features/` — **14 directories, 138 Dart files**. Weight is total lines in that slice.

| Feature Module | Delivered Capability | Weight | Source |
|---|---|---:|---|
| **Clinical Case Taking** | 18-section master case record, chief + other complaints, HPI, past/family/developmental history, physical & mental generals, vitals, miasmatic analysis, case totality, diagnosis, prescription, investigations, follow-up, outcome. Plus SOAP notes (with vitals + BMI) and a 32-tooth dental odontogram. | 17,008 | `lib/features/clinical/` |
| **Settings & Subscription** | Doctor profile, theme, local backup/restore with import preview, cloud backup screen, prescription letterhead branding, in-app update check, Pro upgrade + UPI payment sheet. | 7,624 | `lib/features/settings/` |
| **Growth Intelligence** | Revenue/expense/patient trends, multi-clinic benchmarking, disease analytics, referral CRM, camp ROI, Google review pipeline, clinic health score. | 6,290 | `lib/features/growth/` |
| **Patients** | Patient registry and rich profile, anonymous daily footfall counting, follow-up recall worklist with call + WhatsApp actions. | 5,322 | `lib/features/patients/` |
| **Practice Activity** | Hourly rush heatmap, weekly benchmark chart, monthly bubble matrix, goal rings, unified chronological practice journal. | 4,254 | `lib/features/activity/` |
| **Finances** | Unified transaction stream merging cash memos and expenses, monthly statements, payment-method split, per-clinic scoping. | 3,784 | `lib/features/finances/` |
| **Cash Memo & Dispensing** | Receipt builder, dispense medicines against a prescription, GST calculation, memo preview/print. | 2,711 | `lib/features/cashmemo/` |
| **Dashboard** | Day/month rollup of patients and net profit, quick actions, goals, stock alerts, notification centre. | 2,588 | `lib/features/dashboard/` |
| **Medicine Inventory** | Per-clinic medicine stock, barcode-assisted add/lookup, expiry and low-stock tracking. | 2,207 | `lib/features/inventory/` |
| **Onboarding** | First-run setup of doctor credentials, clinics, monthly practice targets, and plan choice. | 1,349 | `lib/features/onboarding/` |
| **Expenses** | Categorized expense logging feeding finances and profit. | 1,160 | `lib/features/expenses/` |
| **Clinics** | CRUD for clinic locations; every other slice scopes off `activeClinicId`. | 737 | `lib/features/clinics/` |
| **Visits** | Visit recording and follow-up scheduling (dialogs only, no screen of its own). | 669 | `lib/features/visits/` |
| **Security** | PIN/biometric app lock, privacy settings page. | 635 | `lib/features/security/` |

### Cross-cutting core modules

| Core Module | Delivered Capability | Source |
|---|---|---|
| **Database & Schema** | Drift ORM, SQLCipher AES-256 at rest, UUID keys, soft deletes (`isDeleted`), 15 tables, migrations v1→v18, 12 indices + 1 unique patient-serial index. | `lib/core/database/` |
| **Design System** | Tokens, palette, breakpoints in `lib/core/design/` (3 files); **42 shared widgets** in `lib/core/widgets/`; theme in `lib/core/theme/`. Zero-raw-color rule enforced by test. | `lib/core/design/`, `lib/core/widgets/` |
| **Cloud Connectors** | `CloudStorageConnector` interface with three implementations: Google Drive (REST v3, `appDataFolder`), WebDAV, local folder sync. | `lib/core/cloud/` |
| **Backup & Export** | `.cpbak` container (ZIP + gzip'd `database.json` + media, SHA-256 verified on restore), CSV/XLSX/PDF list exports, password-protected ZIP for *list exports only*. | `lib/core/services/` |
| **Entitlement** | 4 tiers (free, proTrial, proActive, proExpired), 14-day trial, 24-hour post-trial discount window, monotonic clock, HMAC-signed config, triple-redundant persistence. | `lib/core/entitlement/`, `lib/core/config/` |
| **Prescription PDF** | Branded Rx PDF with clinic letterhead, logo image and doctor signature image (branding images Pro-gated; the prescription itself is never gated). | `lib/core/services/prescription_pdf_service.dart` |

### Security posture — read this before making a claim

| Control | Reality |
|---|---|
| **Database at rest** | **Encrypted.** SQLCipher via `sqlcipher_flutter_libs`, 32-byte `Random.secure()` key in `FlutterSecureStorage`; `native.dart` runs `PRAGMA cipher_version` and refuses to open the DB on Android if the linked library is not SQLCipher. |
| **`.cpbak` backup container** | **NOT encrypted.** `BackupContainerService` writes `isEncrypted: false` (hardcoded, the only write site) and produces a plain ZIP. SHA-256 is an integrity checksum, not confidentiality. No AES-GCM, no PBKDF2, no passphrase — and no `cryptography`/`encrypt`/`pointycastle` dependency exists in `pubspec.yaml`. |
| **List exports (CSV/XLSX)** | Optional ZIP-level password via `ListExportService.encryptToZip`. This is the only password-protected artifact. |
| **App lock** | PIN/biometric with inactivity timeout. |
| **Entitlement** | Honor-system. The HMAC config-signing key ships in the binary (XOR-0x5C obfuscation only), and Pro activation trusts a user-typed UTR with no server verification. |

> **Backup confidentiality is an open gap, not a shipped feature.** Anyone holding a `.cpbak` file can read every patient record in it with a standard unzip tool. This must be fixed, or the claim removed from all user-facing copy, before any public release.

---

## 3. Active Development: Current Milestone

### Shipped since the last revision of this document
- **Professional PDF Rx generator** — `prescription_pdf_service.dart` (680 lines) with letterhead, clinic logo and doctor signature. Previously listed here as "in progress"; it is done.
- **Cloud backup connectors** — Google Drive, WebDAV and folder-sync implementations behind a common interface, with a Pro-gated automatic backup schedule.
- **Subscription & entitlement** — 4 tiers, 14-day trial, UPI payment sheet, anti-tamper config, 24-hour post-trial offer.

### `v0.9.x`: Finish what is half-built
1. **Google Drive OAuth** — the connector is written but *cannot authenticate*. `clientId` is never set by any caller and the token refresh falls back to the literal string `'clinicpilot-mobile'`. There is no `google-services.json` and no `*.apps.googleusercontent.com` string in the repo. The UI currently asks the doctor to paste an access token by hand and ships a "Use Sandbox / Demo Token" button. **Register a real OAuth client and implement the authorization flow.**
2. **Backup confidentiality** — implement real encryption for `.cpbak`, or rename the artifact and strip every encryption claim from docs and UI. See the security table above.
3. **Physical-device verification pass** — three shipped features have test coverage but no device verification: camera barcode scanning, live cloud upload, and letterhead image placement on a printed page.

### `v1.0.0`: Public release blockers
- **No real payment gateway.** `pubspec.yaml` contains no `razorpay`, `in_app_purchase`, `stripe` or Play Billing dependency. Pro is granted locally by `EntitlementService.activateSubscription` after the doctor types a UTR; nothing verifies it. Five promo codes are hardcoded in `kValidPromoCodes` and trivially extractable from the APK.
- **Merchant VPA is a placeholder** — `clinicpilot@icici` in `lib/core/config/app_config.dart:19`. Payments currently go nowhere.
- **R8/ProGuard release minification** untested on hardware (see TD-02).

---

## 4. Known Gaps: Documented but Not Built

These appear in older revisions of the roadmap or architecture docs. None of them exist in code. They are listed here so nobody re-reads a stale promise as a shipped feature.

| Claimed capability | Reality |
|---|---|
| **Repertory / rubric search engine** (FTS5, remedy totality scoring) | Absent. Zero FTS5 usage anywhere in `lib/`. "Repertory" is three free-text `String` fields on `CaseTotality` (`repertoryUsed`, `rubricsSelected`, `repertorialResult`). |
| **600+ remedy master catalog** | Absent. `kCuratedRemedies` is a hardcoded list of ~50 Latin names used for autocomplete. No materia medica data. |
| **ESC/POS thermal printing** (58mm/80mm) | Absent. No `esc_pos_utils`, `blue_thermal_printer` or Bluetooth dependency. Printing is `printing: ^5.12.0` + `pdf: ^3.10.8` — OS print dialog and PDF only. |
| **P2P Wi-Fi sync / CRDT** | Absent. No CRDT, mDNS, NSD or socket code. Sync is one-way backup upload/download to a cloud connector. |
| **AES-GCM encrypted `.cpbak`** | Absent. See the security table in §2. |
| **`InventoryTransactions` ledger** | Absent. Dispensing mutates `Medicines.currentStock` in place via `InventoryController.adjustStock(id, -qty)` — destructive, with no audit trail. |
| **COGS in net profit** | Absent. Zero hits for `cogs`/`costOfGoods` in `lib/`. Dashboard and profit figures do not subtract medicine cost. |
| **Accrued rent in net profit** | Partial and different from spec. Rent proration exists in exactly one place — `clinic_comparison_provider.dart:109` — and prorates by **calendar** days (`monthlyRent * daysInRange / daysInMonth`), not by open-clinic days. Dashboard and profit providers do no rent arithmetic at all. |
| **IGST / inter-state supply** | Absent. `GstCalculator` splits every slab evenly into CGST+SGST with no inter-state branch and no place-of-supply field. |
| **Multi-currency** | Absent. `₹` is hardcoded in `Formatters` (`NumberFormat.currency(symbol: '₹ ', locale: 'en_IN')`) and literally in ~31 places across 27 files. No `currencyCode`/`currencySymbol` setting exists. |
| **HL7 FHIR export** | Absent. Still a TD item, never started. |

---

## 5. Technical Debt & Optimization Register

| Issue Code | Area | Description | Severity | Target |
|---|---|---|:---:|:---:|
| **TD-00** | Security | `.cpbak` is unencrypted while docs and UI imply otherwise. Either implement encryption or remove the claim everywhere. | **High** | v0.9.x |
| **TD-01** | Entitlement | `EntitlementState.isFeatureUnlocked(AppFeature)` ignores its argument — `if (isPro) return true; return false;`. All 7 `AppFeature` values collapse to one boolean, so per-feature tiers are not possible today. | Medium | v1.0.0 |
| **TD-02** | ProGuard / R8 | Formalize plugin keep rules in `proguard-rules.pro` and test release minification on hardware. | Medium | v0.9.2 |
| **TD-03** | Inventory | No `InventoryTransactions` ledger; stock mutation is destructive and unauditable, which also blocks COGS. | Medium | v1.0.0 |
| **TD-04** | Taxonomy | Standardize free-text disease entries via typeahead chips to prevent fragmentation in disease revenue analytics. | Medium | v1.0.0 |
| **TD-05** | Lint strength | `analysis_options.yaml` includes `flutter_lints` with an entirely commented-out `rules:` block. "Zero hints" is a weak signal under this configuration. | Low | v1.0.0 |
| **TD-06** | Trial constants | `defaultTrialDurationDays = 14`, but two doc comments still say 30 days and the legacy `initializeTrialIfNeeded` still calls `startTrial(durationDays: 30)`. | Low | v0.9.x |
| **TD-07** | Binary footprint | Unbundle Google Play Services barcode scanning to shrink the APK for Play Store distribution. | Low | v1.0.0 |
| **TD-08** | Interoperability | Implement an HL7 FHIR (R4) JSON export formatter for hospital referral handoffs. | Low | v1.2.0 |
| **TD-09** | Dead setting | The seeded `db_schema_version` setting (`'2'`) is written once and read by nothing. Remove it or wire it up; do not mistake it for the schema version. | Low | v1.0.0 |

---

## 6. Automated Test Suite Composition

**620 test cases declared across 90 `*_test.dart` files.** Counted from `test(` and `testWidgets(` call sites; the suite was **not executed** in this checkout (no Flutter SDK present), so no pass rate is asserted here.

```
┌────────────────────────────────────────────────────────────────────────┐
│                  TEST SUITE COMPOSITION (declared)                     │
├──────────────────────────────────────┬──────────┬──────────────────────┤
│ Category                             │ Files    │ Cases                │
├──────────────────────────────────────┼──────────┼──────────────────────┤
│ Unit / business logic                │ 35       │ 296                  │
│ Widget & interaction                 │ 46       │ 220                  │
│ Design-system compliance             │  5       │  55                  │
│ Entitlement & feature gating         │  3       │  41                  │
│ Drift schema migration               │  1       │   8                  │
├──────────────────────────────────────┼──────────┼──────────────────────┤
│ TOTAL                                │ 90       │ 620                  │
└──────────────────────────────────────┴──────────┴──────────────────────┘
```

Largest suites: `prescription_dispense` (22), `case_record` (21), `unit_test` (43), `update_service` (22), `dental_chart` (18), `import_service` (18), `barcode_matcher` (16).

Design-system compliance: `components_test.dart` (33), `theme_test.dart` (10), `responsive_layout_test.dart` (6), `premium_ux_test.dart` (5), `theme_compliance_test.dart` (1).

Gating: `entitlement_test.dart` (20), `feature_gating_test.dart` (15), `app_config_test.dart` (6).

Verification commands (require a Flutter SDK on `PATH`):
```powershell
flutter analyze
```
```powershell
flutter test --no-pub
```

> **Migration coverage is thin**: a single file with 8 cases covers 17 `onUpgrade` branches. Raising this is worth a sprint before v1.0.

---

## 7. Upcoming Sprints & Roadmap Trajectory

Dated timelines were removed — every previous date in this file had already elapsed. Sprints are ordered by dependency, not by calendar.

```
Sprint 1  v0.9.x  Fix the half-built
          ├── Real Google OAuth client + authorization flow
          ├── Decide & act on .cpbak encryption (TD-00)
          └── Physical-device pass: barcode, cloud upload, letterhead print

Sprint 2  v1.0.0  Public launch readiness
          ├── Real payment (Play Billing or Razorpay) replacing UTR honor-system
          ├── Real merchant VPA replacing clinicpilot@icici
          ├── R8 / ProGuard release hardening (TD-02)
          └── Play Store listing, signed AAB, onboarding review loop

Sprint 3  v1.1.0  Depth where the data already exists
          ├── InventoryTransactions ledger -> unlocks COGS (TD-03)
          ├── Net profit incl. accrued rent + COGS, consistent across screens
          └── Disease taxonomy normalization (TD-04)

Sprint 4  v1.2.0  Reach
          ├── Multi-currency abstraction (₹ hardcoded in 27 files)
          ├── IGST / place-of-supply for inter-state billing
          └── HL7 FHIR R4 export (TD-08)

Backlog (no sprint, no commitment)
          ├── FTS5 repertory + remedy totality scoring
          ├── ESC/POS thermal printing
          └── P2P Wi-Fi sync
```
