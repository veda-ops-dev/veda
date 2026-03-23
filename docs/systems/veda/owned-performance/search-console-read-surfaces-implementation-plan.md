# Search Console Read Surfaces v1 - Implementation Plan

## Purpose

This document defines the bounded implementation sequence for the Search Console performance read package.

It exists to answer:

```text
Now that the Search Console floor and schema judgment already exist,
what is the straight-line implementation sequence for adding bounded
performance read surfaces without opening scope floodgates?
```

This is an implementation-decision artifact.
It is subordinate to the Search Console read-surfaces judgment and hammer story.
It is not a diary.

---

## Authority and Inputs

Read this under:

- `docs/systems/veda/owned-performance/search-console-read-surfaces-judgment.md`
- `docs/systems/veda/owned-performance/search-console-read-surfaces-hammer-story.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- `docs/systems/veda/owned-performance/search-console-implementation-plan.md`
- `docs/architecture/testing/hammer-doctrine.md`

---

## Current Readiness Judgment

**Implementation complete and validated.**

Why:

- Search Console write floor exists and is validated
- `ScPageObservation` already exists
- route family convention exists across GA4, YouTube, and SC indexation read packages
- lane boundary is pinned
- hammer story exists before code
- no schema work is required

What is explicitly not happening:

- query-level reads
- device/country/searchAppearance reads
- hourly reads
- dashboards
- cross-lane comparison
- schema changes

---

## Prerequisites

Before coding begins, confirm:

1. **SC write floor is validated** - `ScPropertyTarget` and `ScPageObservation` are live and hammer-green.
2. **SC ingest route exists** - `POST /api/owned-performance/search-console/ingest` is available for fixture seeding.
3. **SC indexation read package exists as reference** - target-scoped SC read route pattern is already proven.

---

## Straight-Line Sequence

### Step 1 - Accept the judgment doc

- **Artifact:** `docs/systems/veda/owned-performance/search-console-read-surfaces-judgment.md`
- **Status:** COMPLETE
- **Gate:** exact v1 boundary, route posture, dedup rule, aggregation honesty, and deferrals pinned

### Step 2 - Accept the hammer story

- **Artifact:** `docs/systems/veda/owned-performance/search-console-read-surfaces-hammer-story.md`
- **Status:** COMPLETE
- **Gate:** deterministic local validation defined before route code exists

### Step 3 - Implement the pure library **(COMPLETE)**

- **File:** `src/lib/owned-performance/search-console/sc-performance-read-surfaces.ts`
- **Status:** COMPLETE
- **Gate:** pure compute functions exist for:
  - latest-capture dedup over page/day rows
  - property overview aggregation
  - page history assembly

Required rules:
- no I/O
- no DB access
- no request parsing
- deterministic ordering
- full URL page identity preserved

### Step 4 - Implement the thin routes **(COMPLETE)**

- **Files:**
  - `src/app/api/owned-performance/search-console/targets/[id]/performance-overview/route.ts`
  - `src/app/api/owned-performance/search-console/targets/[id]/page-performance-history/route.ts`
- **Status:** COMPLETE
- **Gate:** thin GET handlers using `resolveProjectId(request)`, project-scoped target lookup, cross-project non-disclosure, bounded param validation, delegation to pure library, read-only behavior

### Step 5 - Implement the hammer module **(COMPLETE)**

- **File:** `scripts/hammer/hammer-sc-read-surfaces.ps1`
- **Status:** COMPLETE
- **Gate:** registered in parse-check and coordinator run sections; seeds fixtures through existing SC ingest route; covers all declared categories

### Step 6 - Build / typecheck validation **(COMPLETE)**

- **Status:** COMPLETE
- **Gate:** `npm run build` and/or `npx tsc --noEmit` pass cleanly

### Step 7 - Full hammer validation **(COMPLETE)**

- **Status:** COMPLETE
- **Gate:** targeted module passes; full coordinator passes with zero regressions

### Step 8 - Truth-sync docs **(COMPLETE)**

- **Status:** COMPLETE
- **Gate:** update:
  - `docs/systems/veda/owned-performance/overview.md`
  - `docs/DOCS-CLEANUP-TRACKER.md`
  - `docs/DOCS-CLEANUP-GROUNDED-IDEAS-EXTRACTION.md`
  - this implementation-plan doc

---

## Done Criteria

Search Console performance read surfaces are done when:

1. judgment doc accepted
2. hammer story accepted
3. pure library implemented
4. both routes implemented
5. hammer module implemented and registered
6. build/typecheck passes
7. full coordinator passes with zero regressions
8. truth-sync docs updated

---

## Route Posture

Approved route family:

- `GET /api/owned-performance/search-console/targets/:id/performance-overview`
- `GET /api/owned-performance/search-console/targets/:id/page-performance-history?page=<encoded-url>`

### Param rules

#### performance-overview
- `windowDays`: default `30`, range `1..90`
- `pageLimit`: default `20`, range `1..50`

#### page-performance-history
- `page`: required exact full URL
- `windowDays`: default `30`, range `1..90`

---

## Schema Posture

**No schema changes.**

The package must stay entirely compute-on-read over:

- `ScPropertyTarget`
- `ScPageObservation`

---

## Key Implementation Rules

### Dedup
Latest capture wins per `(page, reportingDate)` inside one target.

### CTR
Use `totalClicks / totalImpressions`, not a naive average of stored CTR rows.

### Position
Use impression-weighted average position, not a naive average.

### Identity
Keep page identity as the full stored URL.

### Isolation
Target lookup must remain project-scoped and non-disclosing.

---

## Explicit Deferrals

- query-level read surfaces
- device/country/searchAppearance reads
- hourly reads
- dashboard behavior
- anomaly/alert surfaces
- GA4 x SC comparison surfaces
- MCP tool definitions
- VS Code extension integration

---

## Final Implementation Judgment

The implementation sequence is:

```text
judgment -> hammer story -> pure library -> thin routes -> hammer -> build -> coordinator -> truth-sync
```

That is enough to make the Search Console performance floor speak back without turning VEDA into an SEO warehouse.



