# Receipt Keeper — Engineering Development Plan

> **Strategic Positioning:** Receipt Keeper is designed as a **100% offline-first, privacy-preserving mobile software engineering project** — deliberately avoiding external LLMs or cloud APIs. Instead of generative AI wrappers, the project demonstrates core Computer Science and Software Engineering fundamentals: **Clean Layered Architecture, SOLID design, deterministic on-device spatial OCR parsing, isolate concurrency, schema-versioned local persistence, cryptographic backup integrity, empirical parser benchmarking, and automated CI testing.**

---

## 1. Current Baseline & Technical Audit (`v1.0.0+1`)

The existing repository implements an initial Flutter MVP with basic list, add, and detail screens backed by Hive and Android local notifications. A full codebase, dependency, and static-analysis audit identified the following concrete issues to resolve first:

| Priority | Location | Finding | Engineering Impact | Remediation |
| :---: | :--- | :--- | :--- | :--- |
| **P0** | `pubspec.yaml` | `hive_generator ^2.0.1` conflicts with `build_runner ^2.5.4` under Dart 3.9+ (`flutter pub get` fails); legacy `hive` v2 is unmaintained | Fresh clones cannot resolve dependencies or regenerate adapters | Migrate to `hive_ce`, `hive_ce_flutter`, and `hive_ce_generator` |
| **P0** | `test/widget_test.dart:16` | Default counter template references non-existent `MyApp` (`dart analyze` compile error) | `flutter test` and CI fail immediately | Replace with proper unit, repository, widget, and flow test suites |
| **P0** | `lib/data/repositories/providers.dart`, `lib/features/receipt_list/receipt_list_page.dart:13` | Non-reactive `Provider<ReceiptRepository>` does not subscribe to Hive box changes | List and detail views do not update after mutations | Introduce reactive Riverpod `Notifier`/`AsyncNotifier` backed by repository streams |
| **P0** | `lib/services/notification_service.dart:17-39` | No past-date guard (`zonedSchedule` throws if `<7` days left); `tz.setLocalLocation` not set (defaults to UTC); deprecated `androidAllowWhileIdle`; non-deterministic `r.id.hashCode` used as Android `int32` notification ID; no `cancel()` method | Runtime crashes, wrong delivery timezone, unreliable notification cancellation across VM restarts | Build `NotificationScheduler` interface with `flutter_timezone`, past-date guard, `androidScheduleMode`, stable FNV-1a 31-bit notification IDs, and full cancel/reschedule support |
| **P0** | `android/app/src/main/AndroidManifest.xml`, `ios/Runner/Info.plist` | Missing Android 13+ `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, boot receivers, and runtime permission prompt; missing iOS `Darwin` settings and camera/photo usage descriptions | Notifications silently fail on Android 13+ and vanish after reboot; iOS crashes on media access | Add complete Android manifest permissions/receivers, runtime permission flow, and iOS `Info.plist` keys |
| **P1** | `lib/data/models/receipt.dart` | `HiveObject` storage entity leaks directly into UI layer; `DateTime(y, m + warrantyMonths, d)` overflows month-end dates (e.g., Jan 31 + 1 mo → Mar 3); `isExpired` and `daysLeft < 0` disagree on expiry day | Tight coupling to persistence library, incorrect warranty dates, inconsistent UI badges | Separate pure-Dart immutable `Receipt` domain entity from Hive DTO; implement month-end clamped `WarrantyCalculator` |
| **P1** | `lib/app.dart:12` | `GoRouter` instantiated inside `build()` | Navigation stack resets on widget rebuilds | Hoist `GoRouter` to a Riverpod `routerProvider` |
| **P1** | `lib/features/add_receipt/add_receipt_page.dart` | `_titleCtrl` never disposed; silent no-op when purchase date is unselected; `ImagePicker` temp cache path persisted directly; `notes` field unused | Memory leak, poor form UX, images lost when OS clears cache | Add `dispose()`, explicit validation feedback, permanent app-managed image storage, and `notes` input |
| **P1** | `lib/features/receipt_detail/receipt_detail_page.dart:24` | `Image.file(...)` has no existence check or `errorBuilder`; `notes` not displayed | Unhandled UI error if backing file is missing | Build safe `ReceiptImageView` widget with fallback and full-screen zoom |
| **P1** | `lib/services/ocr_service.dart` | Implemented wrapper is unused and never closed (`dispose()`) | Unused ML Kit binary weight and incomplete product capability | Wire into full deterministic spatial OCR & parsing pipeline with proper lifecycle management |
| **P2** | Codebase-wide | Mixed Turkish code comments, hardcoded Turkish UI strings, `com.example.receipt_keeper` application ID | Reduces international readability for public open-source review | Standardize code, comments, and docs to English; add full EN/TR localization via `gen-l10n` |

---

## 2. Target Software Architecture

Refactoring from the flat prototype to a **Clean Layered Architecture** makes every business rule (warranty math, OCR layout reconstruction, deterministic parsing, backup checksums, notification ID generation) pure Dart and testable without Flutter or platform channels.

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── l10n/                            # ARB localization files (EN & TR)
│   ├── router/
│   │   └── app_router.dart              # Riverpod-managed GoRouter + deep links
│   ├── theme/
│   │   └── app_theme.dart               # Material 3 Light / Dark themes
│   └── utils/
│       └── stable_hash.dart             # Deterministic FNV-1a 31-bit hash for notification IDs
├── domain/                              # Pure Dart — zero Flutter / Hive / ML Kit imports
│   ├── entities/
│   │   ├── receipt.dart                 # Immutable domain entity
│   │   ├── receipt_category.dart        # Typed enum (Electronics, Appliances, etc.)
│   │   ├── warranty_status.dart         # Active / ExpiringSoon / Expired + remaining days
│   │   ├── ocr_document.dart            # Platform-agnostic OCR blocks/lines + bounding boxes
│   │   └── parsed_receipt.dart          # Extracted fields with per-field confidence scores
│   ├── repositories/
│   │   ├── receipt_repository.dart      # Abstract persistence contract
│   │   ├── image_storage.dart           # Abstract media lifecycle contract
│   │   ├── ocr_engine.dart              # Abstract OCR engine contract
│   │   └── notification_scheduler.dart  # Abstract reminder scheduling contract
│   └── services/
│       ├── warranty_calculator.dart     # Leap-year & month-end safe calendar arithmetic
│       ├── spatial_line_reconstructor.dart  # Bounding-box row clustering algorithm
│       └── receipt_text_parser.dart     # Deterministic TR/EN receipt field parser
├── data/                                # Concrete adapters & I/O implementations
│   ├── local/
│   │   ├── hive_init.dart               # Schema-versioned Hive CE bootstrap
│   │   ├── receipt_hive_model.dart      # @HiveType DTO + domain mappers
│   │   └── hive_receipt_repository.dart # Reactive watch() + CRUD implementation
│   ├── storage/
│   │   ├── local_image_storage.dart     # Permanent compressed storage + orphan cleanup
│   │   └── backup_archive_service.dart  # Versioned ZIP + JSON + SHA-256 checksums
│   └── services/
│       ├── mlkit_ocr_engine.dart        # Google ML Kit -> OcrDocument adapter
│       └── local_notification_scheduler.dart
├── application/                         # Riverpod controllers & dependency injection
│   ├── providers/
│   │   └── core_providers.dart
│   ├── receipt_list/
│   │   ├── receipt_filter_state.dart    # Search query, status, category, sort criteria
│   │   └── receipt_list_controller.dart
│   ├── receipt_form/
│   │   └── receipt_form_controller.dart # Save/Edit + OCR isolate trigger + atomic media ops
│   └── settings/
│       └── settings_controller.dart     # Theme, locale (EN/TR), reminder lead days
└── presentation/
    ├── receipt_list/
    ├── receipt_form/                    # Unified Add & Edit workflow
    ├── receipt_detail/
    ├── settings/
    └── widgets/                         # Shared status badges, safe image viewer, empty states
```

---

## 3. Phased Engineering Roadmap

### Phase 1 — Stabilization, Clean Architecture & Platform Foundations (P0) — ✅ Completed
**Goal:** Establish a zero-warning, fully compiling, cleanly layered foundation that works reliably on modern Dart/Flutter toolchains.

- [x] **Dependency modernization:** Migrate `hive` / `hive_flutter` / `hive_generator` to `hive_ce` / `hive_ce_flutter` / `hive_ce_generator`; add `flutter_timezone`, `path`, and `meta`. Verify clean `flutter pub get` and `build_runner`.
- [x] **Clean Architecture refactor:**
  - Introduce pure-Dart `domain/` entities and repository/service abstractions (`Receipt`, `ReceiptRepository`, `ImageStorage`, `NotificationScheduler`, `OcrEngine`).
  - Move Hive annotations into `ReceiptHiveModel` DTO with explicit `toDomain()` / `fromDomain()` mappers and schema metadata.
  - Wire concrete implementations via Riverpod providers (`core_providers.dart`).
- [x] **Reactive state & routing:**
  - Implement reactive `receiptListStreamProvider` subscribing to Hive watch events.
  - Move `GoRouter` out of `build()` into `appRouterProvider`.
- [x] **Deterministic calendar & notification engine:**
  - Implement `WarrantyCalculator` with month-end clamping (`Jan 31 + 1m → Feb 28/29`) and day-granular status calculation (`active`, `expiringSoon`, `expired`).
  - Implement deterministic 31-bit FNV-1a notification ID derivation (`receiptId` + `reminderTier`) — eliminating `String.hashCode` instability.
  - Add `flutter_timezone` local zone setup, past-date guard, `androidScheduleMode`, `cancelReminders()`, Android 13+ `POST_NOTIFICATIONS` + `RECEIVE_BOOT_COMPLETED` receivers, and iOS `Darwin` / `Info.plist` permissions.
- [x] **Atomic media storage & form hygiene:**
  - Copy picked images into `ApplicationDocumentsDirectory/receipt_images/<uuid>_<ts>.jpg`, add `dispose()` on controllers, show explicit validation errors, and add `errorBuilder` fallback on image widgets.
- [x] **Baseline test recovery:** Fix `test/widget_test.dart` and add unit & repository tests for `WarrantyCalculator`, `stableNotificationId`, `HiveReceiptRepository`, and `LocalImageStorage`.

**Definition of Done:**
- `flutter pub get`, `dart analyze --fatal-infos`, and `flutter test` pass with zero errors or warnings.
- Adding or deleting a receipt updates the list immediately without restart.
- Saving an already-expired or `<7`-day receipt never throws a scheduling exception.

---

### Phase 2 — Complete Offline-First CRUD, Search & Internationalization (P1) — ✅ Completed
**Goal:** Deliver a polished, complete daily-use mobile experience.

- [x] **Unified Add/Edit & Transactional Delete:**
  - Share `ReceiptFormPage` for both creating and editing receipts, re-scheduling notifications cleanly on updates.
  - Confirmation-guarded delete that atomically removes the Hive record, deletes the stored image file, and cancels all scheduled reminders.
- [x] **Expanded Receipt Domain Model (backward-compatible Hive field indices):**
  - Connect existing `notes` field (`@HiveField(5)`) to form and detail views.
  - Add optional fields: `storeName`, `category` (`ReceiptCategory`), `amount`, `currency`, `serialNumber`, `extractedOcrText` (indexed for search), and `createdAt` / `updatedAt` timestamps.
- [x] **Media & Visual Experience:**
  - Bottom sheet picker supporting both **Camera** and **Gallery**, with image resizing/compression to bound storage growth.
  - Full-screen pinch-to-zoom receipt viewer (`InteractiveViewer`) with missing-file recovery state.
  - Summary header cards showing active warranties, expiring soon (`≤30 days`), expired count, and total protected value grouped by currency.
- [x] **Search, Filtering & Sorting:**
  - Debounced full-text search across title, store name, notes, serial number, and stored OCR text.
  - Status filter chips (`All`, `Active`, `Expiring Soon`, `Expired`), category filter, and sorting (expiry date, purchase date, amount, title).
- [x] **Bilingual Localization (EN / TR) & Theming:**
  - Full `flutter_localizations` + ARB (`app_en.arb`, `app_tr.arb`) support with locale-aware date/currency formatting (`intl`).
  - Material 3 Light, Dark, and System theme modes persisted in settings.
  - Standardize all source comments, identifiers, and commit messages to clean English.

**Definition of Done:**
- Full CRUD lifecycle works end-to-end with zero orphaned files or dangling notifications.
- App switches seamlessly between English and Turkish UI and Light/Dark themes.

---

### Phase 3 — Deterministic On-Device Spatial OCR & Parsing Pipeline (P2) — ✅ Completed
**Goal:** Build the technical centerpiece of the project — a **non-LLM, 100% on-device, empirically benchmarked document parsing pipeline** powered by Google ML Kit and pure-Dart algorithms.

- [x] **Spatial OCR Adapter (`MlKitOcrEngine`):**
  - Extract full `RecognizedText` hierarchy (`TextBlock` → `TextLine` → `boundingBox` coordinates) into platform-agnostic `OcrDocument` objects.
  - Manage `TextRecognizer` lifecycle via Riverpod `ref.onDispose`.
- [x] **Spatial Line Reconstruction Algorithm (`SpatialLineReconstructor`):**
  - Thermal receipts align item labels on the left and totals/prices on the right; raw OCR text frequently splits columns across unrelated lines.
  - Implement a vertical-overlap / Y-centroid clustering algorithm that groups horizontally separated `TextLine` bounding boxes onto the same logical row and orders tokens left-to-right.
- [x] **Deterministic Multi-Locale Receipt Parser (`ReceiptTextParser` running in a background `Isolate`):**
  - **OCR Noise Normalization:** Context-aware substitution in numeric/date spans (e.g., `O→0`, `l/I→1`, `S→5`, comma/dot decimal disambiguation).
  - **Date Extractor:** Supports `DD.MM.YYYY`, `DD/MM/YYYY`, `YYYY-MM-DD`, and TR/EN month names; filters out invalid/future dates and ranks candidates near keywords (`TARİH`, `DATE`, `FATURA TARİHİ`).
  - **Total Amount & Currency Extractor:** Detects `GENEL TOPLAM`, `TOPLAM`, `TOTAL`, `GRAND TOTAL`, `KDV DAHİL`, `TL/₺/TRY/USD/EUR/GBP` with spatial right-column association and subtotal/tax disambiguation.
  - **Merchant Extractor:** Scores top-region header lines while excluding tax office IDs, addresses, phone numbers, and boilerplate (`FİŞ`, `E-ARŞİV`, `RECEIPT`, `INVOICE`).
  - **Warranty Period Extractor:** Detects explicit warranty phrases (`24 AY GARANTİ`, `2 YIL GARANTİ`, `1 YEAR WARRANTY`, Turkish suffixes like `GARANTİSİ`).
  - **Per-Field Confidence Scoring (`0.0–1.0`):** Pre-fills the form with visual confidence indicators and lets the user review/override raw OCR text before saving.
- [x] **Multi-Tier Reminders & Notification Deep Linking:**
  - Configurable reminder lead days (`30`, `7`, and `1` day before expiry) in Settings.
  - Tapping a notification opens `/detail/:id` directly (including cold-start launch).
- [x] **Empirical Evaluation Benchmark (`test/benchmarks/ocr_parser_benchmark_test.dart`):**
  - Curated dataset of **42 anonymized TR & EN receipt OCR fixtures** with JSON ground-truth labels (`test/benchmarks/fixtures/receipt_corpus.json`).
  - Computes **Field-Level Precision, Recall, F1-Score**, and **Mean/P95 Parse Latency (ms)** on every `flutter test` run, documented in [`docs/BENCHMARKS.md`](BENCHMARKS.md).

**Definition of Done:**
- All parsing runs off the UI isolate with zero frame drops.
- Automated benchmark suite executes in `flutter test` and achieves documented, reproducible F1 metrics across the 40+ fixture corpus without any cloud or LLM calls.

---

### Phase 4 — Data Integrity, Backup Engineering, Testing, ADRs & Public Release (P3) — ✅ Completed
**Goal:** Bring the repository to production-grade reliability, documentation, and release readiness.

- [x] **Checksummed Portable Backup & Restore (`BackupArchiveService`):**
  - Exports receipts metadata (`receipts.json`) + receipt images atomically into a versioned `.zip` archive alongside `manifest.json` containing schema version, record count, and **SHA-256 checksums** for every archived file.
  - Import pipeline with schema compatibility checks, SHA-256 tamper/corruption verification prior to any local write, and user-selectable conflict policy (`skipExisting` vs `overwriteExisting`).
  - Single-receipt sharing (warranty summary + photo via `share_plus`).
- [x] **Orphan Media Garbage Collection:**
  - Startup and manual integrity sweep (`LocalImageStorage.purgeOrphanedImages`) detecting and safely cleaning unreferenced files in `receipt_images/`.
- [x] **Comprehensive Test Suite (61 Automated Tests + `lcov` Coverage):**
  - Unit tests: `WarrantyCalculator`, `stableNotificationId`, `ReceiptQueryEngine`, `SpatialLineReconstructor`, `ReceiptTextParser`, `BackupArchiveService` (round-trip, SHA-256 tamper rejection, schema mismatch, conflict policies).
  - Repository & controller tests: `HiveReceiptRepository`, `HiveSettingsRepository`, `LocalImageStorage`, `ReceiptActionsService`, `SettingsController`.
  - Widget & flow tests: List search/filtering, form validation, edit hydration, confirmation-guarded delete, notification deep linking, settings theme/locale/orphan cleanup, and missing-image resilience.
- [x] **CI/CD Pipeline (`.github/workflows/ci.yml`):**
  - Automated checks on every push/PR: `dart format --set-exit-if-changed`, `dart analyze --fatal-infos`, `flutter test --coverage`, coverage artifact upload, and Android debug APK build.
- [x] **Engineering Documentation & ADRs (`docs/adr/`):**
  - `ADR-001`: Offline-First Persistence with Hive CE and Domain/DTO Separation
  - `ADR-002`: Deterministic Spatial OCR Parsing vs. Cloud LLMs (Privacy, Latency, Reproducibility)
  - `ADR-003`: Stable Deterministic Notification IDs and Timezone-Aware Scheduling
  - `ADR-004`: Versioned ZIP Backup Format with SHA-256 Integrity Verification
- [x] **Release & Public GitHub Polish:**
  - Replaced `com.example.receipt_keeper` with `dev.cemalyilmaz.receiptkeeper`, added ML Kit & notification R8/ProGuard rules (`android/app/proguard-rules.pro`), updated `README.md` with CI badge, empirical benchmark table, ADRs, and MIT `LICENSE`.

---

## 4. Planned Dependency Changes

| Action | Package | Purpose | Phase |
| :--- | :--- | :--- | :---: |
| **Replace** | `hive`, `hive_flutter`, `hive_generator` → `hive_ce`, `hive_ce_flutter`, `hive_ce_generator` | Dart 3.9+ compatibility, active maintenance, `build_runner` fix | Phase 1 |
| **Add** | `flutter_timezone` | Accurate device IANA timezone resolution for scheduled reminders | Phase 1 |
| **Add** | `path` | Cross-platform path composition for managed image storage | Phase 1 |
| **Add** | `flutter_localizations` (SDK) | Bilingual EN/TR localization (`gen-l10n`) | Phase 2 |
| **Add** | `archive`, `crypto`, `file_picker` | Versioned ZIP backup/restore with SHA-256 checksum verification | Phase 4 |
| **Add** | `share_plus` *(optional: `pdf`)* | Exporting/sharing individual receipts and warranty summaries | Phase 4 |
| **Add (dev)** | `mocktail` | Clean mocking of `OcrEngine`, `NotificationScheduler`, and repositories in tests | Phase 1 |

---

## 5. Technical Risks & Mitigations

| Risk | Mitigation |
| :--- | :--- |
| **Hive schema evolution breaking existing boxes** | Never renumber existing `@HiveField` indices; store explicit schema version in a metadata box; test DTO round-trips and migration paths in CI. |
| **OEM aggressive battery killers (Android)** | Use `AndroidScheduleMode.inexactAllowWhileIdle` (or permission-checked exact alarms), register `ScheduledNotificationBootReceiver`, and reconcile pending reminders on app startup. |
| **Receipt layout variability in deterministic OCR** | Combine spatial row reconstruction with weighted multi-candidate scoring and confidence scores; always present extracted fields for human confirmation instead of blind auto-save. |
| **Large camera images bloating local storage & backups** | Resize/compress imported photos on ingest (e.g., max 1600px, quality 82) and run transactional + startup orphan file cleanup. |
| **Cross-platform `dart:io` leakage** | Encapsulate all filesystem access behind `ImageStorage` and `BackupArchiveService` interfaces in `data/`. |
