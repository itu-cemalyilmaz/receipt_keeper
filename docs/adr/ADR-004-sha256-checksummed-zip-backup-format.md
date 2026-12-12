# ADR-004: Versioned ZIP Backup Format with SHA-256 Integrity & AES-256-GCM Encryption

- **Status:** Accepted (Updated for `formatVersion: 2`)
- **Date:** 2026-12-13

## Context
Because Receipt Keeper is intentionally 100% offline with no cloud backend, users require a trustworthy mechanism to migrate or back up receipts, attached photos, and e-Archive PDF invoices across devices without risking silent corruption or unauthorized exposure when sharing backup files.

## Decision
Implement `BackupArchiveService` (offloaded to a background Dart `Isolate`) supporting two backward-compatible versioned `.zip` formats:

### `formatVersion: 1` (Standard Verified Archive)
1. `receipts.json`: Canonical UTF-8 JSON export of all receipt domain fields, primary image reference (`images/<id>.<ext>`), and extra attachments (`attachments/<id>_<i>.<ext>`).
2. `images/*` & `attachments/*`: Binary copies of all primary photos and extra photos/e-Archive PDFs.
3. `manifest.json`: Contains `formatVersion: 1`, `schemaVersion`, UTC `exportedAt`, record/media counts, and a `checksums` map storing **SHA-256 hex digests** for `receipts.json` and every archived asset.

### `formatVersion: 2` (Password-Encrypted Authenticated Envelope)
1. Wraps a complete verified `formatVersion: 1` ZIP inside `payload.enc` encrypted with **AES-256-GCM** using a 256-bit key derived from the user's password via **PBKDF2-HMAC-SHA256** (`100,000` iterations, random 16-byte salt, random 12-byte nonce).
2. Outer `manifest.json` records `formatVersion: 2`, `encrypted: true`, KDF/cipher parameters, Base64 `salt`, `nonce`, 16-byte GCM `mac`, and `payloadSha256`.

Exports write atomically via `.tmp` + `rename`. Imports validate `formatVersion`, verify outer SHA-256 (and decrypt + authenticate GCM tag for v2), and recompute every inner SHA-256 digest **before performing any Hive or filesystem write**, aborting immediately with typed exceptions (`BackupFormatException`, `BackupIntegrityException`, `BackupPasswordRequiredException`, `BackupDecryptionException`).

## Consequences
- **Positive:** Detects single-bit corruption or tampering before mutating live user data; provides strong authenticated confidentiality when users choose password protection; remains 100% backward-compatible with v1 backups and requires zero cloud infrastructure.
- **Trade-off:** Forgotten passwords cannot be recovered (inherent to zero-knowledge client-side encryption).
