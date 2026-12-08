# Security Policy

ClinicPilot stores **patient health information** — names, phone numbers, ages,
conditions and payment history. Security issues in this project can expose real
people's medical data, so they are treated seriously.

## Reporting a vulnerability

**Do not open a public issue for a security vulnerability.**

Report privately through GitHub's
[Security Advisories](https://github.com/mdsaif45/ClinicPilot/security/advisories/new)
form. If that is unavailable, contact the maintainer directly through their GitHub
profile.

Please include:

- What the issue is and roughly how severe you think it is
- Steps to reproduce, or a proof of concept
- Affected version or commit
- Anything you know about real-world impact

**Never include real patient data in a report.** Use fabricated records to
demonstrate the problem.

### What to expect

| | |
|---|---|
| Acknowledgement | within 7 days |
| Initial assessment | within 14 days |
| Fix or mitigation plan | communicated once assessed |

This is a small project maintained alongside clinical practice, so response times are
best-effort rather than contractual. You will get an honest status either way.

Please give a reasonable window for a fix before disclosing publicly. Credit is given
in the release notes unless you prefer otherwise.

## Supported versions

Only the latest release receives security fixes.

| Version | Supported |
|---|---|
| Latest release | Yes |
| Everything earlier | No |

## Security model

Understanding what this app does and does not protect against.

*Verified against code on 2026-12-08 (commit `8f1e8b9`). If you change a security
control, change this section in the same PR.*

### How data is stored

- All data lives in a **local SQLite database on the device**, via Drift
- There is **no server and no account.** Patient data is transmitted off-device only
  if the doctor explicitly configures a cloud backup connector (Google Drive, WebDAV
  or a local folder), which is opt-in and off by default
- The database file sits in the app's private storage directory, protected by the
  Android application sandbox
- The database **is encrypted at rest** with **SQLCipher AES-256**
  (`sqlcipher_flutter_libs`). The 32-byte key is generated with `Random.secure()` and
  held in `FlutterSecureStorage` (Android Keystore / iOS Keychain). On Android the app
  runs `PRAGMA cipher_version` at open and **refuses to open the database** if the
  linked library is not SQLCipher

Practical consequence: on a non-rooted, screen-locked, modern Android device, other
apps cannot read the database. On a **rooted device**, or one without a screen lock,
those guarantees weaken — an attacker with root may be able to reach the Keystore-held
key material.

### What is protected, and what is not

| Artifact | Protection |
|---|---|
| Database at rest | **Encrypted** — SQLCipher AES-256, key in secure storage |
| App access | **PIN or biometric lock** with inactivity timeout |
| `.cpbak` backup container | **NOT encrypted** — see below |
| CSV / XLSX list export | Optional **ZIP password** (`ListExportService.encryptToZip`) |
| Media attachments (clinical photos) | Not encrypted; stored as files in app storage |
| PDF receipts and prescriptions | Not encrypted; leave the sandbox via the share sheet |

**The database key is independent of the app lock.** The SQLCipher key is a random
value held in secure storage; it is *not* derived from the PIN or from biometrics.
Turning the app lock off does not decrypt the database, and the app lock is not what
protects the key — the OS keystore is. These are two separate controls.

### ⚠️ Backup containers are not encrypted

The `.cpbak` backup container is a **plain ZIP archive**. It contains the full patient
database as gzip'd JSON, in cleartext, plus any media attachments.
`BackupContainerService` writes `isEncrypted: false` and applies no cipher; the
SHA-256 checksum it stores is an **integrity** check verified before restore, and
provides no confidentiality.

**Anyone who obtains a `.cpbak` file can read every patient record in it with a
standard unzip tool.** Treat a backup file as being exactly as sensitive as the
database itself, and store it accordingly.

This is a known gap, tracked as **TD-00** in
[`docs/project/progress.md`](docs/project/progress.md). Earlier versions of this
project's documentation described `.cpbak` as AES-GCM encrypted; that was never
implemented, and the claim has been removed. See
[`ADR-006`](docs/decisions/ADR-006-encrypted-backup.md) for the original decision and
its implementation status.

### Current limitations

Known and accepted for the current stage. These are not vulnerabilities to report —
they are documented gaps:

- **Backup containers are unencrypted** (above). The single largest exposure.
- **CSV export writes plaintext** to shared storage unless the optional ZIP password
  is used. Exported files leave the app sandbox.
- **PDF receipts and prescriptions** shared through the system share sheet leave the
  sandbox and are handled by the receiving app.
- **The entitlement/licensing system is honor-system.** The config-signing HMAC key
  ships inside the binary (obfuscated only), and Pro activation trusts a user-typed
  UPI reference with no server verification. Licence bypass is **out of scope** for
  security reports — it exposes no patient data.
- **Release signing depends on a local `key.properties`.** When that file is absent
  the Gradle config falls back to debug signing, so a build made without the release
  keystore is debug-signed. See
  [`docs/project/release-signing.md`](docs/project/release-signing.md).

### In scope for reports

- SQL injection through any user-supplied input
- Paths that leak patient data outside the app sandbox
- Weaknesses in the SQLCipher key generation, storage or lifecycle
- Bypasses of the PIN / biometric app lock
- Data loss or corruption in a schema migration
- Exported or logged data containing information it should not
- Dependency vulnerabilities with a realistic exploit path in this app

### Out of scope

- Physical access to an unlocked device
- Rooted or jailbroken devices
- Attacks requiring the user to install a malicious app with elevated permissions
- The absence of features already listed under **Current limitations**
- Subscription or licence bypass (no patient data is exposed by it)
- Reports generated by automated scanners with no demonstrated impact

## For clinicians using this app

If you are using ClinicPilot in practice:

- **Enable a screen lock and device encryption**, and turn on the app's own **PIN or
  biometric lock** in Settings. The database itself is encrypted at rest.
- **Back up regularly**, and store backups somewhere safe. **Backup files are not
  encrypted** — a `.cpbak` archive or a plain CSV export contains your patients'
  records in readable form. Keep them off shared drives and messaging apps, and use
  the password option when exporting a list.
- **Cloud backup is opt-in.** If you connect Google Drive or WebDAV, your patient
  data leaves the device in that unencrypted container form. Consider whether that is
  appropriate for your practice before enabling it.
- **Wipe the device before disposal or resale**, and delete any backup files you have
  copied elsewhere.
- You remain responsible for compliance with local medical data regulations,
  including India's **Digital Personal Data Protection Act, 2023** where applicable.
  This software is a tool; it does not make your practice compliant on its own.
