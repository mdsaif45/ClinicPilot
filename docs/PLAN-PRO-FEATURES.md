> **Status: PLAN / SCOPE DOCUMENT — not a description of shipped behaviour.**
> This file is not linked from [`docs/README.md`](./README.md) and parts of it describe intent rather than code.
> The following capabilities named below are **NOT IMPLEMENTED** in the codebase:
> ESC/POS thermal printing (58mm / 80mm) — printing is the `printing` / `pdf` packages, i.e. the OS print dialog and PDF only;
> backup encryption — the `.cpbak` container is a plain ZIP with a SHA-256 integrity hash, not an encrypted archive;
> per-feature gating — `EntitlementState.isFeatureUnlocked(AppFeature)` ignores its argument, so all 7 `AppFeature` values collapse to one Pro boolean (see the note above §2's matrix);
> backend/gateway payment verification — there is no payment SDK; Pro is granted locally after an unverified UTR is typed in;
> automated Google Drive sync — the connector is written but **cannot authenticate**: no OAuth client id is configured and the UI asks the doctor to paste an access token by hand, so the Drive half of the Pro cloud-sync perk is not deliverable today. WebDAV and local-folder sync do work.
> Backlog and sequencing: [`docs/roadmap/roadmap.md`](./roadmap/roadmap.md).

┌───────────────────────────────────────────────────────────────────────────────┐
│                           1. FREE (Free Forever)                              │
│  "Everything a solo doctor needs to run their clinical practice offline"      │
│  • Unlimited patients, visits, and case sheets                                │
│  • Full 18-section homeopathic case taking engine                             │
│  • Full medicine inventory & stock alerts                                     │
│  • Cash memo billing & PDF / OS print-dialog receipts                         │
│  • Single clinic management (Primary clinic)                                  │
│  • Manual local backup & restore (plain `.cpbak`, NOT encrypted)              │
├───────────────────────────────────────────────────────────────────────────────┤
│                        2. TRIAL (14-Day Full Preview)                         │
│  "Every Pro perk unlocked for 14 days upon first onboarding"                  │
│  • Clear banner showing trial status & countdown                              │
│  • Option to extend with a beta code (pause: not built)                                    │
│  • Zero credit card required                                                  │
├───────────────────────────────────────────────────────────────────────────────┤
│                              3. PRO (Paid / Voucher)                          │
│  "Practice Automation, Multi-Clinic Intelligence, and Prestige Branding"      │
│  • Automated cloud sync (WebDAV / folder; Drive not built)                    │
│  • Multi-clinic management (2+ clinics with comparative analytics)            │
│  • Branded PDF letterheads (Clinic logo + doctor digital signature)           │
│  • Advanced Tax & P&L profit intelligence                                     │
│  • Bulk Excel/XLSX analytics export                                           │
│  • Automated WhatsApp recall automation                                       │
└───────────────────────────────────────────────────────────────────────────────┘

# Comprehensive Audit & Architecture Report: Subscription, Licensing & Feature Gating

---

## 1. Direct Answers to Your 3 Specific Doubts

### Doubt 1: Does the app auto-start free trials, or does it keep the account Free by default?
> **Answer**: **Free trials are strictly NOT auto-started.** The doctor has complete choice. If they skip or do not choose, their account remains on the **Free Plan** indefinitely.

#### Verification from Code:
1. **Default Initial State** ([`EntitlementState.initial()`](file:///d:/my-quests/side-projects/ClinicPilot/lib/core/entitlement/entitlement_model.dart#L107)):
   ```dart
   factory EntitlementState.initial() => const EntitlementState(
     tier: SubscriptionTier.free,
     hasUsedTrial: false,
   );
   ```
2. **Post-Registration Onboarding** ([`OnboardingPlanScreen`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/onboarding/presentation/onboarding_plan_screen.dart#L58-L61)):
   - **"Start 14-Day Free Pro Trial"**: Requires an explicit user tap on the button.
   - **"Pay via UPI"**: Direct upgrade without using the trial.
   - **"Skip for now" / "Continue with Free Plan"**: Tapping this immediately navigates to `/dashboard` while leaving the account in `SubscriptionTier.free`.
3. **In-App Gated Features**:
   - If a doctor who skipped the trial later taps a Pro feature (e.g. Growth Hub), they see a `FeatureLockedView` with an explicit **"Start 14-Day Free Trial"** button. The trial *only* activates when they explicitly tap it.

---

### Doubt 2: What destination account is configured in the UPI payment gateway?
> **Answer**: **`clinicpilot@icici` (Placeholder / Staging Merchant VPA).**

#### Where It Is Configured:
In [`UpiPaymentService`](file:///d:/my-quests/side-projects/ClinicPilot/lib/core/services/upi_payment_service.dart#L47-L50):
```dart
class UpiPaymentService {
  /// Default official ClinicPilot merchant VPA (UPI ID).
  static const String defaultMerchantVpa = 'clinicpilot@icici';
  static const String defaultMerchantName = 'ClinicPilot';
```
- When a doctor chooses PhonePe, Google Pay, Paytm, or BHIM, the app opens the UPI app pre-populated with:
  `upi://pay?pa=clinicpilot@icici&pn=ClinicPilot&am=1499.00&cu=INR&tn=ClinicPilot+Pro+Subscription&tr=CP-AN-...`
- **To accept real payments into your bank account**, replace `'clinicpilot@icici'` with your actual business UPI ID (e.g., `doctorname@okhdfcbank`, `myclinic@icici`, or bank merchant VPA).

---

### Doubt 3: Are we building an "uncrackable" app, or focusing on zero-failure activation?
> **Answer**: We have engineered a **dual-layer strategy**:
> 1. **Zero-Failure Activation Guarantee** (Legitimate paying doctors *never* fail to get Pro).
> 2. **Multi-Layer Anti-Tamper & Anti-Cheat Protection** (Local tampering, clock rollbacks, and storage clears cannot trick the app).

#### The Zero-Failure Activation Guarantee (Non-Negotiable):
Doctors often practice in clinics with intermittent or zero internet. A network timeout or server glitch during payment verification must **never** block a paying doctor.
- **Instant Local Verification**: As soon as the doctor enters their 12-digit UPI UTR / Transaction Reference ID from their payment app, Pro activates **immediately**. *Nothing verifies that UTR* — there is no payment SDK or gateway callback in the app, and a blank UTR becomes `UPI-<timestamp>`. Activation is an unverified local grant, by design of the offline-first approach.
- **Triple-Redundant Persistence**:
  1. Primary: Drift SQLite `settings` table.
  2. Secondary: Hardware-backed Android Keystore / iOS Keychain via `FlutterSecureStorage`.
  3. Tertiary: Local Hive storage.
- **Self-Healing Recovery**: If the SQLite database is cleared or restored from a partial backup, the app detects the disparity on boot and automatically restores the Pro license from hardware secure storage.
- **Disaster Recovery Backup**: Full `.cpbak` backups export the `settings` table, ensuring that restoring data on a new phone restores the doctor's Pro status.

#### Anti-Crack & Anti-Tamper Architecture:
| Attack Vector | Defense Implemented |
| :--- | :--- |
| **System Date Rollback** (Doctor sets device clock back by 2 months to extend trial) | **Monotonic High-Water Mark Clock**: Tracks `lastObservedTime`. The app only advances time forward based on the maximum observed timestamp. Rolling back device time has zero effect. |
| **Clear App Data / Reinstall to Reset Trial** | `hasUsedTrial` is mirrored to `FlutterSecureStorage` (persists on device hardware) so a reinstall recognizes the device has already consumed its trial. |
| **Direct SQLite Database Editing** | SQLite values are compared against the Keystore. Any mismatch triggers self-healing from the encrypted hardware store. |
| **Signed Configuration** | Entitlement config is HMAC-signed and re-verified on load. *Caveat*: the HMAC key ships inside the binary (XOR-`0x5C` obfuscation), so this is obfuscation, not a trust boundary. |
| **Complete Reverse-Engineering / APK Modding** | In any client-only offline app, a hacker with an APK decompiler (smali patcher) can modify bytecode. To make the app truly uncrackable, a **backend license verification server** is required (detailed in Section 4 below). |

---

## 2. Feature Gating & Account Level Enforcement Matrix

> **Status: INTENDED GRANULARITY — NOT ENFORCED BY THE CODE.** The matrix below reads as
> if each `AppFeature` value carries its own enforcement rule. It does not.
> `EntitlementState.isFeatureUnlocked(AppFeature)` **ignores its argument**: it returns
> `true` when the account is Pro (trial or active) and `false` otherwise. All 7 `AppFeature`
> values therefore collapse to a single Pro boolean, and the per-feature `Code Location`
> column records *where the check is called*, not a distinct rule. Treat the per-feature
> columns as the target design; per-feature entitlement is backlog
> ([`docs/roadmap/roadmap.md`](./roadmap/roadmap.md)).

| Feature Module | Free Plan | 14-Day Free Trial | Pro Active (Annual / Monthly) | Code Location & Enforcement |
| :--- | :---: | :---: | :---: | :--- |
| **Patient Directory & Roster** | Unlimited | Unlimited | Unlimited | 100% Free Forever (Doctor Data Guarantee) |
| **Clinical Case Taking & Case Sheets** | Unlimited | Unlimited | Unlimited | 100% Free Forever |
| **Prescriptions & Remedy Dispensing** | Unlimited | Unlimited | Unlimited | 100% Free Forever |
| **Thermal Printing (58mm / 80mm)** | — | — | — | **NOT IMPLEMENTED.** No ESC/POS or Bluetooth printer code exists; printing goes through the `printing` / `pdf` packages (OS print dialog / PDF). Planned, not shipped. |
| **Invoicing & Cash Memos** | Unlimited | Unlimited | Unlimited | 100% Free Forever |
| **Manual Backups (`.cpbak`)** | Unlimited | Unlimited | Unlimited | 100% Free Forever (plain ZIP + SHA-256 integrity hash — the container itself is not encrypted) |
| **CSV Export & PDF Prescription** | Unlimited | Unlimited | Unlimited | 100% Free Forever |
| **Multi-Clinic Management** | 1 Clinic Only | Unlimited | Unlimited | Gated via `AppFeature.multiClinicManagement` in [`clinics_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/clinics/presentation/clinics_screen.dart#L24) |
| **Growth Hub Overview** | Locked Preview + Upgrade CTA | Full Access | Full Access | Gated via `AppFeature.growthHub` in [`growth_hub_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/growth_hub_screen.dart#L427) |
| **Practice Rush & Heatmap Analytics** | Locked | Full Access | Full Access | Gated in [`practice_activity_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/activity/presentation/practice_activity_screen.dart) |
| **Practice Event Journal** | Locked | Full Access | Full Access | Gated in [`practice_journal_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/activity/presentation/practice_journal_screen.dart) |
| **Disease & Clinical Analytics** | Locked | Full Access | Full Access | Gated in [`disease_analytics_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/disease_analytics_screen.dart) |
| **Camp Manager & ROI Analytics** | Locked | Full Access | Full Access | Gated in [`camp_manager_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/camp_manager_screen.dart) |
| **Referral Network CRM** | Locked | Full Access | Full Access | Gated in [`referral_crm_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/referral_crm_screen.dart) |
| **Referral Source Distribution** | Locked | Full Access | Full Access | Gated in [`referral_source_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/referral_source_screen.dart) |
| **Multi-Clinic Benchmarking** | Locked | Full Access | Full Access | Gated via `AppFeature.multiClinicComparison` in [`clinic_comparison_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/clinic_comparison_screen.dart) |
| **Practice Tax & P&L Analytics** | Locked | Full Access | Full Access | Gated via `AppFeature.taxAnalytics` in [`profit_summary_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/growth/presentation/profit_summary_screen.dart) |
| **Bulk Excel (XLSX) Export** | Locked (CSV only) | Full Access | Full Access | Gated via `AppFeature.bulkExportXlsx` in [`export_format_sheet.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/core/widgets/export_format_sheet.dart#L71) |
| **Automated Cloud Backup (WebDAV / folder)** | Manual only | Full Access | Full Access | Gated via `AppFeature.cloudAutoSync` in [`cloud_backup_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/settings/presentation/cloud_backup_screen.dart#L54). **Google Drive is not usable**: no OAuth client id is configured, so Drive sign-in cannot complete. |
| **Custom Letterhead Branding** | Standard | Full Access | Full Access | Gated via `AppFeature.customLetterheadBranding` in [`letterhead_branding_screen.dart`](file:///d:/my-quests/side-projects/ClinicPilot/lib/features/settings/presentation/letterhead_branding_screen.dart#L54) |

---

## 3. Account Lifecycle & Pricing Transitions

```mermaid
stateDiagram-v2
    [*] --> FreePlan: Fresh Install
    FreePlan --> OnboardingChoice: Clinic Registration Complete
    
    state OnboardingChoice {
        [*] --> Decide
        Decide --> FreePlan: Skip / Continue with Free Plan
        Decide --> ProTrial: Start 14-Day Free Pro Trial
        Decide --> ProActive: Pay via UPI (Annual/Monthly)
    }

    state ProTrial {
        direction LR
        ActiveTrial: 14 Days Full Access
        AntiTamper: Monotonic Clock (No Rollback Cheat)
    }

    ProTrial --> PostTrialOffer: 14 Days Elapsed
    
    state PostTrialOffer {
        direction LR
        SpecialPricing: Annual ₹1,499 (~~₹1,999~~ save 25%)
        MonthlyPricing: Monthly ₹199
        Timer24h: 24-Hour Live Countdown
    }

    PostTrialOffer --> RegularPricing: 24h Window Expires (Price reverts to ₹1,999)
    PostTrialOffer --> ProActive: Pay via UPI (₹1,499 or ₹199)
    RegularPricing --> ProActive: Pay via UPI (₹1,999 or ₹199)
    
    state ProActive {
        AllFeaturesUnlocked: Lifetime Clinical + Growth Suite
        TriplePersistence: SQLite + Hardware Keystore + Hive
    }
```

---

## 4. Backend License Verification vs Offline Security

To address your query regarding making account upgrades **uncrackable / mod-impossible**:

### Current Architecture (Offline-First Resilient):
- **Pros**: Works 100% offline, zero server infrastructure costs, doctor is **guaranteed** immediate Pro activation upon payment even in remote areas without internet.
- **Security**: Protected against non-technical tampering (device clock rollbacks, database clearing, cache deletion).
- **Limitation**: Like all offline Flutter/Android apps, an expert reverse engineer who decompiles the APK can strip the gating checks if there is no backend authority.

### Optional Production Upgrade: Backend License Verification Server
If you want **100% uncrackable licensing with bank-verified UTRs**, the standard enterprise pattern is:
1. **Lightweight Verification API** (e.g. Firebase Cloud Function, Cloudflare Worker, or Go/Node backend).
2. **Bank / Payment Gateway Webhook**: When a doctor pays ₹1,499 to your merchant VPA, the bank or payment gateway (Razorpay / Cashfree / ICICI UPI) fires a webhook to your server confirming UTR `423589123456`.
3. **Cryptographically Signed License**: Your server signs an Ed25519 digital certificate containing:
   `{ clinicId, doctorPhone, plan: 'annual_pro', expiry: '2027-09-23', signature: '...' }`
4. **App Verifies Server Public Key**: The app verifies the cryptographic signature offline. Even if someone modifies local SQLite, the cryptographic signature fails verification without the private key.

---

## 5. Summary & Next Steps

1. **Current Codebase Status**:
   - **620 test cases declared across 90 test files.** The suite has not been executed in this environment (no Flutter SDK available), so no pass rate, failure count or `flutter analyze` result is asserted here — run `flutter test` and `flutter analyze` locally for current numbers.
   - Fully committed to `main` (`7cbbee8` and `6e82e61`).
2. **Action Items You Can Specify**:
   - **Destination UPI ID**: Provide your official merchant UPI VPA (e.g. `yourname@okhdfcbank` or `yourbusiness@icici`) whenever you are ready to receive real doctor payments.
   - **Backend License Server**: Let me know if you would like to deploy a lightweight webhook/license verification server, or keep the existing offline-first resilient architecture.
