# ADR-001: Offline-First Persistence with Hive CE and Domain/DTO Separation

- **Status:** Accepted
- **Date:** 2026-11-30

## Context
Receipt Keeper stores personal purchase receipts, invoice numbers, and warranty timelines. The original prototype coupled Flutter UI widgets directly to legacy `hive` v2 `HiveObject` models and non-reactive repository providers. Additionally, unmaintained `hive_generator ^2.0.1` failed dependency resolution under Dart 3.9+ (`build_runner ^2.5.4`).

## Decision
1. **Migrate to Hive CE (`hive_ce`, `hive_ce_flutter`, `hive_ce_generator`)** for actively maintained, zero-native-dependency local NoSQL storage compatible with Dart 3.9+.
2. **Isolate persistence DTOs (`ReceiptHiveModel`) from pure-Dart domain entities (`Receipt`)** via explicit `toDomain()` / `fromDomain()` mappers and an abstract `ReceiptRepository` contract.
3. **Preserve backward-compatible `@HiveField` indices (`0..5` untouched, `6..13` additive)** and track schema version metadata in a dedicated `app_meta` box.
4. **Expose reactive box watch streams** via `Stream.multi` into Riverpod `StreamProvider`s so UI updates immediately on any local mutation or backup restore.

## Consequences
- **Positive:** Domain logic (`WarrantyCalculator`, `ReceiptQueryEngine`, `ReceiptTextParser`) has zero Hive/Flutter imports and runs in milliseconds in pure-Dart unit tests; existing on-device Hive boxes migrate without data loss.
- **Trade-off:** Requires maintaining a small DTO mapper layer in `lib/data/local/receipt_hive_model.dart` when adding new receipt attributes.
