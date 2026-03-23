# Crawl / Indexation Observatory — v1 Implementation Plan

## Purpose

This document defines the bounded implementation sequence for the Indexation Eligibility v1 read surfaces.

It exists to answer:

```text
Now that the lane boundary, source honesty posture, and hammer expectations exist,
what is the straight-line implementation sequence for coding the read surfaces
without opening scope floodgates?
```

This is an implementation-decision artifact.
It is subordinate to the roadmap and lane doctrine.
It is not a diary.

---

## Authority and Inputs

Read this under:

- `docs/systems/veda/crawl-indexation/overview.md`
- `docs/systems/veda/crawl-indexation/crawl-indexation-hammer-story.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- `docs/architecture/testing/hammer-doctrine.md`

---

## Current Readiness Judgment

**Implementation complete and validated.**

Validation result: **916 PASS / 0 FAIL / 11 SKIP** in full coordinator, plus **40 PASS / 0 FAIL / 0 SKIP** in standalone module execution.



Why:

- lane boundary doc exists with explicit v1 scope
- source honesty rules are defined
- hammer story exists with 30 test cases across 10 categories
- existing `ScUrlInspection` table is implemented and hammer-validated
- existing `POST /api/owned-performance/search-console/inspect` route provides seeding capability
- YouTube Y1 read surfaces, SERP Promotions, and GA4 read surfaces provide working reference patterns for compute-on-read packages

What is explicitly not happening:

- no schema changes
- no new ingest routes
- no new tables, columns, enums, indexes, or migrations
- no crawler
- no remediation workflow
- no dashboard product behavior
- no site-wide inventory

---

## Prerequisites

Before coding begins, confirm:

1. **SC write floor is validated** — `ScPropertyTarget` and `ScUrlInspection` tables exist and are hammer-green. **Status: COMPLETE** (761+ PASS baseline).
2. **Inspect ingest route exists** — `POST /api/owned-performance/search-console/inspect` is available for hammer fixture seeding. **Status: COMPLETE.**

---

## Straight-Line Sequence

### Step 1 — Lane boundary acceptance

- **Artifact:** `docs/systems/veda/crawl-indexation/overview.md`
- **Status:** COMPLETE (this doc set)
- **Gate:** v1 lane boundary defined, source honesty rules explicit, two read surfaces proposed, schema posture confirmed as no-change.

### Step 2 — Hammer story acceptance

- **Artifact:** `docs/systems/veda/crawl-indexation/crawl-indexation-hammer-story.md`
- **Status:** COMPLETE (this doc set)
- **Gate:** 30 test cases defined across 10 categories before route code exists.

### Step 3 — Pure library implementation

- **File:** `src/lib/owned-performance/search-console/sc-indexation-surfaces.ts`
- **Status:** COMPLETE
- **Gate:** Pure compute library implemented and validated. No I/O, no `Date.now()`, deterministic ordering. Typed inputs and outputs. Functions include:
  - `computeIndexationSummary(inspections: ScUrlInspection[])` — dedup by latest per URL, compute verdict/coverage/canonical/fetch distributions
  - `assembleInspectionHistory(inspections: ScUrlInspection[], limit: number)` — order by capturedAt desc, compute canonical alignment per row, detect state changes between sequential inspections

### Step 4 — Route implementation

- **Files:**
  - `src/app/api/owned-performance/search-console/targets/[id]/indexation-summary/route.ts`
  - `src/app/api/owned-performance/search-console/targets/[id]/url-inspection-history/route.ts`
- **Status:** COMPLETE
- **Gate:** Thin GET handlers implemented and validated. Project-scoped via `resolveProjectId(request)`. Cross-project non-disclosure on target lookup. Read-only. Delegates to pure library. Validates query params (url required for history, limit 1–100 for history).

### Step 5 — Hammer module

- **File:** `scripts/hammer/hammer-sc-indexation-surfaces.ps1`
- **Status:** COMPLETE
- **Gate:** Registered in both parse-check and run sections of `scripts/api-hammer.ps1`. Seeds via existing SC inspect route. Tests both read routes across all 10 categories. Standalone-safe and coordinator-safe.

### Step 6 — Build/typecheck validation

- **Status:** COMPLETE
- **Gate:** Validation complete. Full coordinator run passed with zero regressions; standalone module also passed cleanly.

### Step 7 — Hammer validation

- **Status:** COMPLETE
- **Gate:** Full coordinator run passed at **916 PASS / 0 FAIL / 11 SKIP**. Zero regressions. Standalone `hammer-sc-indexation-surfaces.ps1` also passed cleanly (**40 PASS / 0 FAIL / 0 SKIP**).

### Step 8 — Docs truth-sync

- **Status:** COMPLETE
- **Gate:** Truth-sync completed for the following docs:
  - `docs/DOCS-CLEANUP-TRACKER.md` — add section for crawl-indexation v1 read surfaces
  - `docs/DOCS-CLEANUP-GROUNDED-IDEAS-EXTRACTION.md` — add resolution summary
  - `docs/ROADMAP.md` — add under Completed Bounded Enhancements if complete, or Optional if still pending
  - `docs/systems/veda/crawl-indexation/crawl-indexation-implementation-plan.md` — update step statuses

---

## Done Criteria

Indexation eligibility v1 read surfaces are done when:

1. Lane boundary doc accepted
2. Hammer story accepted
3. Pure library implemented **(COMPLETE)**
4. Routes implemented **(COMPLETE)**
5. Hammer module implemented and registered **(COMPLETE)**
6. Validation passes **(COMPLETE)**
7. Hammer passes (full coordinator, zero regressions) **(COMPLETE)**
8. Docs updated **(COMPLETE)**

---

## Schema Posture

**No schema changes.** Confirmed: both surfaces are compute-on-read over existing `ScUrlInspection` rows.

---

## Route Conventions

Both routes follow existing SC read conventions:

- `resolveProjectId(request)` with default fallback (safe for reads per house style)
- cross-project non-disclosure: target lookup enforces `projectId` match; mismatch returns 404
- thin handlers: validate params, resolve scope, query DB, delegate to pure library, return response
- read-only: no writes, no EventLog entries

---

## Determinism Requirements

- Indexation summary: verdict distribution ordered alphabetically by verdict value, coverage state distribution ordered alphabetically, canonical mismatches ordered by inspectedUrl, fetch failures ordered by state
- Inspection history: ordered by `capturedAt` desc, tie-break by `id` desc
- State changes: ordered chronologically (older → newer) by `capturedAt`

---

## Explicit Deferrals

- Cross-lane comparison (SC inspection × SERP × GA4)
- Alert or notification surfaces
- MCP tool definitions
- VS Code extension integration
- Bulk re-inspection scheduling
- Sitemap or robots.txt analysis
- Site-wide crawl inventory
- Dashboard product behavior
- Any schema expansion

---

## Out of Scope

- New ingest routes
- Schema migration
- Crawler architecture
- Remediation workflow
- Dashboard UX
- SEO strategy authority

