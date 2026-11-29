# ADR-002: Deterministic Spatial OCR Parsing over Cloud LLMs

- **Status:** Accepted
- **Date:** 2026-11-30

## Context
Receipt text extraction can be implemented either by sending receipt images/text to a remote generative AI API or by running on-device OCR combined with deterministic parsing algorithms.

## Decision
Use **on-device Google ML Kit OCR** (`MlKitOcrEngine`) preserving 2D line bounding boxes, followed by a **pure-Dart, deterministic two-stage pipeline** executed inside a background Dart `Isolate`:
1. **`SpatialLineReconstructor`:** Clusters horizontally separated `TextLine` boxes using vertical overlap and Y-centroid tolerance to reconstruct logical rows on multi-column thermal receipts.
2. **`ReceiptTextParser`:** Applies context-aware OCR noise normalization (`O→0`, `l/I→1`, `S→5`), multi-locale (TR/EN) date & currency disambiguation, weighted candidate scoring, and per-field confidence scoring (`0.0–1.0`).

## Consequences
- **Positive:**
  - **Privacy:** Zero receipt images or financial metadata ever leave the device.
  - **Offline & Zero Marginal Cost:** Works in airplane mode with zero API keys, rate limits, or per-token billing.
  - **Speed & Determinism:** Parses in `~3.4 ms` mean latency off the UI isolate with 100% reproducible outputs.
  - **Verifiability:** Evaluated continuously in CI via a 42-receipt ground-truth benchmark reporting Precision, Recall, and F1 (`docs/BENCHMARKS.md`).
- **Trade-off:** Unusual or severely degraded receipt layouts may yield lower confidence or partial extraction; mitigated by keeping human-in-the-loop editable form suggestions and preserving the full transcript for search.
