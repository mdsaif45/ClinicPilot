# ClinicPilot — Architecture Overview

> **Technical Architecture Specification: Layered Architecture, Reactive State Flow, Navigation Topologies & Storage Tiering**

---

## 1. System Context & Layered Topology

ClinicPilot is built upon a strict, unidirectional, decoupled 3-tier architecture. High cohesion and low coupling are maintained across all vertical feature modules:

```mermaid
flowchart TD
    subgraph UI["Presentation Layer (Flutter & Material 3)"]
        Screens["Screens & Modal Dialogs<br>(ConsumerStatefulWidget)"]
        Widgets["Reusable Widgets (lib/core/widgets, 42)<br>(Stateless / ConsumerWidget)"]
        Tokens["Design Tokens & Breakpoints<br>(Theme.of(context).colorScheme)"]
    end

    subgraph Domain["Domain & Application Layer"]
        Controllers["Feature StateNotifiers / AsyncNotifiers"]
        Streams["Continuous StreamProviders<br>(patientCaseRecordProvider, visitsStreamProvider)"]
        Models["Immutable Domain Entities<br>(MasterCaseRecordData, ChiefComplaintDetail)"]
    end

    subgraph Data["Data & Infrastructure Layer"]
        DriftDB["Drift SQLite ORM (AppDatabase)<br>Schema Version 18"]
        CipherBridge["SQLCipher AES-256 Engine<br>(PRAGMA key via isolateSetup)"]
        HiveStore["Hive Key-Value Box ('settings')<br>UI flags, onboarding, active clinic cache"]
        SecureStorage["Flutter Secure Storage<br>(KeyStore / Keychain / DPAPI)"]
    end

    Screens --> Controllers
    Screens --> Streams
    Widgets --> Tokens
    Controllers --> DriftDB
    Controllers --> HiveStore
    Streams --> DriftDB
    DriftDB --> CipherBridge
    CipherBridge --> SecureStorage
    Controllers --> Models
    Streams --> Models
```

### 1.1 The Presentation Layer
- **Component Architecture**: Built exclusively using Flutter Material 3 widgets with strict dynamic palette resolution.
- **State Consumption**: Screen widgets extend `ConsumerWidget` or `ConsumerStatefulWidget`. UI components declare fine-grained reactivity using `ref.watch(provider.select((s) => s.relevantField))`, avoiding expensive entire-tree rebuilds.
- **Responsive Layout Execution**: Breakpoint detection via `context.isTablet` dynamically pivots navigation between a mobile bottom bar (`FloatingBottomNavBar`) and a desktop/tablet sidebar (`NavigationRail`), adjusting content containers via `ResponsiveContent`.
- **Zero Color Leakage**: No static `Color(0xFF...)` or `Colors.blue` instances are permitted in feature widgets; colors resolve dynamically from `Theme.of(context).colorScheme` to support instant switching between the ten built-in palettes (Emerald, TonalSpot, Neutral, Vibrant, Expressive, Rainbow, FruitSalad, Monochrome, Fidelity, Content).

### 1.2 The Domain & Application Layer
- **Pure Business Logic**: Calculation helpers (e.g. `GstCalculator`'s intra-state CGST/SGST 50/50 split, BMI derivation in the SOAP vitals block, period/date-range math) reside in pure Dart classes independent of Flutter UI dependencies.
  - *Not built*: there is no repertory engine, no rubric database and no remedy totality scoring. On `CaseTotality` the repertory fields (`repertoryUsed`, `rubricsSelected`, `repertorialResult`) are free-text strings bound to plain `TextEditingController`s, and remedy autocomplete is backed by `kCuratedRemedies`, a hardcoded list of ~50 Latin names. A scoring engine remains backlog work.
- **Immutable Domain Models**: Domain entities (e.g. `MasterCaseRecordData`, `ChiefComplaintDetail`, `CashMemoCompanion`) enforce value immutability and provide copy-with transformations and resilient deserialization.
- **State Control**: Application flows are orchestrated by Riverpod `StateNotifier` and `AsyncNotifier` controllers which encapsulate database transactions and emit asynchronous lifecycle states (`AsyncLoading`, `AsyncData`, `AsyncError`).

### 1.3 The Data & Infrastructure Layer
- **Relational Integrity (Drift)**: All clinical encounters, patient records, financial memos, inventory items, and clinics are managed via Drift tables compiling to optimized SQLite SQL.
- **Encryption at Rest**: The SQLite database is transparently encrypted at the page level via SQLCipher (AES-256), keyed from secure storage.
  - **Scope caveat**: this covers the live database only. `.cpbak` backup containers are **not** encrypted — `BackupContainerService` writes `isEncrypted: false` and builds a plain `ZipEncoder()` with no password, so a container is a gzip'd `database.json` plus media that any unzip tool can open. The SHA-256 it stores is an integrity checksum verified before restore, not confidentiality. The only password-protected export path is `ListExportService.encryptToZip`, which applies a ZIP password to CSV/XLSX list exports. Backup confidentiality is outstanding work.
- **Fast Key-Value Storage (Hive)**: Lightweight configuration primitives, session toggles, and onboarding flags are stored in binary Hive boxes for sub-millisecond synchronous reads.

---

## 2. State Management Architecture: Riverpod 2.x

ClinicPilot employs **Flutter Riverpod 2.x** for dependency injection, asynchronous data binding, and unidirectional state propagation.

```mermaid
sequenceDiagram
    autonumber
    participant UI as Presentation (Screen/Widget)
    participant Notifier as StateNotifier (CaseRecordNotifier)
    participant DB as Drift SQLite (AppDatabase)
    participant Stream as StreamProvider (patientCaseRecordProvider)

    UI->>Notifier: saveCaseRecord(MasterCaseRecordData)
    Notifier->>Notifier: state = AsyncLoading()
    Notifier->>DB: insertOnConflictUpdate(patientCaseRecords)
    Notifier->>DB: _syncComplaintsTable(patientId, complaints)
    DB-->>Stream: Emits updated DB row via SQLite table hook
    Stream-->>UI: Emits fresh MasterCaseRecordData
    Notifier->>Notifier: state = AsyncData(id)
    UI->>UI: Dismisses sheet / Displays SnackBar
```

### 2.1 Provider Taxonomies and Lifecycles

| Provider Type | Usage Pattern | Lifecycle Scope | Example from Codebase |
| :--- | :--- | :--- | :--- |
| `Provider<T>` | Read-only dependency injection and service singletons. | Global / App lifetime | `databaseProvider`, `routerProvider`, `cloudStorageRegistryProvider` |
| `StreamProvider` / `StreamProvider.family<T, P>` | Continuous, live query bindings, optionally parameterised by entity ID. Emits automatically when underlying SQLite tables mutate. | Auto-disposed / Cached | `patientCaseRecordProvider(patientId)`, `visitsStreamProvider`, `clinicsStreamProvider` |
| `StateNotifierProvider<Notifier, T>` | Encapsulates write mutations, async boundaries, and business rule enforcement; also backs persisted selections. | Screen / Feature lifetime | `caseRecordNotifierProvider`, `patientNotifierProvider`, `cashMemoNotifierProvider`, `activeClinicIdProvider`, `periodProvider`, `themeProvider` |
| `StateProvider<T>` | Ephemeral, non-persisted UI filters and date selectors. | Contextual / Feature | `financesClinicFilterProvider`, `selectedDashboardDateProvider`, `expenseCategoryFilterProvider` |

### 2.2 Active Clinic Tenancy Scoping
ClinicPilot supports multi-clinic practices (e.g. Morning Clinic in City Center vs. Evening Clinic in Suburbs). The active clinic context is maintained globally:

```dart
// lib/features/clinics/providers/clinic_provider.dart
final activeClinicIdProvider =
    StateNotifierProvider<ActiveClinicIdNotifier, String?>((ref) {
      final db = ref.watch(databaseProvider);
      return ActiveClinicIdNotifier(db); // loads/persists the `active_clinic_id`
    });                                  // row of the Drift `settings` table
```

The selection starts as `null` (no clinic) rather than a literal seed id, falls back to the first non-deleted clinic, and is written back to the `settings` table on every change.

Consumers that watch `activeClinicIdProvider` re-scope when the doctor toggles the clinic in the app bar `ClinicSwitcher`: entry dialogs (`new_cash_memo_dialog`, `add_visit_dialog`, `add_patient_dialog`, `add_expense_dialog`), the inventory screen, and the dashboard's medicine inventory card. Financial summaries use their own `financesClinicFilterProvider` filter rather than the global active clinic.

---

## 3. Routing & Navigation Architecture: GoRouter

Application routing is declared centrally in [`lib/core/router/app_router.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/core/router/app_router.dart) utilizing **GoRouter 13.x**.

```mermaid
graph TD
    Root[Root GoRouter Engine] --> Guard{Onboarding Complete?}
    Guard -- No --> Onboarding["/onboarding<br>(OnboardingScreen)"]
    Guard -- Yes --> Shell["StatefulShellRoute.indexedStack<br>(ScaffoldWithNavBar)"]

    Shell --> Branch0["Branch 0: /dashboard<br>(DashboardScreen)"]
    Shell --> Branch1["Branch 1: /patients<br>(PatientsTabScreen)"]
    Shell --> Branch2["Branch 2: /inventory<br>(InventoryScreen)"]
    Shell --> Branch3["Branch 3: /finances<br>(FinancesScreen)"]
    Shell --> Branch4["Branch 4: /growth<br>(GrowthHubScreen)"]

    Root --> SubPat["/patients/:id<br>(PatientProfileLoaderScreen)"]
    Root --> SubGrowth["/growth/overview /growth/profit<br>/growth/referral /growth/camps<br>/growth/diseases /growth/referral-crm<br>/growth/activity /growth/journal"]
    Root --> Misc["/clinics /comparison /recall<br>/onboarding/plan"]
    Root --> Settings["/settings<br>(SettingsScreen)"]
    Settings --> DoctorProfile["/settings/profile<br>(DoctorProfileScreen)"]
```

### 3.1 Stateful IndexedStack Shell
The primary user interface operates within a `StatefulShellRoute.indexedStack`. This architecture guarantees:
1. **Preserved Scroll & Form State**: Switching between the *Patients* search tab and the *Finances* cash memo tab preserves partially entered data and scroll positions without reloading.
2. **Full-Screen Detail Routes**: Secondary features (`/growth/camps`, `/growth/profit`, `/growth/referral-crm`, `/patients/:id`, `/clinics`, `/settings` …) are declared as top-level `GoRoute`s on the root navigator, so they push over the shell rather than nesting inside a branch. The shell's five branch states survive underneath and are restored on pop. 21 routes are declared in total.
3. **Adaptive Shell Rendering**:
   - On screens `< 600dp` (Mobile, `context.isCompact`), the shell renders a `FloatingBottomNavBar`.
   - On screens `≥ 600dp` (Tablet/Desktop, `context.isTablet`), the shell renders an expanded `NavigationRail` alongside `ResponsiveContent`.

### 3.2 Asynchronous Route Guards
First-run execution is protected by an asynchronous redirect guard listening to `onboardingCompleteProvider`:
```dart
redirect: (context, state) {
  final done = ref.read(onboardingCompleteProvider).value ?? isDone;
  if (!done &&
      state.matchedLocation != '/onboarding' &&
      state.matchedLocation != '/onboarding/plan') {
    return '/onboarding';
  }
  if (done && state.matchedLocation == '/onboarding') return '/dashboard';
  return null;
}
```
A custom `_ProviderRefresh` listenable bridges Riverpod's reactive stream to GoRouter's `refreshListenable`, triggering instant redirection once onboarding persistence finishes.

---

## 4. Storage Tiering & Cryptographic Architecture

ClinicPilot partitions data into three distinct storage tiers according to access frequency, transactional guarantees, and privacy sensitivity:

```mermaid
graph LR
    subgraph Tier1["Tier 1: Relational Database (Drift + SQLCipher)"]
        T1A["Patients & Visits"]
        T1B["Clinical Case Records (18 Sections)"]
        T1C["Billing & Cash Memos (GST Split)"]
        T1D["Medicines & Dispensing Stock"]
        T1E["settings key/value rows<br>(active_clinic_id, theme_*)"]
    end

    subgraph Tier2["Tier 2: Fast Key-Value Cache (Hive 'settings' box)"]
        T2A["Onboarding State"]
        T2B["Doctor Identity Fields"]
        T2C["Subscription Tier / Expiry Mirror"]
        T2D["Backup & Cloud Auto-Sync Schedule State"]
    end

    subgraph Tier3["Tier 3: Hardware-Backed Secure Storage"]
        T3A["256-bit AES Master Database Key"]
        T3B["Cloud Connector Access Tokens"]
        T3C["App Lock PIN Hash + Salt"]
    end
```

### 4.1 Tier 1: Relational SQLite with SQLCipher
- **Engine**: Drift SQLite ORM over `sqlite3` using `sqlcipher_flutter_libs`.
- **Concurrency**: Operates asynchronously in a dedicated Dart background worker isolate via `NativeDatabase.createInBackground(file, isolateSetup: ...)`. Heavy analytical aggregations never introduce jank into UI animations.
- **SQLCipher Verification**: During connection establishment in `lib/core/database/connection/native.dart`, the engine executes `PRAGMA cipher_version;`. If SQLCipher native binaries are not verified, execution throws an explicit `StateError`, preventing unencrypted data writes.
- **Key Injection**: The raw database handle is unlocked via `PRAGMA key = '$key';` immediately before any DDL or migration statement executes.

### 4.2 Tier 2: Synchronous Key-Value Cache (Hive)
- **Engine**: `hive_flutter` storing a binary `settings` box in the local app documents directory.
- **Purpose**: Low-latency synchronous lookups during application boot before the relational database opens.
- **Stored Entities** (representative):
  - `kOnboardingDoneKey`: Boolean determining whether to route to `/onboarding`.
  - `kDoctorNameKey`, `kDoctorRegNumberKey`, `kDoctorQualificationKey` …: doctor identity used on letterheads and memos.
  - `kSubscriptionTierKey`, `kSubscriptionExpiryKey`, `kLastPaymentUtrKey`: one of the three redundant stores the entitlement layer writes to (alongside SQLite and secure storage).
  - `periodic_backup_*`, `kCloudAutoSync*`: backup/auto-sync schedule flags and last-run bookkeeping.
- **Note**: theme preferences (`theme_mode`, `theme_palette`, `theme_black_variant`) and `active_clinic_id` live in the Drift `settings` table, not Hive.

### 4.3 Tier 3: Secure Storage (Flutter Secure Storage)
- **Engine**: `flutter_secure_storage` over the platform keystore (Android Keystore / iOS Keychain / Windows DPAPI).
- **Cryptographic Guarantees**:
  - The database master key is a 32-byte (256-bit) cryptographically strong random token generated via `Random.secure()`, encoded in base64 URL format.
  - Stored under key `clinicpilot_db_encryption_key`.
  - Key material is held by the OS credential store rather than app-readable files; the exact hardware isolation (TEE/StrongBox/Secure Enclave) is whatever the platform plugin negotiates on the device and is not asserted by app code.
- **Also stored here**: cloud connector access tokens and the app-lock PIN hash and salt. Note that the Google Drive connector has **no OAuth authorization flow** — `clientId` is never set by any caller and the UI asks the doctor to paste an access token by hand (with a sandbox/demo-token button), so these tokens are manually supplied, not OAuth-issued.

---

## 5. End-to-End Clinical Data Flow

The following diagram illustrates the complete round-trip flow of data when a physician records a comprehensive clinical case:

```mermaid
sequenceDiagram
    actor Doctor
    participant UI as MasterCaseTakingScreen
    participant Notifier as CaseRecordNotifier
    participant Drift as AppDatabase (Background Isolate)
    participant SQLCipher as SQLCipher Engine
    participant Disk as clinic_pilot.sqlite

    Doctor->>UI: Enters 18 sections (complaints, history, generals, vitals, totality, prescription)
    Doctor->>UI: Clicks 'Save Master Case Record'
    UI->>Notifier: saveCaseRecord(masterCaseRecordData)
    Notifier->>Notifier: Serialize 18 sections to JSON payloads
    Notifier->>Drift: BEGIN IMMEDIATE TRANSACTION
    Drift->>Drift: INSERT OR REPLACE INTO patient_case_records (...)
    Drift->>Drift: UPDATE complaints SET is_deleted=1 WHERE patient_id=?
    Drift->>Drift: INSERT INTO complaints (mirrored searchable complaint rows)
    Drift->>Drift: COMMIT TRANSACTION
    Drift->>SQLCipher: Transparent page-level encryption (AES-256)
    SQLCipher->>Disk: Flush encrypted pages to disk
    Disk-->>Drift: IO Success
    Drift-->>Notifier: Transaction committed
    Drift-->>UI: Query stream triggers auto-rebuild of Case Sheet
    Notifier-->>UI: AsyncData() return
    UI->>Doctor: Confirmation Haptic & Success Banner
```
