# ClinicPilot — Architecture Documentation Hub

Welcome to the technical architecture documentation for **ClinicPilot**, an enterprise-grade, offline-first clinical practice management and electronic medical records (EMR) system tailored for homeopathic physicians, polyclinics, and healthcare practitioners.

---

## 1. Documentation Index

The architecture of ClinicPilot is documented across four deep-dive technical specifications:

| Document | Focus & Scope | Key Topics |
| :--- | :--- | :--- |
| [**Architecture Overview**](./architecture-overview.md) | High-level system architecture, tiers, and data flows | Layered architecture, Riverpod 2.x reactive state, GoRouter navigation, storage tiering (SQLCipher + Drift + Hive), adaptive UI. |
| [**Data Model & Relational Schema**](./data-model.md) | Database tables, indexing, migrations, and storage layout | 15 Drift tables (Schema v18), multi-clinic tenancy, financial models, inventory stock tables, index design, dynamic JSON case storage, versioned migrations (v2..v18). |
| [**Clinical Case Engine**](./clinical-case-engine.md) | 18-section homeopathic case taking workflow | Chief/other complaints, mental & physical generals, miasmatic analysis, case totality (free-text repertory fields), prescription, investigations, follow-up and outcome. No repertory engine or rubric database is built. |
| [**Quality Gates & Testing Strategy**](./quality-gates.md) | Quality enforcement, static analysis, and build verification | Zero-hardcoded colors rule, AST theme compliance test, Drift schema migration tests, serialization resilience, CI/CD release criteria. |

---

## 2. Core Architectural Philosophy

ClinicPilot's software architecture is governed by four non-negotiable architectural tenets designed to solve the harsh operating realities of solo medical practitioners and small clinics in emerging markets and high-pressure clinical environments:

```mermaid
graph TD
    subgraph Core Architectural Pillars
        P1["1. Offline-First Autonomy<br>Zero cloud dependency for core clinical workflows"]
        P2["2. Local-First Privacy<br>AES-256 SQLCipher database encryption at rest"]
        P3["3. Modular Feature-First Structure<br>Strict domain boundaries with shared core infrastructure"]
        P4["4. Unidirectional Reactive State<br>Immutable data models with Riverpod stream providers"]
    end

    P1 --- P2
    P2 --- P3
    P3 --- P4
```

### 2.1 Offline-First Autonomy
Medical consultations cannot be held hostage by intermittent 4G/5G connections, broadband outages, or cloud infrastructure downtime.
- **Zero Latency**: Every patient lookup, prescription generation, inventory decrement, and billing transaction completes in sub-millisecond local SQLite execution.
- **Complete Feature Parity Offline**: Case taking, prescription printing (OS print dialog / PDF), and financial accounting function without internet connectivity.
- **Optional, Decoupled Cloud Sync**: Backup upload/download runs as asynchronous background workers (`PeriodicBackupRunner`, `CloudAutoSyncRunner`) that never block the UI thread or stall clinical operations. Sync is one-way backup transfer, not record-level merge.
- **Backup container caveat**: `.cpbak` archives are **not encrypted** — a plain ZIP holding a gzip'd `database.json` plus media, with a SHA-256 checksum for integrity only. Confidentiality for backups is outstanding work, not a shipped property. (ZIP-password protection currently applies only to CSV/XLSX list exports via `ListExportService.encryptToZip`.)
- **Google Drive caveat**: the Drive, WebDAV and local-folder connectors exist, but Drive has no OAuth authorization flow — the access token must be pasted by hand. Working Drive auth is pending.

### 2.2 Local-First Cryptographic Privacy
Protected Health Information (PHI) demands uncompromising security guarantees:
- **Zero Telemetry Leaks**: Clinical symptom narratives, patient identities, and billing figures are never transmitted to third-party telemetry or analytical servers.
- **Encryption at Rest**: The entire SQLite database file is encrypted on-disk using **SQLCipher AES-256** (`sqlcipher_flutter_libs`); on Android the app refuses to open the database if the linked library is not SQLCipher.
- **Secure Key Generation & Storage**: The 32-byte database key is generated with `Random.secure()` and stored via `flutter_secure_storage`, which maps to the platform keystore (Android KeyStore, iOS Keychain, DPAPI on Windows).

### 2.3 Modular Feature-First Architecture
The codebase strictly decouples reusable horizontal infrastructure from vertical business domains:
- `lib/core/`: Contains the database engine, design tokens (`core/design/`) and shared widgets (`core/widgets/`), routing infrastructure, security services, and hardware integrations.
- `lib/features/`: Implements autonomous functional modules:
  - `clinical/`: 18-section case sheet, SOAP notes, 32-tooth dental odontogram, prescription, investigation tracking. Repertory data is captured as free-text fields; remedy entry autocompletes from a hardcoded curated list.
  - `patients/`: Demographic records, clinic register serial numbering, recall lists, footfalls.
  - `clinics/`: Multi-clinic tenancy configuration, operating schedules, GSTIN credentials.
  - `cashmemo/` & `finances/`: Invoicing, GST tax splits (CGST/SGST), partial payments, expense accounting.
  - `inventory/`: Dispensary stock, potency/dilution labelling, reorder thresholds, barcode scanning (camera on Android/iOS; Windows falls back to manual entry). Dispensing adjusts stock in place — there is no transaction ledger.
  - `growth/`: Practice analytics, camp conversions, disease distribution, referrals.
  - `security/`: Biometric app locking, PIN protection, session lifecycle timeouts.

### 2.4 Unidirectional Reactive State Flow
ClinicPilot enforces predictable, unidirectional data flows utilizing **Riverpod 2.x**:
- **Single Source of Truth**: The local Drift SQLite database represents the authoritative clinical reality.
- **Reactive Streams**: Database queries emit continuous Dart `Stream`s via Drift's query watcher machinery (`watch()`, `watchSingleOrNull()`).
- **Functional State Transformations**: Riverpod `StreamProvider`s and `StateNotifier`s listen to database mutations, map raw database entities to immutable domain models, and notify the presentation layer with zero manual polling.
- **Predictable UI Binding**: Flutter widgets consume state declaratively through `ref.watch()`, rebuilding only when underlying domain slices change.

---

## 3. Technology Stack Reference

| Tier | Component | Technology / Library | Version / Standard |
| :--- | :--- | :--- | :--- |
| **Framework** | Application Engine | Flutter / Dart SDK | Dart SDK ^3.7.2 (app version 0.8.9+11) |
| **State Management** | State & Dependency Injection | Flutter Riverpod | Riverpod 2.x (`StateNotifier`, `StreamProvider`) |
| **Navigation** | Declarative Router | GoRouter | 21 routes; 5-tab StatefulShellRoute (dashboard / patients / inventory / finances / growth) |
| **Relational Database** | Local Persistence ORM | Drift (formerly Moor) | Drift SQLite (Schema v18) |
| **Database Encryption** | Transparent Page Encryption | SQLCipher / `sqlcipher_flutter_libs` ^0.6.8 | AES-256; 32-byte random key held in secure storage |
| **Key-Value Store** | Fast Session & Settings Cache | Hive Flutter (`hive_flutter`) | Microsecond binary storage |
| **Key Storage** | Hardware Security Storage | Flutter Secure Storage | Android KeyStore / iOS Keychain / DPAPI |
| **Design System** | UI Components & Tokens | Material 3 + Custom Tokens | Strict AST-enforced zero hardcoded colors |
| **Document Generation** | Printing & Sharing | `pdf` ^3.10.8 / `printing` ^5.12.0 | Vector rendering for prescriptions & invoices via the OS print dialog / PDF export (no thermal/ESC-POS printing) |

---

## 4. Key Cross-References & ADRs

- [**ADR-004: Dynamic JSON Lineage & Backward-Compatible Case Record Architecture**](../decisions/ADR-004-case-record-synthesis.md)
- **Monetization**: 4-tier entitlement (free / trial / active / expired), 14-day trial, UPI-based activation with no payment-gateway integration; `isFeatureUnlocked` collapses all 7 `AppFeature` values to a single Pro boolean.
- [**Product Manual: Homeopathic Clinical Scope & Posology**](../product/homeopathic-clinical-scope.md)
- [**Product Index & Architecture Vision**](../product/README.md)
