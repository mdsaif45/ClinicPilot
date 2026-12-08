# ClinicPilot Architecture Decision Records (ADRs)

This directory hosts the formal Architecture Decision Records (ADRs) for **ClinicPilot**, a high-performance, offline-first clinical practice management system designed for solo and multi-clinic doctors (specializing in homeopathy, general practice, and multi-specialty care).

ADRs document significant architectural, technical, and governance decisions made throughout the evolution of the software. They provide historical rationale, evaluate trade-offs, detail mitigations, and establish criteria under which prior decisions may be re-evaluated.

---

## Decision Status Lifecycle

Each ADR adheres to a standardized state machine:

```mermaid
stateDiagram-v2
    [*] --> Proposed: Author drafts ADR
    Proposed --> Accepted: Team & Lead Architect review and sign off
    Proposed --> Rejected: Proposal declined due to unfeasible trade-offs
    Accepted --> Superseded: New ADR created that overrides or evolves this decision
    Accepted --> Deprecated: Decision retired without direct replacement
    Rejected --> [*]
    Superseded --> [*]
    Deprecated --> [*]
```

- **Proposed**: The decision is submitted for architectural review and under peer consideration.
- **Accepted**: The decision has been approved and ratified. Acceptance records intent, not shipping status — check the index `Status` column, which flags any accepted decision that is not yet implemented in the codebase.
- **Rejected**: The decision was evaluated and declined. The record remains for institutional memory.
- **Superseded**: The decision was formerly accepted but has been superseded by a newer ADR (must cross-link to the succeeding record).
- **Deprecated**: The decision is no longer active or relevant to the operational architecture.

---

## ADR Document Anatomy

Every ADR follows an uncompromising, production-grade structure:

1. **Title & Identifier**: Unique numeric identifier (`ADR-XXX`) with an expressive slug.
2. **Status & Metadata**: Current status, date of ratification, deciders/stakeholders, and consults.
3. **Context**: Problem statement, clinical operational workflow requirements, regulatory constraints (DISHA, HIPAA, GDPR), and architectural tensions.
4. **Options Considered**: Deep comparison matrix of all evaluated technologies or architectural paradigms, highlighting explicit Pros and Cons.
5. **Decision**: Explicit, unambiguous statement of the chosen architecture and implementation strategy.
6. **Rationale**: Technical, operational, and clinical rationale explaining why the winning option outperformed alternatives.
7. **Consequences**:
   - **Positive Impacts**: Concrete engineering, operational, and UX gains.
   - **Negative Trade-offs**: Incurred technical debt, overhead, or performance costs.
   - **Mitigation Strategies**: Specific code patterns, testing gates, or architectural patterns neutralizing the trade-offs.
8. **Reconsideration Trigger**: Measurable technical or business conditions that mandate re-opening the architectural decision.

---

## Architecture Decision Index

| ID | Title | Date | Status | Authors / Deciders | Summary |
| :--- | :--- | :--- | :--- | :--- | :--- |
| [ADR-001](ADR-001-offline-first-sqlite.md) | **Offline-First Persistence via Drift SQLite Engine** | 2026-03-10 | **Accepted** | Core Architecture Team | Drift SQLite chosen over Realm, ObjectBox, Hive, and Firestore for schema migrations, strict ACID guarantees, and DISHA/HIPAA compliance. |
| [ADR-002](ADR-002-zero-hardcoded-tokens.md) | **Centralized Design Tokens & Enforced Theme Compliance Gate** | 2026-03-11 | **Accepted** | Frontend & UI/UX Governance | Enforce strict zero-hardcoded-color rules across screens using semantic tokens, guarded by automated CI unit test `theme_compliance_test.dart`. |
| [ADR-003](ADR-003-stateful-shell-navigation.md) | **GoRouter StatefulShellRoute for Multi-Branch State Preservation** | 2026-03-12 | **Accepted** | Client Navigation Team | Implement `StatefulShellRoute.indexedStack` across 5 primary branches with an independent top-bar clinic switcher without tab reloads. |
| [ADR-004](ADR-004-case-record-synthesis.md) | **Dynamic JSON Lineage & Backward-Compatible Case Record Schema** | 2026-03-13 | **Accepted** | Clinical Domain & Data Architecture | Hybrid relational SQLite + versioned JSON columns storing the 18-section homeopathic case record, preserving historical record immutability. |
| [ADR-005](ADR-005-multi-clinic-isolation.md) | **Active Clinic Tenancy Scoping & Cross-Clinic Aggregation** | 2026-03-14 | **Accepted** | Platform Architecture Team | Single local database multi-tenancy utilizing `clinic_id` filtering at the provider layer, maintaining strict partition while permitting aggregate practice analytics. |
| [ADR-006](ADR-006-encrypted-backup.md) | **AES-GCM 256-bit Encrypted Local Container Backup (`.cpbak`)** | 2026-03-15 | **Accepted — Not Implemented** | Security & Privacy Architecture | Decided: password-derived AES-GCM 256-bit encrypted ZIP containers with SHA-256 manifests and de-identification options. **Not built.** The shipped `.cpbak` container is an unencrypted ZIP (`BackupContainerService` hardcodes `isEncrypted: false` and uses a passwordless `ZipEncoder`); SHA-256 is used only as a pre-restore integrity checksum. See the correction note below. |

> **Correction note (verified against code at commit `8f1e8b9`).** ADR-006 is retained as the historical record of what was decided; it does not describe what ships today.
> There is no AES-GCM, PBKDF2, or passphrase anywhere in the backup path, and no encryption dependency in `pubspec.yaml`. A `.cpbak` can be opened with any unzip tool and contains the database as cleartext JSON plus media.
> The encryption that *is* implemented: the database at rest via SQLCipher AES-256 (`sqlcipher_flutter_libs`) with a 32-byte `Random.secure()` key held in `FlutterSecureStorage`, and a ZIP-level password applied by `ListExportService.encryptToZip` to CSV/XLSX list exports only — not to backups.
> Closing the gap between ADR-006 and the code is tracked as backup-confidentiality work; until then, treat `.cpbak` files as sensitive cleartext.

---

## Governance & Maintenance

- **Authoring**: To propose a new architecture decision, copy an existing ADR as a baseline, assign the next sequential integer identifier (`ADR-007+`), set status to `Proposed`, and submit a pull request with technical benchmarks and architectural justifications.
- **Review Cadence**: Architecture decisions undergo formal review during release planning milestones.
- **Verification**: Decisions accompanied by compliance tests (e.g. `theme_compliance_test.dart`) must remain green in CI pipelines across all commits.
