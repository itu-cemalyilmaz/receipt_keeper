# Receipt Keeper

[![CI](https://github.com/itu-cemalyilmaz/receipt_keeper/actions/workflows/ci.yml/badge.svg)](https://github.com/itu-cemalyilmaz/receipt_keeper/actions/workflows/ci.yml)
[![Release CD](https://github.com/itu-cemalyilmaz/receipt_keeper/actions/workflows/release.yml/badge.svg)](https://github.com/itu-cemalyilmaz/receipt_keeper/actions/workflows/release.yml)
[![GitHub Release](https://img.shields.io/github/v/release/itu-cemalyilmaz/receipt_keeper?color=0F766E&label=Download%20APK)](https://github.com/itu-cemalyilmaz/receipt_keeper/releases/latest)
[![License: MIT](https://img.shields.io/badge/License-MIT-teal.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.35%2B-02569B.svg)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.8%2B-0175C2.svg)](https://dart.dev)

An **offline-first, privacy-preserving Flutter application** for storing purchase receipts, e-Archive PDFs, and product warranty dates — powered by on-device **Google ML Kit OCR**, **2D spatial layout reconstruction**, **in-app receipt scan preprocessing**, **A4 warranty PDF generation**, and **AES-256-GCM / SHA-256 verified portable backups** with zero cloud or external LLM dependencies.

> **Try it without building:** Download the prebuilt release Android APK (+ `SHA256SUMS.txt`) directly from [**GitHub Releases**](https://github.com/itu-cemalyilmaz/receipt_keeper/releases/latest).

---

## Visual Walkthrough

<p align="center">
  <img src="docs/screenshots/demo.gif" alt="Receipt Keeper Animated Walkthrough" width="240" />
</p>

| Branded Splash | Receipt Vault & Summary | Warranty Detail & e-Archive PDF | Scan Editor & OCR Form | Dark Mode & Encrypted Backup |
| :---: | :---: | :---: | :---: | :---: |
| <img src="docs/screenshots/01_splash.png" alt="Splash Screen" width="160" /> | <img src="docs/screenshots/02_home_vault.png" alt="Home Vault" width="160" /> | <img src="docs/screenshots/03_detail_warranty.png" alt="Warranty Detail" width="160" /> | <img src="docs/screenshots/04_receipt_form.png" alt="Edit Receipt & OCR" width="160" /> | <img src="docs/screenshots/05_settings_dark.png" alt="Dark Settings" width="160" /> |

---

## Design Philosophy

Receipts contain sensitive financial, merchant, and personal purchase history. Receipt Keeper is deliberately engineered around three principles:

1. **100% Offline-First & Privacy-Preserving:** All receipt records, managed photos, and OCR processing remain strictly on-device (`Hive CE` + on-device Google ML Kit) — no backend servers, no telemetry, and no external API or LLM calls.
2. **Deterministic On-Device Document Processing:** Rather than outsourcing extraction to non-deterministic cloud LLMs, Receipt Keeper combines ML Kit bounding-box OCR with a pure-Dart spatial row reconstructor and multi-locale rule-based parser evaluated continuously via an automated 42-receipt benchmark.
3. **Clean Architecture & Verifiable Engineering:** Strict separation between pure-Dart `domain/` logic, `data/` adapters, `application/` Riverpod controllers, and `presentation/` UI layers enables **72 automated tests** (unit, repository, crypto/backup tamper detection, PDF/image processing, widget, deep-link, OCR F1 benchmark, and runtime performance benchmarks) enforced in GitHub Actions CI.

---

## Key Capabilities (`v2.1.0`)

- **Custom Branded Launch Experience:** Custom adaptive launcher icon, Android 12+ / iOS native splash screen, and a smooth animated branded entry (`SplashPage`) with non-blocking deferred startup initialization.
- **Clean Layered Architecture:** Pure-Dart `domain/` layer (`Receipt`, `ReceiptCategory`, `WarrantyCalculator`, `ReceiptQueryEngine`, `SpatialLineReconstructor`, `ReceiptTextParser`, `AppSettings`, repository/service contracts) decoupled from Hive CE DTOs (schema v3), Riverpod providers, and Flutter UI.
- **In-App Receipt Scan Preprocessor & Spatial OCR (Zero LLM):** Rotate (`90°`), auto-trim outer margins, and apply high-contrast grayscale sharpening in a background `Isolate` (`ReceiptImageProcessor` / `ReceiptScanEditorPage`), then run `MlKitOcrEngine` bounding-box OCR → `SpatialLineReconstructor` → `ReceiptTextParser` with per-field confidence scores (`0–100%`).
- **Multi-Document & e-Archive PDF Attachments:** Attach multiple warranty photos and e-Archive `.pdf` invoices to any receipt; all attachments are persisted in managed storage, backed up with SHA-256 checksums, and cleaned up atomically on edit/delete.
- **Shareable A4 Warranty PDF Export:** Generates a clean, offline A4 warranty summary PDF (including embedded receipt photo) in a background `Isolate` (`WarrantyPdfService`) for service claims and sharing.
- **Full Offline CRUD & Performance Engineering:** Unified Add/Edit form, display-scaled `cacheHeight` image decoding, locale-cached formatters (`AppFormatters`), scoped Riverpod `.select(...)` rebuilds, and confirmation-guarded transactional delete.
- **Month-End & Leap-Year Safe Warranty Engine:** Pure-Dart `WarrantyCalculator` clamping month-end expirations (`Jan 31 + 1 mo → Feb 28/29`, `Feb 29 + 12 mo → Feb 28`) with DST-safe UTC calendar day counting.
- **Turkish-Aware Full-Text Search, Filters & Portfolio Summary:** Single-pass accent-tolerant search across product, store, serial number, notes, and stored OCR transcripts, plus status/category filters, 4 sort modes, and active protected value grouped by currency (`TRY`, `USD`, `EUR`, `GBP`).
- **Multi-Tier Notifications & Deep Linking:** Lazy 10-year timezone-aware reminders (`30d` / `7d` / `1d` before expiry) using deterministic 31-bit FNV-1a IDs (`stableNotificationId`), Android 13+ / reboot-persistent receivers, iOS `Darwin` support, and foreground + cold-start deep links directly to `/detail/:id`.
- **SHA-256 Verified & AES-256-GCM Encrypted Backups:** Isolate-offloaded `.zip` export/restore supporting both standard SHA-256 verified archives (`formatVersion: 1`) and PBKDF2-HMAC-SHA256 + AES-256-GCM password-encrypted envelopes (`formatVersion: 2`), plus startup/manual orphan media garbage collection.
- **Bilingual EN/TR Localization, Material 3 Theming & Automated Release CD:** Complete ARB localization (`gen-l10n`), Light/Dark/System themes, pinch-to-zoom receipt viewer (`InteractiveViewer`), GitHub Actions CI, and tag-triggered Release APK CD (`.github/workflows/release.yml`).

---

## Architecture Overview

```mermaid
flowchart TD
    UI["Presentation Layer (Material 3, GoRouter, EN/TR l10n)"]
    App["Application Layer (Riverpod Controllers, Isolate OCR Pipeline)"]
    Domain["Domain Layer (Pure Dart: Receipt, WarrantyCalculator, ReceiptQueryEngine, SpatialLineReconstructor, ReceiptTextParser)"]
    Hive["Hive CE Repositories (NoSQL Local Persistence, Schema v3)"]
    Media["LocalImageStorage & BackupArchiveService (SHA-256 / AES-256-GCM)"]
    OCR["MlKitOcrEngine (On-Device 2D Bounding-Box OCR)"]
    Notif["LocalNotificationScheduler (FNV-1a IDs, Timezone, Deep Links)"]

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

### Architecture Decision Records (ADRs)
- [ADR-001: Offline-First Persistence with Hive CE and Domain/DTO Separation](docs/adr/ADR-001-offline-first-hive-ce-and-clean-architecture.md)
- [ADR-002: Deterministic Spatial OCR Parsing over Cloud LLMs](docs/adr/ADR-002-deterministic-spatial-ocr-over-cloud-llms.md)
- [ADR-003: Deterministic Notification IDs and Timezone-Aware Scheduling](docs/adr/ADR-003-deterministic-notification-ids-and-timezones.md)
- [ADR-004: Versioned ZIP Backup Format with SHA-256 Integrity Verification](docs/adr/ADR-004-sha256-checksummed-zip-backup-format.md)

---

## Empirical OCR Parser Benchmark

Evaluated automatically inside `flutter test` on **42 anonymized Turkish & English receipt fixtures** (including scrambled two-column spatial bounding-box layouts, noisy thermal OCR typos, next-line totals, expiry-date distractors, and true-negative missing-field cases). See full methodology, error analysis, and threats to validity in [docs/BENCHMARKS.md](docs/BENCHMARKS.md).

| Extracted Field | TP | FP | FN | Precision | Recall | F1-Score |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Merchant / Store** | 42 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Purchase Date** | 42 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Total Amount (±0.01)** | 41 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Currency** | 41 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Warranty Period** | 30 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Serial / Invoice No.** | 31 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Macro Average** | — | — | — | **100.0%** | **100.0%** | **100.0%** |

- **Mean Parse Latency:** `298.1 μs` (`~0.30 ms`) / receipt warmed (pure Dart, offloaded to a background `Isolate` in production)
- **Cloud / LLM Calls:** `0`

### Runtime & Optimization Benchmarks (Before `ad6cba1` vs. After `v2.1.0`)

Reproducible via `flutter test -r expanded test/benchmarks/performance_benchmark_test.dart` (full methodology in [docs/BENCHMARKS.md](docs/BENCHMARKS.md#5-runtime--performance-optimization-benchmarks-before-vs-after)):

| Optimization Benchmark | Before (`ad6cba1`) | After (`v2.1.0`) | Measured Gain |
| :--- | :---: | :---: | :---: |
| **Cold-Start Dart `time-to-runApp`** (`50` Hive receipts) | `24.54 ms` (+ blocking IPC) | **`17.92 ms`** (0 blocking IPC) | **-27.0% (`1.37×` faster)** |
| **Timezone DB Table** (`latest.dart` → `latest_10y.dart`) | `36,459` transitions | **`3,356`** transitions (deferred) | **-90.8% entries** |
| **50-Receipt (~4.89 MB) ZIP v1 — Max UI-Thread Stall** | `172.8 ms` (~11 dropped frames) | **`0.9 ms`** (`Isolate.run`) | **-99.5% stall (0 drops)** |
| **50-Receipt AES-256-GCM v2 (`100k` PBKDF2) — Max UI Stall** | — | **`3.0 ms`** (`1,559.7 ms` wall) | **0 dropped 60fps frames** |
| **`normalizeSearchText`** (`20,000` Turkish/Unicode calls) | `110.44 ms` (13 passes) | **`28.69 ms`** (single-pass) | **`3.85×` faster (-74.0%)** |
| **`ReceiptTextParser.parse`** (`2,100` corpus parses) | `879.82 ms` (`419.0 μs`/ea) | **`626.03 ms`** (`298.1 μs`/ea) | **`1.41×` faster (-28.8%)** |

---

## Tech Stack

| Layer | Technology / Package | Role |
| :--- | :--- | :--- |
| **Framework & UI** | Flutter `3.35+`, Material 3, `flutter_localizations` | Cross-platform UI & EN/TR localization (`gen-l10n`) |
| **State & DI** | `flutter_riverpod` (`^2.6.1`) | Reactive state management & dependency injection |
| **Routing** | `go_router` (`^14.6.2`) | Declarative navigation & notification deep linking |
| **Local Storage** | `hive_ce`, `hive_ce_flutter`, `path_provider`, `path` | Offline NoSQL storage (schema v3) & managed media/PDFs |
| **Backup & Security** | `archive`, `crypto`, `cryptography`, `file_picker`, `share_plus` | Versioned ZIP backup/restore with SHA-256 integrity & AES-256-GCM encryption |
| **Media, PDF & OCR** | `image_picker`, `image`, `pdf`, `google_mlkit_text_recognition` | Camera/gallery, scan crop/rotate/enhance, A4 warranty PDF export & bounding-box OCR |
| **Notifications** | `flutter_local_notifications`, `timezone`, `flutter_timezone` | Timezone-aware, reboot-persistent multi-tier reminders |
| **Codegen & Testing** | `build_runner`, `hive_ce_generator`, `mocktail`, `flutter_lints` | Adapter codegen, mocking, CI static analysis |

---

## Project Structure

```text
receipt_keeper/
├── .github/workflows/
│   ├── ci.yml                           # GitHub Actions CI (format, analyze, tests+coverage, APK build)
│   └── release.yml                      # Tag-triggered Release CD (APK + SHA256SUMS + GitHub Release)
├── assets/icon/                         # Custom 1024x1024 adaptive app icon & splash brand asset
├── docs/
│   ├── DEVELOPMENT_PLAN.md              # Full technical audit & completed 4-phase engineering plan
│   ├── BENCHMARKS.md                    # OCR parser evaluation methodology & error analysis
│   └── adr/                             # Architecture Decision Records (ADR-001 .. ADR-004)
├── lib/
│   ├── main.dart                        # Parallel Hive CE bootstrap, deferred notifications & startup orphan GC
│   ├── app.dart                         # MaterialApp, Light/Dark themes, l10n & notification deep links
│   ├── core/
│   │   ├── l10n/                        # EN & TR ARB files + generated AppLocalizations
│   │   ├── router/app_router.dart       # Hoisted GoRouter provider (/splash, /, /add, /detail/:id, /settings)
│   │   ├── theme/app_theme.dart         # Material 3 Light & Dark themes
│   │   └── utils/                       # Deterministic FNV-1a notification IDs & locale-cached AppFormatters
│   ├── domain/                          # Pure Dart — zero Flutter / Hive / ML Kit imports
│   │   ├── entities/                    # Receipt (schema v3), ReceiptCategory, WarrantyStatus, OcrDocument, ParsedReceipt, AppSettings, BackupModels
│   │   ├── repositories/                # Abstract persistence, media, OCR, notification & settings contracts
│   │   └── services/                    # WarrantyCalculator, ReceiptQueryEngine, SpatialLineReconstructor, ReceiptTextParser
│   ├── data/                            # Concrete adapters & I/O implementations
│   │   ├── local/                       # Hive CE init (v3), ReceiptHiveModel DTO, HiveReceiptRepository, HiveSettingsRepository
│   │   ├── storage/                     # LocalImageStorage (+ orphan GC), BackupArchiveService (SHA-256 & AES-256-GCM ZIP)
│   │   └── services/                    # MlKitOcrEngine, LocalNotificationScheduler, ReceiptImageProcessor, WarrantyPdfService
│   ├── application/                     # Riverpod DI providers, filter/settings controllers, isolate OCR pipeline & transactional actions
│   └── presentation/                    # SplashPage, ReceiptListPage, ReceiptFormPage, ReceiptScanEditorPage, ReceiptDetailPage, SettingsPage
└── test/
    ├── core/                            # Deterministic FNV-1a hash tests
    ├── domain/                          # Warranty math, query engine, spatial reconstructor, parser & entity tests
    ├── data/                            # Hive CE repos, image storage/GC, scan processor, A4 PDF & AES-256-GCM/SHA-256 backup tests
    ├── application/                     # Transactional actions & SettingsController tests
    ├── benchmarks/                      # 42-receipt TR/EN OCR evaluation corpus & F1 benchmark suite
    └── widget_test.dart                 # Splash intro, reactive list, search/filter, form validation, edit, PDF card, settings & deep-link tests
```

---

## Getting Started

### Prerequisites
- **Flutter SDK:** `3.35+` (stable channel)
- **Dart SDK:** `>=3.8.0 <4.0.0`
- **Android Toolchain:** Android SDK `35`, NDK `27.0.12077973`, Java `17`
- **iOS Toolchain (optional):** macOS, Xcode, CocoaPods

### Installation & Run

```bash
git clone https://github.com/itu-cemalyilmaz/receipt_keeper.git
cd receipt_keeper
flutter pub get
flutter run
```

To regenerate localization classes or Hive CE adapters after modifying ARB files or `ReceiptHiveModel`:

```bash
flutter gen-l10n
dart run build_runner build --delete-conflicting-outputs
```

---

## Verification & Quality Metrics

Run the exact checks enforced by GitHub Actions CI:

```bash
dart format --output=none --set-exit-if-changed lib test
dart analyze --fatal-infos lib test
flutter test --coverage -r expanded
```

| Metric | Measured Result |
| :--- | :--- |
| **Automated Tests** | `72` passing (unit, repository, storage, AES-256-GCM/SHA-256 tamper detection, PDF/scan processing, widget, splash, deep-link, OCR F1 & performance benchmarks) |
| **Core Logic Line Coverage** (`domain/`, `core/utils/`, `data/storage/`, Hive repos) | **93.7%** (`749 / 799` lines) |
| **Overall Non-Generated Line Coverage** | **74.5%** (`1,480 / 1,986` lines) |
| **Static Analysis (`--fatal-infos`)** | `0` issues |
| **OCR Benchmark Macro F1 (`N = 42`)** | **100.0%** |

---

## Roadmap Completion

| Phase | Scope | Status |
| :--- | :--- | :---: |
| **Phase 1** | `hive_ce` migration, Clean Architecture refactor, reactive Riverpod, deterministic notifications & permissions, baseline tests | ✅ Completed |
| **Phase 2** | Unified Add/Edit, transactional delete, camera + zoomable viewer, schema v2 metadata, Turkish-aware search/filters, EN/TR `l10n`, Dark Mode | ✅ Completed |
| **Phase 3** | Spatial bounding-box OCR reconstruction, isolate-offloaded TR/EN parser, multi-tier deep-link reminders, 42-receipt F1 benchmark | ✅ Completed |
| **Phase 4** | SHA-256 checksummed ZIP backup/restore, orphan media GC, CI coverage, ADRs, release hygiene | ✅ Completed |
| **v2.1.0** | Performance pass, custom icon & animated splash, multi-document e-Archive PDFs, scan crop/enhance editor, A4 warranty PDF export, AES-256-GCM encrypted backups, Release CD | ✅ Completed |

Full phase breakdown and audit log: [docs/DEVELOPMENT_PLAN.md](docs/DEVELOPMENT_PLAN.md).

---

## License & Author

Licensed under the [MIT License](LICENSE).

**Cemal Yılmaz** — [github.com/itu-cemalyilmaz](https://github.com/itu-cemalyilmaz)
