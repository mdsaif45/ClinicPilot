# ClinicPilot — Capability Roadmap & Engineering Governance

> **Systematic Milestone Execution Matrix for ClinicPilot Practice Operating System**  
> *Translating Clinical Needs into Verifiable, Test-Driven, Offline-First Engineering Deliverables.*

---

## 1. Overview & Roadmap Architecture

The **ClinicPilot Capability Roadmap** outlines the strategic engineering path from local prototype to a hardened, field-tested clinical operating system for solo outpatient practitioners. 

Rather than chasing generic enterprise feature-completeness, every milestone is strictly gated by **clinical utility in a fast-paced OPD**, **100% offline data durability**, and **measurable impact on practice sustainability and growth**.

```
docs/roadmap/
├── README.md   # [You Are Here] Methodology, SemVer strategy, and milestone governance
└── roadmap.md  # Detailed, feature-by-feature capability breakdown across M1 through M6+ and post-v0.9 work
```

---

## 2. Development Methodology: Vertical Slice Architecture

ClinicPilot rejects horizontal layer development (building all database tables first, then all UI screens months later). Features are developed and shipped in **end-to-end Vertical Slices**:

```mermaid
flowchart TD
    subgraph Vertical Slice Lifecycle
        S1[1. Domain Modeling & Drift Schema Migration] --> S2[2. DAO / Repository & Riverpod State Layer]
        S2 --> S3[3. Ergonomic UI Presentation with Design Tokens]
        S3 --> S4[4. Automated Unit, Widget & Migration Tests]
        S4 --> S5[5. Static Analysis Clean & CI Validation]
        S5 --> S6[6. Merge & Milestone Tagging]
    end
```

### Engineering Quality Gates for Every Vertical Slice:
1. **Zero Hardcoded Design Tokens**: All colors, paddings, border radii, and text styles must reference `core/design/tokens.dart` and `AppTheme`. Verified automatically via `test/theme_compliance_test.dart`.
2. **Schema Durability & Migration Test**: Any change to Drift SQLite tables must increment `schemaVersion` and include explicit `onUpgrade` migrations with rollback safety and JSON serialization fallback tests.
3. **Sub-Second Performance Budget**: Critical paths (patient search, case opening, bill creation) must execute in under 200ms with zero frame drops (60 FPS minimum).
4. **Memory Hygiene**: All `TextEditingController`, `FocusNode`, `ScrollController`, and `StreamSubscription` instances must be explicitly disposed.

---

## 3. Versioning Strategy (SemVer) & Release Cadence

ClinicPilot adheres strictly to **Semantic Versioning 2.0.0** (`MAJOR.MINOR.PATCH`):

```
vMAJOR.MINOR.PATCH
 │     │     └── PATCH: Bug fixes, UI hotfixes, and regression patches (e.g. v0.8.9)
 │     └──────── MINOR: New milestone capabilities, schema migrations, and features (e.g. v0.9.0)
 └────────────── MAJOR: Public v1.0 Production Release & API stability (e.g. v1.0.0)
```

| Version Band | Milestone Mapping | Operational Stability | Target Audience |
|---|---|---|---|
| **v0.1.x – v0.4.x** | **M1: Core OPD Engine & Local Database** | Alpha (Prototype) | Internal developer dogfooding |
| **v0.5.x – v0.7.x** | **M2: Multi-Clinic Tenancy & Finances** | Beta (Single Doctor) | Dr. Zaid (Babu Bazar Chamber) |
| **v0.8.x** | **M3, M4 & M6: Case Taking, Inventory, Specialty Engines, Growth Hub & Monetization** | Beta (shipped, current band — `0.8.9+11`) | Closed group of solo homeopaths |
| **v0.9.x** | **M5 completion: backup confidentiality, working Drive OAuth, device verification** | Release Candidate | Multi-clinic practitioners testing cloud backup |
| **v1.0.0+** | **Production Release: real payment gateway, real merchant VPA, R8 hardening, Play Store** | General Availability (GA) | Public Play Store release for independent doctors |

---

## 4. Milestone Status Summary

Below is the executive tracking status of ClinicPilot's core development milestones:

| Milestone | Capability Name | Primary Clinical Value | Status | Target / Version |
|---|---|---|:---:|:---:|
| **M1** | **Core OPD Engine & Local Database** | Instant patient registration, local SQLite persistence, basic cash memo generation. | ✅ **Completed** | `v0.2.0` |
| **M2** | **Multi-Clinic Scoping & Financial Analytics** | Clinic tenancy switcher, expense logging, net profit calculation, daily reconciliation. | ✅ **Completed** | `v0.5.0` – `v0.7.0` |
| **M3** | **18-Section Homeopathic Case Engine** | Structured case authoring across 18 sections, longitudinal case sheet with 13 section filters. | ✅ **Completed** (no repertory engine) | `v0.8.0` |
| **M4** | **Pharmacy Inventory & Dispensing** | Medicine master, potencies, batch expiry, barcode scan, stock depletion on dispense. | ✅ **Completed** (no transaction ledger) | `v0.8.5` |
| **M5** | **Backup Containers & Cloud Connectors** | `.cpbak` container with SHA-256 integrity check, Google Drive / WebDAV / local-folder connectors, Pro-gated periodic backup. | 🔄 **Partial** — container is **not encrypted**; Drive OAuth not implemented | `v0.9.0` (in progress) |
| **M6** | **Specialty Engines, Growth Hub & Monetization** | SOAP notes with vitals/BMI, 32-tooth dental odontogram, growth intelligence, 4-tier subscription with anti-tamper trial. | ✅ **Completed** | `v0.8.x` |
| **Next** | **v1.0 Production Readiness** | Real payment gateway, real merchant VPA, backup confidentiality, working Drive OAuth, R8 hardening, Play Store. | 📋 **Planned** | `v0.9.x` → `v1.0.0` |

### 4.1 Explicit Non-Capabilities (do not document these as built)

Several capabilities have historically been described in this roadmap as shipped or imminent. They are **not implemented**:

| Claimed Capability | Reality |
|---|---|
| Repertory engine, rubric lookup, totality scoring | Not built. "Repertory" is three free-text fields on `CaseTotality` (`repertoryUsed`, `rubricsSelected`, `repertorialResult`). Remedies are a hardcoded ~50-name autocomplete list — there is no materia medica dataset and no 600+ catalog. Backlog only. |
| Zero-knowledge / AES-256 encrypted `.cpbak` backup | Not built. The container is a plain ZIP (no password) holding gzip'd JSON plus media; SHA-256 is an **integrity checksum**, not confidentiality. Anyone with an unzip tool can read a `.cpbak`. Closing this is v0.9.x work. |
| Google Drive sign-in | Connector code is real, but there is **no OAuth flow** — the UI asks for a pasted access token. Not usable by a doctor yet. |
| P2P Wi-Fi sync / CRDT | Not built. Sync is one-way backup upload/download. |
| Thermal (ESC/POS) printing | Not built. Printing is the OS print dialog / PDF only. |
| Inventory transaction ledger | Not built. Dispensing mutates `currentStock` in place with no audit trail. |

**What *is* genuinely encrypted:** the database at rest, via SQLCipher AES-256 with a 32-byte `Random.secure()` key held in `FlutterSecureStorage`; the Android build refuses to open the DB if the linked library is not SQLCipher. List exports (CSV/XLSX) additionally get a ZIP-level password. App lock is PIN/biometric with an inactivity timeout.

---

## 5. Navigating the Detailed Roadmap

For an in-depth breakdown of individual deliverables, acceptance criteria, schema migrations, and UI specifications for each milestone, consult:
👉 [**Comprehensive Capability Roadmap (`docs/roadmap/roadmap.md`)**](./roadmap.md)
