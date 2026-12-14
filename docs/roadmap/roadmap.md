# ClinicPilot — Comprehensive Capability Roadmap

> **Engineering Milestones, Feature Specifications, Schema Evolution & Acceptance Criteria**
> *From Local Clinical Prototype to a Hardened Practice Operating System.*

> **Accuracy policy**: this file distinguishes **shipped** (verifiable in code today) from **planned** (not written yet). A capability is never listed as delivered until it exists in `lib/`. Where an earlier revision of this roadmap promised something that was never built, that is called out explicitly rather than quietly dropped.

*Last verified against code: 2026-12-08 (commit `8f1e8b9`, pubspec `0.8.9+11`, Drift schema v18).*

---

## Roadmap Architecture & Overview

Milestones are ordered by dependency, not by date. Dated gantt timelines were removed from this document: every date in the previous revision had already elapsed while the milestone statuses they described were wrong in both directions (M2 marked "in progress" was delivered; M3 and M4 marked "planned" were shipped).

```
SHIPPED ───────────────────────────────────────────────────────┐
  M1  Core OPD engine & local database            v0.1 – v0.4  │
  M2  Multi-clinic tenancy & finances             v0.5 – v0.7  │
  M3  Structured case taking (18 sections)        v0.8         │  no repertory engine
  M4  Pharmacy inventory & dispensing             v0.8.5       │  no transaction ledger
  M5a Backup containers & cloud connectors        v0.9         │  not encrypted, OAuth incomplete
  M6a Specialty engines, growth hub, monetization v0.8.9       │
                                                               │
IN FLIGHT ─────────────────────────────────────────────────────┤
  M5b Backup confidentiality + real Google OAuth  v0.9.x       │
  M7  Public launch readiness (real payments)     v1.0.0       │
                                                               │
NOT STARTED ───────────────────────────────────────────────────┤
  M8  Inventory ledger & true COGS                v1.1.0       │
  M9  Multi-currency, IGST, FHIR                  v1.2.0       │
  B   Backlog: repertory, thermal print, P2P sync  —           │
───────────────────────────────────────────────────────────────┘
```

---

## Milestone 1 (M1): Core OPD Engine & Local Database
**Status**: ✅ Shipped (`v0.1.0` – `v0.4.0`)
**Core Objective**: A crash-proof, 100% offline local-first database and fast patient registry for single-clinic outpatient operations.

### 1.1 Clinical Context
Solo practitioners entering an evening clinic cannot tolerate slow cloud sync or complex hospital menus. M1 delivered fast patient search, simple profile creation, visit logging and basic cash billing so the doctor could discard paper intake notebooks.

### 1.2 Delivered
- **Drift SQLite persistence** — offline-first SQLite via Drift ORM with compile-time query verification. Core tables: `patients`, `visits`, `cash_memos`, `expenses`, `settings`, `clinics`.
- **Patient management** — indexed search on name, phone and area; demographics capture (name, age, sex, area, phone, WhatsApp preference); per-clinic unique serial numbers (`idx_patients_clinic_serial`).
- **Visit logging** — date, complaint, notes, next follow-up date.
- **Cash memo generator** — consultation and medicine charges, payment method, PDF receipt via `pdf` + `printing`.
- **Design tokens** — `lib/core/design/tokens.dart`, `app_palette.dart`, `breakpoints.dart`; zero-raw-color rule enforced by `test/theme_compliance_test.dart`.

### 1.3 Schema (`schemaVersion 1 – 5`)
- v1 baseline; v2 is the large consolidation migration (creates `visits` and `settings`, adds ~30 columns across `clinics`/`patients`/`cash_memos`/`expenses`, renames `patients.clinic_id`→`primary_clinic_id` and `patients.disease`→`primary_disease`, backfills a migration visit per patient, seeds two clinics, creates 12 indices).
- v3 `patients.review_asked_at`, `review_given` · v4 `cash_memos.memo_date` · v5 `patients.serial_no` + unique clinic-serial index.

### 1.4 Acceptance Criteria
- [x] App operates with no network when the device is in airplane mode.
- [x] Patient search is indexed (`idx_patients_phone`, clinic-serial unique index).
- [x] Zero hardcoded colors outside design tokens — enforced by test.
- [ ] **Unverified**: the "< 150ms across 2,000 records" latency claim from the previous revision has no benchmark in the repo. Either add one or drop the number.

---

## Milestone 2 (M2): Multi-Clinic Scoping & Financial Analytics
**Status**: ✅ Shipped (`v0.5.0` – `v0.7.0`) — *previously mislabelled "in progress"*
**Core Objective**: Multi-clinic tenancy, location-specific expense tracking, and per-clinic financial comparison.

### 2.1 Clinical Context
Doctors rotate across two or three evening clinics on alternate days at very different rents. Software that aggregates all finances into one bucket hides whether a branch clinic is profitable. M2 isolates transactions by location.

### 2.2 Delivered
- **Multi-clinic tenancy** — clinic selector with per-clinic colour identification; patients, visits, memos, expenses and inventory scoped by `activeClinicId`. Clinic CRUD in `lib/features/clinics/`.
- **Expense tracker** — categorized expense logging with payment mode, feeding finances and profit (`lib/features/expenses/`).
- **Comparative analytics** — side-by-side clinic performance, footfall composition (new vs returning), clinic health score (`lib/features/growth/`).
- **Unified finances view** — cash memos and expenses merged into one transaction stream with monthly statements and payment-method split (`lib/features/finances/`).

### 2.3 Schema (`schemaVersion 6 – 13`)
`review_requests` (v6), `footfalls` (v7), `camps` (v8), `patient_case_records` (v9), `complaints` (v10), `prescriptions` (v11), `investigations` (v12), `referral_contacts` (v13).

### 2.4 Acceptance Criteria
- [x] Switching the active clinic updates dashboard metrics and rosters without restart.
- [x] Date-filtered CSV/XLSX export of collections and expenses.
- [x] Migration tests verify pre-existing single-clinic memos assign to a primary clinic without data loss.
- [ ] **Not implemented — spec unmet.** The previous revision specified
      `Net Profit = Gross − (Operating Expenses + Daily Accrued Rent + Medicine COGS)`.
      In code: COGS does not exist anywhere (`grep -i cogs lib/` → zero hits), and rent proration exists in exactly one provider (`clinic_comparison_provider.dart:109`) using **calendar** days (`monthlyRent × daysInRange / daysInMonth`), not `monthlyRent / openDaysCount`. Dashboard and profit providers do no rent arithmetic at all. See M8.

---

## Milestone 3 (M3): Structured Clinical Case Taking
**Status**: ✅ Shipped (`v0.8.0`) — **without the repertory engine**
**Core Objective**: A rapid, structured case interrogation engine for classical homeopathic practice.

### 3.1 Clinical Context
Homeopathic case taking requires evaluating mental temperament, thermal reactions, physical generals and miasmatic background. Generic clinic apps provide only a free-text notes box, forcing doctors back to paper diaries.

### 3.2 Delivered — 18 authoring sections
`master_case_taking_screen.dart` defines exactly 18 sections (`_sectionTitles`, lines 152–170):

1. Identification · 2. Chief Complaints · 3. Other Complaints · 4. History of Present Illness · 5. Past History · 6. Family History · 7. Developmental · 8. Physical Generals · 9. Mental General · 10. Vitals & Exam · 11. Miasmatic Analysis · 12. Case Totality · 13. Diagnosis · 14. Prescription · 15. Investigations · 16. Follow-Up · 17. Outcome · 18. Documentation

> **Section-count history**: older docs said "16-section" and "17-section". Both were wrong. The authoring screen has **18**; the read-only `clinical_case_sheet_screen.dart` exposes a 13-section filter list plus "All".

Also delivered: multi-complaint relational progression with baseline vs follow-up severity, prescription log, investigation log with abnormal-range flags, media attachments with pan/zoom, and a printable branded Rx PDF.

### 3.3 Not delivered — repertory engine
The previous revision promised "offline FTS5 search across standardized homeopathic rubrics" with "automatic remedy totality grading". **None of it exists.**
- Zero FTS5 usage or virtual tables anywhere in `lib/`.
- "Repertory" is three free-text `String` fields on `CaseTotality`: `repertoryUsed`, `rubricsSelected`, `repertorialResult`, bound to plain text controllers.
- Remedies are `kCuratedRemedies`, a hardcoded list of ~50 Latin names for autocomplete. There is no materia medica dataset.

This is the single largest gap between the promised product and the shipped one. It is in the Backlog below, unscheduled.

### 3.4 Schema (`schemaVersion 14 – 15`)
v14 `patients.email`. v15 adds longitudinal fields: `complaints.complaint_date/is_baseline/before_images/after_images`, `prescriptions.prescription_date/is_baseline`, `investigations.test_date/is_baseline/report_attachments`.

### 3.5 Acceptance Criteria
- [x] Chronic case sheet supports saving partial sections without mandatory-field errors.
- [x] Case sheets render to a printable PDF with doctor letterhead.
- [ ] ~~Repertory search returns matching rubrics in < 100ms~~ — **no repertory search exists**.

---

## Milestone 4 (M4): Pharmacy Inventory & Dispensing
**Status**: ✅ Shipped (`v0.8.5`) — **without a transaction ledger**
**Core Objective**: Track chamber medicine stock, deduct on dispensing, alert on low inventory.

### 4.1 Clinical Context
Unlike allopathic doctors who write external prescriptions, solo homeopaths dispense remedies directly from chamber shelves. Stockouts stall consultations; expired tinctures waste capital.

### 4.2 Delivered
- **Per-clinic medicine stock** — `medicines` table, multi-potency entries, cost/retail price, expiry, reorder level, clinic scoping (`lib/features/inventory/`).
- **Dispensing from the memo** — `dispense_medicine_picker_sheet.dart` and `prescription_dispense_review_sheet.dart`; `prescription_dispense_matcher.dart` explains why a prescribed remedy cannot be dispensed from stock.
- **Expiry alerts** — amber batch-expiry warnings in the dispense picker.
- **Barcode scanning** — `mobile_scanner: ^7.4.0`, gated to Android/iOS/macOS/web by `barcode_matcher.dart`; **Windows falls back to manual keyboard entry** (no camera implementation). A USB wedge scanner works today — `BarcodeMatcher.normalize` strips the trailing carriage return.
- **GST** — `GstCalculator` with a 12% default slab.

### 4.3 Not delivered — ledger and catalog
- **No `InventoryTransactions` table.** The previous revision specified one. In code, dispensing calls `InventoryController.adjustStock(id, -qty)` and mutates `Medicines.currentStock` in place: destructive, no audit trail, and therefore no data source for COGS. See M8.
- **No 600+ remedy catalog.** The shipped `kCuratedRemedies` list is ~50 names in a 183-line file.
- **No label/sticker printing.** ESC/POS is absent entirely — see Backlog.

### 4.4 Schema (`schemaVersion 16 – 18`)
v16 creates `medicines`. v17 adds GST (`clinics.gstin`, `clinics.default_gst_rate`, `medicines.gst_rate`, `cash_memos.cgst_amount/sgst_amount/gstin`). v18 adds `medicines.barcode`.

### 4.5 Acceptance Criteria
- [x] Prescribing a remedy decrements stock without leaving the clinical encounter.
- [x] Low-stock and expiry surfacing in the dashboard inventory card and dispense picker.
- [ ] ~~Daily closing report reflects accurate COGS~~ — **no COGS source exists** (no ledger, no cost capture at dispense time).

---

## Milestone 5 (M5): Backup Containers & Cloud Connectors
**Status**: 🔄 Half shipped (`v0.9.0`) — containers and connectors exist; **confidentiality and OAuth do not**
**Core Objective**: Zero-server-cost backup and disaster recovery into storage the doctor owns.

### 5.1 Clinical Context
Doctors fear losing their phone and with it years of clinical history. Storing patient data on third-party servers introduces recurring cost and confidentiality exposure under India's DPDP Act. The design goal is backup into the doctor's own storage with no vendor-hosted PHI.

### 5.2 Delivered (M5a)
- **`.cpbak` container** — full SQLite export (gzip'd `database.json`) plus media attachments, packed with `ZipEncoder`, carrying a manifest and a SHA-256 checksum that is recomputed and verified before restore (`backup_container_service.dart:310`).
- **Three cloud connectors behind one interface** — `CloudStorageConnector` with Google Drive (REST v3, `appDataFolder` scope), WebDAV, and local folder sync.
- **Scheduled backup** — `PeriodicBackupRunner` with daily/weekly schedules; the automatic cloud schedule is Pro-gated.
- **Password-protected list exports** — `ListExportService.encryptToZip` applies a ZIP password to CSV/XLSX exports. This is the only password-protected artifact in the app.
- **Database encryption at rest** — SQLCipher AES-256 with a 32-byte `Random.secure()` key in `FlutterSecureStorage`; `native.dart` refuses to open the DB on Android if the linked library is not SQLCipher. This is the strongest security property the app actually has.

### 5.3 ⚠️ Correction: `.cpbak` is NOT encrypted
The previous revision of this document claimed a "Zero-Knowledge Encrypted Backup Container" using "hardware-accelerated AES-GCM 256-bit encryption salted with the doctor's master passphrase" via the `cryptography` Dart package. **Every part of that claim is false in the current codebase:**

| Claim | Reality | Evidence |
|---|---|---|
| AES-GCM 256 encryption | Plain ZIP, no cipher | `backup_container_service.dart:222` `ZipEncoder()` with no password |
| Salted with master passphrase | No passphrase anywhere in the service | no `password`/`pbkdf`/`aes` symbol in the file |
| `cryptography` package | Not a dependency | `pubspec.yaml` crypto-adjacent deps are only `crypto: ^3.0.7`, `sqlcipher_flutter_libs: ^0.6.8`, `archive: ^3.6.1` |
| Container marked encrypted | Hardcoded false | `backup_container_service.dart:188` `isEncrypted: false` — the only write site |

SHA-256 provides **integrity**, not confidentiality. A `.cpbak` file can be opened by anyone with an unzip tool, and it contains the full patient database in cleartext JSON.

### 5.4 ⚠️ Correction: Google Drive cannot authenticate
The connector is written and the REST calls are correct, but there is no usable OAuth client:
- `clientId` is a nullable field no caller ever sets; token refresh falls back to the literal string `'clinicpilot-mobile'` (`google_drive_connector.dart:102`).
- No `google-services.json`; no `*.apps.googleusercontent.com` string anywhere in the repo.
- There is no authorization flow. The UI asks the doctor to paste an access token into a text field, and ships a **"Use Sandbox / Demo Token"** button that writes fake tokens (`cloud_backup_screen.dart:988-997`).

### 5.5 Remaining work (M5b) — `v0.9.x`
- [ ] **Decide and act on backup confidentiality.** Either implement real encryption (AES-GCM + PBKDF2 over a doctor passphrase, honouring the existing `isEncrypted` manifest flag) or remove every encryption claim from docs and UI. Shipping the current claim to users is not an option.
- [ ] **Register a real Google OAuth client** and implement the authorization flow; remove the demo-token button.
- [ ] **Device verification** of live upload and download against Drive and a WebDAV server.
- [ ] Restore-on-new-device recovers all patients, clinics, cases and financial records.

### 5.6 Not delivered — P2P sync
Local peer-to-peer Wi-Fi sync with CRDT or timestamped revision resolution does not exist. No CRDT, mDNS, NSD or socket code is present. Sync is strictly one-way backup upload/download. See Backlog.

---

## Milestone 6 (M6): Specialty Engines, Growth Intelligence & Monetization
**Status**: ✅ Shipped (`v0.8.9`) — *previously listed as "future v1.0+"*
**Core Objective**: Broaden beyond homeopathy and build the growth and revenue surfaces.

### 6.1 Delivered
- **Modular specialty switcher** — practice specialty setting tailors clinical navigation.
  - *Homeopathy*: the 18-section master case record.
  - *General practice*: **SOAP notes** with vital signs and BMI (`soap_note_screen.dart`, `soap_note_model.dart`), toggleable per doctor preference.
  - *Dental*: **interactive 32-tooth odontogram** with per-tooth condition sheet (`dental_chart_screen.dart`, `odontogram_chart_widget.dart`).
- **Practice Growth Hub** — camp ROI attribution (30/90 day), chemist & referral partner CRM, referral source distribution, disease analytics, multi-clinic benchmarking, Google review pipeline (Not Asked → Link Sent → Review Added), clinic health score.
- **Practice activity analytics** — hourly rush heatmap, weekly benchmark chart, monthly bubble matrix, goal rings, unified practice journal.
- **Monetization** — 4 tiers (`free`, `proTrial`, `proActive`, `proExpired`), **14-day** trial, ₹1,999 annual / ₹1,499 post-trial-offer annual (24-hour window) / ₹199 monthly, UPI deep-link payment sheet, 5 promo codes, anti-tamper config and monotonic trial clock.

> The previous revision described monetization as a future "₹199/month micro-tier". It shipped, and the price list is larger than that line implied.

### 6.2 Entitlement caveat
`EntitlementState.isFeatureUnlocked(AppFeature)` **ignores its argument** — `if (isPro) return true; return false;`. All 7 `AppFeature` values collapse to a single Pro boolean. Per-feature tiering is not possible until this is changed; do not document tiers that the code cannot enforce.

### 6.3 Gating philosophy (in force)
**Clinical output is never blocked.** A free or expired practice keeps unlimited patients, visits, case sheets, prescriptions, cash memos, CSV export, PDF prescriptions and manual backups. Only convenience and intelligence features soft-lock to an upgrade prompt. A lapsed subscription must never strand data the doctor already entered.

---

## Milestone 7 (M7): Public Launch Readiness
**Status**: 🔜 Next (`v1.0.0`)

- [ ] **Real payment gateway.** No `razorpay`, `in_app_purchase`, `stripe` or Play Billing dependency exists. Pro is granted by `EntitlementService.activateSubscription` after the doctor types a UTR that nothing verifies; a blank UTR is substituted with `UPI-<timestamp>`. Promo codes are hardcoded in `kValidPromoCodes` and extractable from the APK. Acceptable for a private beta, not for charging anyone.
- [ ] **Real merchant VPA.** `clinicpilot@icici` (`app_config.dart:19`) is a placeholder; payments go nowhere.
- [ ] **R8 / ProGuard** keep rules formalized and release minification verified on hardware.
- [ ] **Physical-device pass** on barcode scanning, cloud upload and letterhead print.
- [ ] Signed AAB, Play Store listing, onboarding review loop.

---

## Milestone 8 (M8): Inventory Ledger & True Profitability
**Status**: 📋 Planned (`v1.1.0`)

- [ ] `InventoryTransactions` table — `id`, `medicineId`, `clinicId`, `type` (Purchase / Dispensed / Wastage / Adjustment), `quantity`, `unitCost`, `referenceId`, `timestamp`. Replaces destructive in-place stock mutation and creates the audit trail.
- [ ] COGS derived from the ledger at dispense-time cost.
- [ ] One consistent net-profit formula across dashboard, profit summary and clinic comparison, including accrued rent and COGS. Decide and document whether rent prorates by calendar days or open-clinic days — today only the comparison screen prorates, and it uses calendar days.
- [ ] Disease taxonomy normalization via typeahead chips.

---

## Milestone 9 (M9): Reach & Interoperability
**Status**: 📋 Planned (`v1.2.0`)

- [ ] **Multi-currency** — abstract the hardcoded `₹` into a settings-backed currency provider. Today `Formatters` pins `NumberFormat.currency(symbol: '₹ ', locale: 'en_IN')` and the literal `₹` appears in ~31 places across 27 files. `GstCalculator` is India-specific and needs an equivalent abstraction or a disable switch outside India.
- [ ] **IGST / place of supply** — the tax engine assumes intra-state supply and always splits 50/50 CGST/SGST. Out-of-state billing needs a single IGST line.
- [ ] **HL7 FHIR (R4) JSON export** for hospital referral handoffs.
- [ ] **Desktop optimization** — `windows/` exists; `macos/` and `linux/` do not. Keyboard-first shortcuts for chamber data entry.

---

## Backlog (unscheduled, no commitment)

| Capability | Why it is here |
|---|---|
| **FTS5 repertory & remedy totality scoring** | Promised across several doc generations, never started. Needs a licensed or public-domain rubric dataset before any code is worth writing. |
| **ESC/POS thermal printing (58mm / 80mm)** | No dependency, no code. Current printing is the OS print dialog via `printing` + `pdf`, which covers A4/A5 but not receipt or label printers. |
| **P2P Wi-Fi sync (CRDT)** | No code. Meaningful only after backup confidentiality and conflict semantics are settled. |
| **600+ remedy materia medica catalog** | Depends on the same dataset question as the repertory engine. |

---

## Roadmap Capability Matrix

Legend: ✅ shipped · 🔄 partial · ❌ not built

| Feature Area | M1 | M2 | M3 | M4 | M5 | M6 | M7+ |
|---|:---:|:---:|:---:|:---:|:---:|:---:|:---:|
| **Offline SQLite (Drift)** | ✅ core | ✅ tenancy | ✅ case JSON | ✅ stock | ✅ SQLCipher at rest | ✅ | — |
| **Patient management** | ✅ search | ✅ clinic-scoped | ✅ case link | ✅ Rx history | ✅ export | ✅ | — |
| **Finances & billing** | ✅ basic memo | ✅ per-clinic P&L | — | ✅ GST + dispense | — | ✅ analytics | 🔄 COGS/rent (M8) |
| **Case taking** | basic text | simple visits | ✅ 18 sections | Rx linkage | — | ✅ SOAP + dental | — |
| **Repertory & posology** | ❌ | ❌ | ❌ **not built** | stock check | ❌ | ❌ | ❌ backlog |
| **Inventory & pharmacy** | ❌ | ❌ | ❌ | ✅ + barcode | — | ✅ | 🔄 ledger (M8) |
| **Backup / cloud** | ❌ | manual CSV | ❌ | ❌ | 🔄 **unencrypted**, OAuth incomplete | ✅ Pro-gated schedule | 🔄 M5b |
| **Growth intelligence** | ❌ | basic counts | ❌ | ❌ | ❌ | ✅ full suite | — |
| **Monetization** | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ tiers + UPI | 🔄 real payments (M7) |
| **Thermal print / P2P** | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ | ❌ backlog |
