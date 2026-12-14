# ClinicPilot — Product & Design Principles

> **Five Non-Negotiable Axioms Governing Engineering, Clinical UX, and Product Architecture**

---

> **Status note — intent vs. shipped reality.** This is a principles document: it states the rules product decisions are judged against, and it is allowed to describe intent. Some capabilities referenced as illustrations are **not built**. Specifically: there is **no repertory engine** (no rubric database, no full-text index, no totality scoring, no materia medica dataset) — "repertory" is three free-text fields plus a hardcoded ~50-name remedy autocomplete list; the `.cpbak` backup container is **not encrypted** (plain ZIP, SHA-256 integrity hash only); the Google Drive connector **cannot authenticate** (no OAuth flow — the token is pasted by hand); P2P Wi-Fi sync, ESC/POS thermal printing and HL7 FHIR export do not exist. Passages describing an unbuilt engine carry an inline **NOT IMPLEMENTED** header. Backlog: [`docs/roadmap/roadmap.md`](../roadmap/roadmap.md).

---

## The Philosophy of Clinical Constraints

Most modern software is engineered in well-lit corporate offices with high-speed fiber internet, dual monitors, and continuous air conditioning. 

**ClinicPilot is engineered for the trenches**:
- A humid, crowded, 80-square-foot consultation chamber in Babu Bazar.
- Rain pouring outside, fluctuating power, spotty 2G/4G connectivity.
- Thirty weary patients waiting outside in a narrow hallway.
- A doctor working at breakneck speed, examining tongues, taking pulses, selecting homeopathic potencies, dispensing sugar globules, and handing out bills—all without an assistant.

In this environment, theoretical design elegance is worthless if it creates operational latency. The following **Five Non-Negotiable Principles** take precedence over all feature requests, UI trends, and corporate software conventions.

---

## Principle 1: Speed > Polish
*Every tap counts in a 3-minute patient consultation.*

```
Rule of Thumb: If an action takes more than 3 taps or 5 seconds, it is broken.
```

### The Rationale
In an evening outpatient department (OPD), time is the doctor’s single scarcest asset. If recording an encounter takes 6 minutes, a queue of 30 patients requires 3 full hours of relentless data entry. Doctors will not sacrifice patient rapport or their own sanity to satisfy complex digital forms; they will simply revert to paper slips or abandon the app entirely.

### Engineering & UX Mandates
1. **Sub-200ms Search**: Patient search across thousands of records must return results instantly on keystroke using indexed SQLite queries over Drift. (Implementation note: the app uses ordinary B-tree indexes and `LIKE` filtering — there is **no FTS5 virtual table** in `lib/`. Full-text search is a backlog item, not a shipped mechanism.)
2. **Eliminate Multi-Step Wizards**: Never force a doctor through a 5-step modal wizard to perform a routine task. Single-surface sheets with smart defaults beat progressive disclosure during active clinic hours.
3. **Optimistic UI Execution**: Actions (saving a visit, issuing a cash memo, updating stock) must register immediately in the UI. Background persistence must never block user interaction.
4. **Zero Animation Lag**: Disable unnecessary decorative transitions that delay user input. Page transitions must be snappy (under 150ms).

### Anti-Patterns to Reject
- Modal dialogs with confirmation buttons for routine data entry (e.g. *"Are you sure you want to add this remedy?"*).
- Multi-page form steps that require tapping "Next" three times before reaching the prescription box.
- Mandatory fields for non-vital metadata (e.g., forcing postal code, email address, or alternate phone number before saving a patient).

---

## Principle 2: Offline > Cloud
*Clinics have terrible connectivity; the app must never show a loading spinner waiting on the network.*

```
Rule of Thumb: The network cable can be physically severed, and ClinicPilot must function at 100% capacity indefinitely.
```

### The Rationale
Urban and rural clinic chambers are notoriously shielded from cellular reception—located in dense alleyways, basements, or under corrugated tin roofs. Any software architecture that blocks a UI thread waiting for an HTTP API response, an OAuth authentication token, or remote cloud database sync will fail catastrophically during an active consultation session.

### Engineering & UX Mandates
1. **100% Local-First Engine**: Drift ORM on SQLite is the primary and definitive source of truth. All reads and writes hit on-device flash storage.
2. **Zero Network Spinners**: There must be **zero blocking spinners** on the critical clinical path. The words *"Connecting to server..."* must never appear on a screen during an OPD session.
3. **Decoupled Background Sync**: Cloud backup runs as an asynchronous, non-blocking background job triggered only when the app is idle or on explicit doctor command. (Shipped connectors: Google Drive REST v3 `appDataFolder`, WebDAV, and local folder sync. The Drive connector is **not usable end-to-end** — no OAuth flow is wired up, so the doctor must paste an access token by hand.)
4. **Fail-Safe Startup**: App launch must be instantaneous (under 800ms) with zero online licensing checks or remote telemetry handshakes.

### Anti-Patterns to Reject
- Remote authentication (Firebase Auth / Supabase Auth) that locks the doctor out if their device is offline for 48 hours.
- Cloud-dependent auto-complete APIs that stall text entry when connectivity drops.
- Synchronous cloud sync that delays saving a patient record until a remote server responds with HTTP 200 OK.

---

## Principle 3: Ergonomic Flow
*The doctor frequently stands up to examine patients, touches the screen with one hand, and uses physical keyboards when seated.*

```
Rule of Thumb: Key clinical actions must be reachable by the thumb of a single hand, or navigable via keyboard hotkeys without touching the screen.
```

### The Rationale
Clinical work is physically dynamic. The physician does not sit static in front of a monitor. Dr. Zaid stands up to inspect a patient's throat, walks to the dispensing counter, holds the phone in one hand while counting sugar pills into a paper packet with the other, and sits down to review previous case notes. The interface must adapt seamlessly to these postural changes.

### Engineering & UX Mandates
1. **One-Handed Thumb Zone**: Primary action targets (Save, Dispense, Print, Switch Clinic) must reside in the bottom 40% of the screen. Critical triggers must never be placed exclusively in top app bars.
2. **Generous Touch Targets**: All interactive elements must maintain a minimum bounding box of **48x48 dp** to prevent mis-taps when moving quickly or wearing clinical gloves.
3. **Adaptive Form Factor**:
   - On **Mobile**: Bottom sheets, sticky bottom action bars, and swipeable tab navigation.
   - On **Tablet / Desktop**: Responsive two-pane master-detail views with full hardware keyboard navigation (`Tab` to advance, `Enter` to submit, `Esc` to dismiss).
4. **High-Contrast Typography**: Consultation chambers often have dim or flickering fluorescent lighting. UI text must maintain a minimum contrast ratio of 4.5:1 against surfaces, utilizing crisp system typography without low-contrast pastels.

### Anti-Patterns to Reject
- Tiny icon buttons clustered in the top-right corner of the screen.
- Deeply nested dropdown trees requiring precision multi-finger pinch or scroll to select a remedy.
- Horizontal carousel pickers that require delicate finger swipes to locate common potencies.

---

## 4. Principle 4: Local-First Data Sovereignty
*The doctor owns their data forever without vendor lock-in or third-party surveillance.*

```
Rule of Thumb: The doctor's patient records are sacred medical confidences. ClinicPilot is a vault, not an aggregator.
```

### The Rationale
Healthcare technology companies routinely monetize practitioner data—packaging anonymized patient charts, tracking prescribing trends for pharmaceutical companies, or holding records hostage behind exorbitant export fees. For independent homeopathic and integrative doctors, data privacy is both an ethical duty and a clinical necessity. Case records contain the most vulnerable psychological and physical disclosures of patients' lives.

### Engineering & UX Mandates
1. **Encryption at Rest**: On-device SQLite databases are secured with SQLCipher AES-256 encryption. The key is a 32-byte `Random.secure()` value held in `FlutterSecureStorage` (Android Keystore / iOS Keychain) and is never sent to a remote server. **It is independent of the app lock**: the PIN/biometric unlock with inactivity timeout gates access to the UI, but it does not derive, wrap or unlock the database key. ClinicPilot does **not** have a passphrase-derived or biometric-derived database key.
2. **Open Standard Data Portability**: Doctors can export their practice data at any moment into open, non-proprietary formats: **CSV/XLSX list exports, clinical PDF records, and a `.cpbak` container (a plain ZIP of gzipped JSON plus media)**. Honest caveat: the `.cpbak` container is **not encrypted** — the SHA-256 it carries is an integrity check, not confidentiality. Optional ZIP-password protection exists for CSV/XLSX list exports only. Treat an exported backup as cleartext and store it accordingly.
3. **Zero Telemetry & Ad Trackers**: The codebase contains zero third-party analytics SDKs (no Google Analytics, no Facebook SDK, no Mixpanel, no Adjust). Crash logs stay strictly on-device unless manually shared by the doctor for technical support.
4. **Permanent Offline Access**: Even if the doctor ceases paying for premium features, their records stay on-device and exportable. The database file itself is SQLCipher-encrypted and readable with standard open-source SQLCipher tooling **only with the key from secure storage**; the `.cpbak` export exists precisely so the data survives the app without that key.

### Anti-Patterns to Reject
- Proprietary binary database blobs that can only be reopened using a paid ClinicPilot license.
- "Export" features that require submitting a support ticket or waiting 48 hours for a download link.
- In-app advertisements, sponsored drug suggestions, or pharmaceutical ad banners.

---

## 5. Principle 5: Cognitive Offloading
*Smart defaults, remedy-name auto-complete, and quick dosage presets eliminate mental fatigue.*

```
Rule of Thumb: Never ask the doctor to type what the system can safely predict.
```

### The Rationale
By patient #28 at 9:15 PM, cognitive exhaustion sets in. If the software demands that the doctor manually type *"4 pills twice daily after meals for 14 days"* thirty times every evening, errors proliferate and documentation quality degrades. The software must absorb repetitive mental chores, allowing the doctor to focus 100% of their intellect on differential diagnosis and patient empathy.

### Engineering & UX Mandates
1. **Context-Aware Smart Defaults**:
   - Dispensing vehicle defaults to the doctor's most common preference (e.g. *Globules #20 in Sugar of Milk*).
   - Duration defaults to standard clinic review intervals (e.g. *14 days* for chronic cases, *3 days* for acute).
   - Consultation fee automatically populates based on the active clinic’s profile and patient visit type (New vs. Follow-up).
2. **Remedy-Name Auto-Complete**:
   - As the doctor types `Nux`, the system suggests `Nux Vomica`, with common potencies (30C, 200C, 1M) accessible in single-tap pill chips.
   - Scope note: suggestions come from `kCuratedRemedies`, a hardcoded list of roughly 50 remedy names. It is a typing aid, not a materia medica — there is no remedy catalog and no provings data behind it.
3. **18-Section Visual Triage**: Case taking organizes the complex totality of symptoms into clean, scannable accordions with color-coded completion badges. The doctor can record 1 section or all 18 sections without validation barriers.
4. **One-Tap Posology Presets**: Standard homeopathic posology rules (e.g. *TDS (3 times/day)*, *BD (2 times/day)*, *OD (once daily)*, *Stat (immediately)*, *SOS (as needed)*) must be selectable via dedicated chip buttons.

### Not built — proposed extension: repertorial suggestion

> **Status: NOT IMPLEMENTED.** None of this exists in the codebase. There is no rubric database, no full-text index, no totality scoring and no Kent/Boenninghausen/Boger methodology engine. Repertory data is stored as three free-text fields on `CaseTotality` (`repertoryUsed`, `rubricsSelected`, `repertorialResult`) that the doctor types by hand. Design sketch and prerequisites: [`docs/architecture/clinical-case-engine.md`](../architecture/clinical-case-engine.md) §3; backlog: [`docs/roadmap/roadmap.md`](../roadmap/roadmap.md).

The furthest expression of cognitive offloading would be repertorial suggestion: the app reading the recorded symptom totality, mapping it to rubrics, and ranking candidate remedies so the doctor confirms rather than recalls. That is the stated ambition of this principle, and it is unbuilt. Until a licensed rubric dataset and a remedy-grading table exist in the repo, the app offloads *typing*, never *judgement*.

### Anti-Patterns to Reject
- Free-form text fields without historical auto-suggestions.
- Blank forms that do not remember the doctor’s most frequent prescription combinations.
- Complex hierarchical menus that force the doctor to categorize a symptom before typing it.

---

## Principle Priority Matrix

When product decisions, design conflicts, or technical trade-offs arise, resolve them using this strict hierarchy:

```
Speed (1) > Offline Reliability (2) > Data Sovereignty (3) > Ergonomic Flow (4) > Visual Polish (5)
```

If a feature makes the app look more beautiful but adds 300ms of lag to the consultation loop, **it is rejected**. If a feature enables real-time cloud collaboration but risks locking out an offline doctor, **it is rejected**. We build for Dr. Zaid in the clinic, under pressure, saving lives and building livelihoods.
