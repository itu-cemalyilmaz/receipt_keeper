# Receipt Keeper

An **offline-first, privacy-preserving Flutter application** for storing purchase receipts, tracking product warranty expiration dates, and scheduling local reminders — powered by on-device **Google ML Kit OCR** and **deterministic text parsing** with zero cloud or external LLM dependencies.

---

## Design Philosophy

Receipts contain sensitive financial, merchant, and personal purchase history. Receipt Keeper is intentionally architected around three principles:

1. **100% Offline-First & Privacy-Preserving:** All receipt metadata, photos, and OCR processing remain strictly on-device using local NoSQL storage (`Hive CE`) and on-device Google ML Kit — no backend servers, no telemetry, and no external API or LLM calls.
2. **Deterministic On-Device Document Processing:** Rather than relying on non-deterministic cloud LLMs, text extraction combines on-device OCR with deterministic spatial layout reconstruction and multi-locale rule-based parsing that can be unit-tested and benchmarked reproducibly.
3. **Clean Architecture & Verification:** Strict separation between domain logic, persistence adapters, Riverpod state management, and UI layers so core business rules (warranty date math, OCR parsing, reminder IDs, backup integrity) are pure Dart and verifiable via automated tests.

---

## Features & Project Status

### Implemented (`v1.2.0` — Phases 1 & 2 Complete)
- **Clean Layered Architecture:** Pure-Dart `domain/` layer (`Receipt`, `ReceiptCategory`, `WarrantyCalculator`, `ReceiptQueryEngine`, `AppSettings`, repository/service contracts) decoupled from Hive CE DTOs (`ReceiptHiveModel`), Riverpod controllers, and Flutter UI.
- **Full Offline CRUD & Transactional Cleanup:** Unified Add/Edit form (`ReceiptFormPage`), confirmation-guarded delete (`ReceiptActionsService`) that atomically removes Hive records, deletes managed photo files, and cancels scheduled reminders.
- **Rich Receipt Metadata & Summary Dashboard:** Tracks store name, category, amount & currency (`TRY`, `USD`, `EUR`, `GBP`), serial/invoice number, notes, and OCR text — with live warranty counters and active protected value grouped by currency.
- **Turkish-Aware Search, Filtering & Sorting:** Pure-Dart `ReceiptQueryEngine` supporting debounced accent-tolerant search across product, store, serial, notes, and OCR text, plus status/category filters and 4 sort modes.
- **Camera, Gallery & Pinch-to-Zoom Viewer:** Image compression on ingest (`LocalImageStorage`) and full-screen `InteractiveViewer` receipt zoom with missing-file recovery.
- **Bilingual EN/TR Localization & Material 3 Theming:** Complete ARB localization (`flutter_localizations` + `gen-l10n`), Light/Dark/System theme persistence, and configurable multi-tier reminder offsets (`30d` / `7d` / `1d`).
- **Timezone-Aware Deterministic Notifications:** `LocalNotificationScheduler` using `flutter_timezone`, deterministic 31-bit FNV-1a reminder IDs, past-date guards, Android 13+ & reboot-persistent receivers, and iOS `Darwin` config.
- **Automated Test Suite:** 28 passing unit, repository, storage, action, and widget tests.

### Planned Engineering Milestones
- **Phase 3 — Deterministic Spatial OCR Pipeline & Benchmarks:** Bounding-box row reconstruction, isolate-offloaded TR/EN parser with confidence scores, multi-tier reminder deep linking, and a 40+ receipt precision/recall/F1 benchmark suite.
- **Phase 4 — Data Integrity, CI/CD & Release:** Versioned ZIP/JSON backup & restore with SHA-256 checksums, 60+ automated tests with coverage, GitHub Actions CI, and Architecture Decision Records (`docs/adr/`).

> See the full technical audit, architecture blueprint, and phase checklist in [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md).

---

## Architecture Overview

```mermaid
flowchart TD
    UI["Presentation Layer (Material 3, GoRouter, EN/TR l10n)"]
    App["Application Layer (Riverpod Controllers & Providers)"]
    Domain["Domain Layer (Pure Dart: Receipt, WarrantyCalculator, SpatialLineReconstructor, ReceiptTextParser)"]
    Hive["Hive CE Repository (NoSQL Local Persistence)"]
    Media["Managed File Storage & SHA-256 ZIP Backup"]
    OCR["Google ML Kit Engine (On-Device Bounding-Box OCR)"]
    Notif["Local Notification Scheduler (Timezone-Aware, Multi-Tier)"]

    UI --> App
    App --> Domain
    App --> Hive
    App --> Media
    App --> OCR
    App --> Notif
    Hive -. implements .-> Domain
    Media -. implements .-> Domain
    OCR -. implements .-> Domain
    Notif -. implements .-> Domain
```

---

## Tech Stack

| Layer | Technology / Package | Role |
| :--- | :--- | :--- |
| **Framework & UI** | Flutter, Material 3 | Cross-platform mobile UI |
| **State & DI** | `flutter_riverpod` (`^2.6.1`) | Reactive state management and dependency injection |
| **Routing** | `go_router` (`^14.6.2`) | Declarative navigation (`/`, `/add`, `/detail/:id`) |
| **Local Storage** | `hive_ce` (`^2.10.0`), `hive_ce_flutter` (`^2.2.0`), `path_provider` (`^2.1.5`) | Offline NoSQL persistence with schema versioning |
| **Media & OCR** | `image_picker` (`^1.1.2`), `google_mlkit_text_recognition` (`^0.15.0`) | Image selection and on-device OCR engine |
| **Notifications** | `flutter_local_notifications` (`^17.2.4`), `timezone` (`^0.9.4`), `flutter_timezone` (`^4.1.0`) | Timezone-aware local warranty expiry reminders |
| **Utilities** | `intl` (`^0.20.2`), `uuid` (`^4.5.1`), `path` (`^1.9.1`), `meta` (`^1.16.0`) | Formatting, UUIDs, managed file paths, immutability |
| **Codegen & Testing** | `build_runner`, `hive_ce_generator`, `mocktail`, `flutter_lints` | TypeAdapter codegen, mocking, static analysis |

---

## Project Structure

```text
receipt_keeper/
├── docs/
│   └── DEVELOPMENT_PLAN.md              # Technical audit, target architecture & phased roadmap
├── lib/
│   ├── main.dart                        # Entry point (Hive CE & notification bootstrap)
│   ├── app.dart                         # MaterialApp & Riverpod router integration
│   ├── core/
│   │   ├── router/app_router.dart       # Hoisted GoRouter provider
│   │   └── utils/stable_hash.dart       # Deterministic 31-bit FNV-1a notification IDs
│   ├── domain/                          # Pure Dart — zero Flutter / Hive / ML Kit imports
│   │   ├── entities/                    # Receipt, WarrantyStatus
│   │   ├── repositories/                # ReceiptRepository, ImageStorage, NotificationScheduler, OcrEngine
│   │   └── services/                    # WarrantyCalculator (month-end & leap-year safe)
│   ├── data/                            # Concrete I/O & platform adapters
│   │   ├── local/                       # Hive CE init, ReceiptHiveModel DTO, HiveReceiptRepository
│   │   ├── storage/                     # LocalImageStorage (managed receipt_images/)
│   │   └── services/                    # LocalNotificationScheduler, MlKitOcrEngine
│   ├── application/                     # Riverpod DI providers & reactive streams
│   └── presentation/                    # Material 3 screens & safe image widget
├── test/
│   ├── core/                            # Deterministic hash tests
│   ├── domain/                          # Warranty calendar arithmetic tests
│   ├── data/                            # Hive CE repository & managed image storage tests
│   └── widget_test.dart                 # Reactive UI & form validation widget tests
└── pubspec.yaml
```

---

## Getting Started

### Prerequisites
- **Flutter SDK** (stable channel, tested on `3.35.5`)
- **Dart SDK:** `>=3.8.0 <4.0.0`
- **Android Toolchain:** Android SDK `35`, NDK `27.0.12077973`, Java `17`
- **iOS Toolchain (optional):** macOS, Xcode, CocoaPods

### Installation & Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/itu-cemalyilmaz/receipt_keeper.git
   cd receipt_keeper
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Regenerate Hive CE adapters (after DTO changes):**
   ```bash
   dart run build_runner build --delete-conflicting-outputs
   ```

4. **Run the app:**
   ```bash
   flutter run
   ```

---

## Platform Configuration

- **Android:** Configured with `compileSdk = 35`, `targetSdk = 35`, Java 17, core library desugaring (`desugar_jdk_libs:2.1.4`), `POST_NOTIFICATIONS`, `RECEIVE_BOOT_COMPLETED`, and reboot-persistent notification receivers.
- **iOS:** Configured with `NSCameraUsageDescription`, `NSPhotoLibraryUsageDescription`, and `Darwin` local notification initialization/permission requests.

---

## Static Analysis & Testing

```bash
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos lib test
flutter test
```

---

## Roadmap Summary

| Phase | Focus | Priority | Status |
| :--- | :--- | :---: | :---: |
| **Phase 1** | `hive_ce` migration, Clean Architecture refactor, reactive Riverpod, deterministic notifications & permissions, baseline tests | P0 | ✅ Completed |
| **Phase 2** | Unified Add/Edit, transactional delete, camera + zoomable viewer, expanded model, full-text search/filters, EN/TR `l10n`, Dark Mode | P1 | ✅ Completed |
| **Phase 3** | Spatial bounding-box OCR reconstruction, isolate-offloaded TR/EN parser, multi-tier deep-link reminders, 40+ receipt F1 benchmark | P2 | Planned |
| **Phase 4** | SHA-256 checksummed ZIP backup/restore, 60+ tests & coverage, GitHub Actions CI, ADRs, store-ready release hygiene | P3 | Planned |

---

## Author

**Cemal Yılmaz** — [github.com/itu-cemalyilmaz](https://github.com/itu-cemalyilmaz)
