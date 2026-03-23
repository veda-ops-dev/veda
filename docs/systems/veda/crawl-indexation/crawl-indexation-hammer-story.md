# Crawl / Indexation Observatory — v1 Hammer Story

## Purpose

This document defines the hammer test cases for the Indexation Eligibility v1 read surfaces.

It exists to answer:

```text
What must be proven by deterministic local validation before the indexation eligibility
read surfaces are considered real?
```

This is a test-decision artifact.
It is not code.
It is not a route spec.

If this document conflicts with the higher-order hammer doctrine, the higher-order doctrine wins.

---

## Authority and Inputs

Read this under:

- `docs/architecture/testing/hammer-doctrine.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/systems/veda/crawl-indexation/overview.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`

This hammer story assumes:

- existing `ScPropertyTarget` and `ScUrlInspection` tables
- existing `POST /api/owned-performance/search-console/inspect` ingest route for seeding
- two new read routes:
  - `GET /api/owned-performance/search-console/targets/:id/indexation-summary`
  - `GET /api/owned-performance/search-console/targets/:id/url-inspection-history`

---

## Core Hammer Posture

The correct hammer model for this lane is:

- **fixture-based** — seed inspection observations via the existing inspect ingest route, then assert read surface behavior
- **read-only verification** — confirm the new routes perform no writes
- **project isolation** — confirm cross-project non-disclosure
- **deterministic ordering** — confirm repeated reads return identical responses
- **source honesty** — confirm the surfaces do not overstate what inspection data means

---

## Hammer Module

**File:** `scripts/hammer/hammer-sc-indexation-surfaces.ps1`

**Registration:** Added to both parse-check and run sections of `scripts/api-hammer.ps1`.

**Routes under test:**

- `GET /api/owned-performance/search-console/targets/:id/indexation-summary`
- `GET /api/owned-performance/search-console/targets/:id/url-inspection-history`

**Why a separate module:** The SC write-floor hammer (`hammer-sc-owned-performance.ps1`) tests the ingest routes. The indexation read-surface hammer tests distinct read routes with different contracts. Separate module keeps concern boundaries clean per hammer doctrine.

---

## Fixture Design

The fixture seeds multiple URL inspection observations via the existing inspect route:

- **URL A** — two inspections at different times:
  - first: verdict=FAIL, indexingState=BLOCKED_BY_META_TAG, pageFetchState=SUCCESSFUL, googleCanonical=URL_A, userCanonical=URL_A
  - second (most recent): verdict=PASS, indexingState=INDEXING_ALLOWED, pageFetchState=SUCCESSFUL, googleCanonical=URL_A, userCanonical=URL_A
- **URL B** — one inspection:
  - verdict=PASS, indexingState=INDEXING_ALLOWED, pageFetchState=SUCCESSFUL, googleCanonical=URL_B, userCanonical=URL_B
- **URL C** — one inspection:
  - verdict=NEUTRAL, coverageState=Crawled - currently not indexed, indexingState=INDEXING_ALLOWED, pageFetchState=SUCCESSFUL, googleCanonical=URL_C_DIFFERENT, userCanonical=URL_C (canonical mismatch)
- **URL D** — one inspection:
  - verdict=FAIL, robotsTxtState=DISALLOWED, indexingState=INDEXING_ALLOWED, pageFetchState=ROBOTS_BLOCKED

This fixture enables testing:

- verdict distribution: PASS=2 (URL A latest + URL B), NEUTRAL=1 (URL C), FAIL=1 (URL D) — 4 distinct URLs, latest inspection per URL
- canonical alignment: 3 aligned, 1 mismatched (URL C)
- robots/indexing blocks: 1 robots block (URL D)
- fetch failures: 1 (URL D — ROBOTS_BLOCKED)
- URL A has inspection history with state change (FAIL → PASS)
- URL C has canonical mismatch between googleCanonical and userCanonical

Each fixture URL uses a distinct `captureRef` per inspection to satisfy the uniqueness constraint.

---

## Test Cases

### Category 1: Indexation Summary — Shape and Correctness (IS-S-*)

| ID | Name | Assertion |
|----|------|-----------|
| IS-S-01 | Shape correctness | 200, all required fields present: totalInspectedUrls, verdictDistribution, canonicalAlignmentRate, canonicalMismatches, fetchFailures |
| IS-S-02 | Total inspected URLs | totalInspectedUrls = 4 (distinct URLs, not total inspection rows) |
| IS-S-03 | Verdict distribution | PASS=2, NEUTRAL=1, FAIL=1 (using latest inspection per URL) |
| IS-S-04 | Canonical alignment rate | 3 of 4 aligned = 0.75 |
| IS-S-05 | Canonical mismatch list | exactly 1 mismatch entry for URL C, showing both googleCanonical and userCanonical |
| IS-S-06 | Robots/indexing block count | 1 (URL D) |
| IS-S-07 | Fetch failure distribution | ROBOTS_BLOCKED=1 |

### Category 2: Indexation Summary — Dedup Correctness (IS-D-*)

| ID | Name | Assertion |
|----|------|-----------|
| IS-D-01 | Latest-per-URL dedup | URL A counted once with verdict=PASS (most recent), not twice or with verdict=FAIL (older) |
| IS-D-02 | Dedup does not lose URLs | All 4 distinct URLs represented in summary despite URL A having 2 inspection rows |

### Category 3: URL Inspection History — Shape and Correctness (IH-S-*)

| ID | Name | Assertion |
|----|------|-----------|
| IH-S-01 | Shape correctness | 200 for URL A, inspections array present, ordered by capturedAt desc |
| IH-S-02 | History count | URL A returns 2 inspections |
| IH-S-03 | Ordering | Most recent inspection first (verdict=PASS), older inspection second (verdict=FAIL) |
| IH-S-04 | Per-inspection fields | Each inspection includes verdict, coverageState, indexingState, pageFetchState, robotsTxtState, googleCanonical, userCanonical, lastCrawlTime, crawledAs, capturedAt |
| IH-S-05 | Canonical alignment per row | Each inspection row includes a canonicalAligned boolean |
| IH-S-06 | State changes | stateChanges array present showing FAIL→PASS transition for verdict field |
| IH-S-07 | Single inspection URL | URL B returns 1 inspection, no state changes |

### Category 4: URL Inspection History — Query Param Validation (IH-V-*)

| ID | Name | Assertion |
|----|------|-----------|
| IH-V-01 | Missing url param | 400 |
| IH-V-02 | Empty url param | 400 |
| IH-V-03 | URL not found for target | 200 with empty inspections array (not 404 — the target exists, the URL just has no inspections) |
| IH-V-04 | limit=0 rejected | 400 |
| IH-V-05 | limit=51 rejected | 400 |
| IH-V-06 | limit=abc rejected | 400 |
| IH-V-07 | limit=5 respected | returns at most 5 results |

### Category 5: Project Isolation (CI-ISO-*)

| ID | Name | Assertion |
|----|------|-----------|
| CI-ISO-01 | Cross-project indexation summary | 404 non-disclosure |
| CI-ISO-02 | Cross-project inspection history | 404 non-disclosure |

### Category 6: Malformed Input (CI-M-*)

| ID | Name | Assertion |
|----|------|-----------|
| CI-M-01 | Invalid UUID for target ID | 400 |
| CI-M-02 | Nonexistent target ID | 404 |

### Category 7: Deterministic Ordering (CI-DO-*)

| ID | Name | Assertion |
|----|------|-----------|
| CI-DO-01 | Repeated indexation summary | Identical response body |
| CI-DO-02 | Repeated inspection history | Identical response body |

### Category 8: Read-Only Verification (CI-RO-*)

| ID | Name | Assertion |
|----|------|-----------|
| CI-RO-01 | Both routes read-only | Both routes return 200, no state mutation (EventLog count unchanged after reads) |

### Category 9: Empty-Data Behavior (CI-E-*)

| ID | Name | Assertion |
|----|------|-----------|
| CI-E-01 | Summary for target with no inspections | 200 with totalInspectedUrls=0, empty distributions, no mismatches |
| CI-E-02 | History for URL with no inspections | 200 with empty inspections array |

### Category 10: Source Honesty (CI-SH-*)

| ID | Name | Assertion |
|----|------|-----------|
| CI-SH-01 | Summary does not claim site-wide truth | Response includes metadata indicating scope is limited to inspected URLs only (e.g., `scope: "inspected_urls_only"`) |
| CI-SH-02 | Canonical mismatch preserves both values | Each mismatch entry shows both googleCanonical and userCanonical, not just a boolean |

---

## SKIP Policy

**Acceptable SKIPs:**

- Seed-dependent tests when inspect ingest seeding fails (gate via `$seedSkipped`)
- Cross-project tests when other-project bootstrap fails

**Unacceptable SKIPs:**

- Malformed input tests must never SKIP
- Query param validation tests must never SKIP
- Empty-data behavior tests must never SKIP

---

## Total Test Count

30 test cases across 10 categories.

---

## Fixture Seeding Strategy

The hammer seeds via the existing `POST /api/owned-performance/search-console/inspect` route.

This means:

- a property target must be created or found first (via the existing SC ingest route or directly)
- each inspection fixture call uses a distinct `captureRef` and realistic `rawPayload` structure
- the `rawPayload` must include an `inspectionResult` with the promoted fields matching the fixture expectations
- fixture URLs should use clearly synthetic values (e.g., `https://fixture.vedaops.dev/page-a`) to avoid collision with real data

---

## Replay and Idempotency

If the hammer is run multiple times against the same DB state:

- seeding may be idempotent-skipped by the existing inspect route's uniqueness constraint (`projectId + scPropertyTargetId + inspectedUrl + captureRef`)
- read surface assertions should remain stable regardless of how many times seeding has been attempted
- the hammer should handle idempotent replay gracefully (200 with `replaySkipped: true` from the inspect route is not a seed failure)
