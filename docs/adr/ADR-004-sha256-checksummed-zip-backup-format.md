# ADR-004: Versioned ZIP Backup Format with SHA-256 Integrity Verification

- **Status:** Accepted
- **Date:** 2026-11-30

## Context
Because Receipt Keeper is intentionally 100% offline with no cloud backend, users require a trustworthy mechanism to migrate or back up receipts and attached photos across devices without risking silent file corruption or partial restores.

## Decision
Implement `BackupArchiveService` producing a portable, self-contained `.zip` archive with three components:
1. `receipts.json`: Canonical UTF-8 JSON export of all receipt domain fields and relative image references (`images/<id>.<ext>`).
2. `images/*`: Binary copies of all existing attached receipt photos.
3. `manifest.json`: Contains `formatVersion`, `schemaVersion`, UTC `exportedAt`, record/image counts, and a `checksums` map storing **SHA-256 hex digests** for `receipts.json` and every archived image.

Exports write atomically via `.tmp` + `rename`. Imports validate `formatVersion` and recompute **every SHA-256 digest before performing any Hive or filesystem write**, aborting immediately with `BackupIntegrityException` on mismatch. Users choose between `skipExisting` and `overwriteExisting` conflict policies on restore.

## Consequences
- **Positive:** Detects single-bit corruption or tampering before mutating live user data; portable across Android and iOS; requires zero server infrastructure.
- **Trade-off:** Archives are unencrypted at rest (relying on OS filesystem/transfer channel protection); password-based AES-GCM encryption can be layered cleanly as `formatVersion: 2` in the future.
