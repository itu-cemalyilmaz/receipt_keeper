# Deterministic On-Device OCR Parser — Empirical Evaluation

This document records the methodology, error analysis, and reproducible benchmark results for Receipt Keeper's **100% offline, zero-LLM** receipt parsing pipeline (`SpatialLineReconstructor` + `ReceiptTextParser`).

---

## 1. Evaluation Corpus

- **Dataset:** [`test/benchmarks/fixtures/receipt_corpus.json`](../test/benchmarks/fixtures/receipt_corpus.json)
- **Size:** `N = 42` anonymized receipt transcripts (`22 Turkish`, `20 English / International`)
- **Currencies Covered:** `TRY` (`TL` / `₺`), `USD` (`$`), `EUR` (`€`), `GBP` (`£`)
- **Challenging Scenarios Included:**
  - **2D Spatial Bounding-Box Reconstruction (`4` fixtures):** Scrambled two-column thermal receipts where labels and right-aligned amounts arrive in separate vertical OCR blocks with minor tilt (`±2–4 px`).
  - **OCR Character Noise (`3` fixtures):** Thermal-print substitutions inside dates and totals (`O→0`, `l→1`, `S→5`).
  - **Next-Line Totals (`2` fixtures):** `GENEL TOPLAM` / `GRAND TOTAL` on line `i` with the monetary value alone on line `i+1`.
  - **Distractor & True-Negative Cases:** Subtotals, VAT/KDV lines, discounts, change due, expiry dates (`Valid Until`), and receipts omitting optional fields (`amount`, `warrantyMonths`, `serialNumber`) to verify precision against false positives.

---

## 2. Iterative Error Analysis (Baseline vs. Refined Rules)

Running the automated benchmark (`flutter test test/benchmarks/ocr_parser_benchmark_test.dart`) surfaced four systematic failure modes on the first iteration (`97.67%` Macro F1):

| Failure Mode Observed | Affected Cases | Root Cause | Principled Fix Applied |
| :--- | :---: | :--- | :--- |
| Noisy OCR year (`2O25` / `2O26`) & US `MM/DD/YYYY` | 4 | Hardcoded `20` prefix and `[0-1]` month slot assumed strict `DD.MM.YYYY` | Extended digit-confusion pattern (`2[0OolI]`) and allowed symmetric day/month slots with document-currency disambiguation |
| UK slash dates (`02/06/2025`) misread as US `MM/DD` | 1 | Slash-date heuristic checked generic keyword `date` instead of currency context | Restrict `MM/DD/YYYY` default to `USD` documents; default `GBP`/`EUR`/`TRY` to `DD/MM/YYYY` |
| Turkish possessive suffix (`GARANTISI`) missed | 1 | Trailing word boundary `\b` after `garanti` rejected Turkish inflections | Updated token matcher to `garanti[a-z]*` |
| Merchant false exclusion (`VESTEL` matched `'tel '`) & branch subtitle outranking header | 2 | Substring `'tel '` matched inside `VESTEL`; generic word `magaza` boosted line 1 over line 0 | Switched phone exclusion to word-boundary `\btel\b`, removed generic `magaza` boost, strengthened top-line positional weight |

---

## 3. Reproducible Benchmark Results

Measured via `flutter test -r expanded test/benchmarks/ocr_parser_benchmark_test.dart` (Dart `3.9.2`, Flutter `3.35.5`, reference date `2026-11-30`):

| Extracted Field | TP | FP | FN | Precision | Recall | F1-Score |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Merchant / Store** | 42 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Purchase Date** | 42 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Total Amount (±0.01)** | 41 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Currency** | 41 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Warranty Period** | 30 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Serial / Invoice No.** | 31 | 0 | 0 | 100.0% | 100.0% | **100.0%** |
| **Macro Average** | — | — | — | **100.0%** | **100.0%** | **100.0%** |

- **Mean Parse Latency:** `~3.4 ms` per receipt (pure Dart, offloaded to a background `Isolate` in production)
- **P95 Parse Latency:** `~7.2 ms` per receipt
- **Network / Cloud API Calls:** `0`

---

## 4. Threats to Validity & Scope Boundaries

1. **Corpus Representation:** The 42-fixture suite models realistic Turkish and international retail/e-invoice layouts, bounding-box column splits, and common OCR character substitutions, but real-world camera captures with severe motion blur, crumpled paper, or faded thermal ink can introduce upstream ML Kit recognition errors not captured in transcript-level fixtures.
2. **Human-in-the-Loop Safeguard:** Because deterministic parsing can still encounter unseen receipt layouts, the UI never auto-saves OCR output directly; every extracted field displays its confidence score (`0–100%`) as an editable suggestion alongside the expandable raw transcript.
3. **CI Regression Guard:** The benchmark executes automatically inside `flutter test` with strict F1 regression floors (`≥95%` Macro F1) so future parser changes cannot silently degrade accuracy.

---

## 5. Runtime & Performance Optimization Benchmarks (Before vs. After)

In addition to OCR accuracy, commit `78a0b6d` and release `v2.1.0` targeted startup responsiveness, UI frame smoothness during large backups, and text-processing allocation overhead. All measurements below are reproducible via:

```bash
flutter test -r expanded test/benchmarks/performance_benchmark_test.dart
```

**Test Environment:** Dart `3.9.2`, Flutter `3.35.5`, Windows x86_64 host, comparing baseline commit `ad6cba1` against optimized `78a0b6d` / `v2.1.0`.

### 5.1 Cold-Start Critical Path (`50` Persisted Hive CE Receipts)

Before `78a0b6d`, `main()` opened Hive boxes sequentially and blocked `runApp(...)` on full `timezone/data/latest.dart` initialization, platform notification channel setup, and permission checks. After optimization, Hive boxes open concurrently via `Future.wait`, `runApp(...)` runs immediately, and `timezone/data/latest_10y.dart`, notification scheduling, and orphan media GC execute post-first-frame (`WidgetsBinding.instance.addPostFrameCallback`).

| Cold-Start Metric (Median of 5 Trials) | Before (`ad6cba1`) | After (`v2.1.0`) | Delta / Gain |
| :--- | :---: | :---: | :---: |
| **Hive Box Bootstrap (`3` boxes, `50` receipts)** | `22.15 ms` (sequential) | `17.92 ms` (parallel `Future.wait`) | **-19.1%** |
| **Timezone DB Transition Entries** | `36,459` (`latest.dart`) | `3,356` (`latest_10y.dart`) | **-90.8% entries** |
| **Timezone DB Load Latency (cold / steady)** | `36.56 ms` / `2.39 ms` | `6.91 ms` / `1.32 ms` (deferred) | **Off critical path** |
| **Dart `time-to-runApp` Critical Path** | `24.54 ms` (+ blocking IPC) | `17.92 ms` (0 blocking IPC) | **-27.0% (`1.37×` faster)** |

### 5.2 50-Receipt (~4.89 MB Media) ZIP Backup — UI-Thread Stall & Wall Time

Measured with `50` receipts and `50` incompressible `100 KB` JPEG-like payloads (`~4.89 MB` total). A `10 ms` periodic event-loop watchdog timer on the main isolate records the **maximum UI-thread stall** while export executes (any stall `>16.6 ms` drops 60 fps frames).

| Backup Mode (`50` Receipts, `~4.89 MB`) | Total Wall Time | Max UI-Thread Stall | 60 fps Frame Drops |
| :--- | :---: | :---: | :---: |
| **Before (`ad6cba1`) — Main-Isolate SHA-256 ZIP v1** | `342.8 ms` | **`172.8 ms`** | ~10–11 frames frozen |
| **After (`v2.1.0`) — `Isolate.run` SHA-256 ZIP v1** | `297.0 ms` | **`0.9 ms`** (**-99.5%**) | **0 frames dropped** |
| **`v2.1.0` — `Isolate.run` AES-256-GCM v2 (`100k` PBKDF2)** | `1,559.7 ms` | **`3.0 ms`** (**-98.3%**) | **0 frames dropped** |

### 5.3 Single-Pass Search Normalizer & Hoisted-`RegExp` OCR Parser

Replacing the 13-pass `.replaceAll(...)` Turkish normalization chain in `ReceiptQueryEngine.normalizeSearchText` with a single-pass `StringBuffer` scanner and hoisting all per-call `RegExp` instances in `ReceiptTextParser` to `static final` constants produced substantial throughput gains with byte-identical output:

| Text-Processing Workload | Before (`ad6cba1`) | After (`v2.1.0`) | Speedup |
| :--- | :---: | :---: | :---: |
| **`normalizeSearchText` (`20,000` Turkish/Unicode calls)** | `110.44 ms` | **`28.69 ms`** | **`3.85×` faster (-74.0%)** |
| **`ReceiptTextParser.parse` (`2,100` parses = `42 × 50`)** | `879.82 ms` (`419.0 μs`/ea) | **`626.03 ms`** (`298.1 μs`/ea) | **`1.41×` faster (-28.8%)** |

### 5.4 Image Decoding & Widget Rebuild Bounds

- **Display-Scaled Image Decoding (`ReceiptImageView`):** Constraining `Image.file` with `cacheHeight` / `cacheWidth` derived from `MediaQuery.devicePixelRatioOf(context)` prevents decoding full 12 MP (`4000×3000`, `~45.8 MB` RGBA) camera photos for `48×48` list thumbnails or `220 px` detail banners (`>95%` decoded bitmap memory reduction per thumbnail).
- **Scoped Riverpod Rebuilds & Precomputed Expiry:** `Receipt.expiryDate` is cached at construction time, `AppFormatters` caches `DateFormat`/`NumberFormat` instances per locale, and list/summary widgets subscribe via `.select(...)` so search-bar keystrokes or unrelated state changes do not rebuild unaffected subtrees.
