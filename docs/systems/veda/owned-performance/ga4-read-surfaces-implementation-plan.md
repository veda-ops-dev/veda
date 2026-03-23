# GA4 Read Surfaces v1 — Implementation Plan

## Purpose

This document defines the bounded implementation sequence for the GA4 Owned-Performance Read Surfaces v1 package.

It is subordinate to `docs/ROADMAP.md` as an optional bounded enhancement.
It is subordinate to `docs/systems/veda/owned-performance/ga4-read-surfaces-judgment.md` which governs this package.

---

## Prerequisite

The GA4 owned-performance observation floor must be implemented and hammer-validated before read surfaces can be built.

**Status:** COMPLETE. GA4 observation floor validated as part of the 826 PASS / 0 FAIL / 8 SKIP coordinator baseline. `Ga4PropertyTarget`, `Ga4PageObservation`, and `Ga4PageBreakdown` tables exist and are hammer-proven. Ingest route at `POST /api/owned-performance/ga4/ingest` is operational.

---

## Schema Posture

**No schema changes required.**

This package is entirely compute-on-read over existing GA4 tables. No new tables, columns, enums, indexes, or migrations.

Existing indexes support all three read surfaces:
- `[projectId, reportingDate]`
- `[projectId, hostName, pagePath, reportingDate]`
- `[projectId, ga4PropertyTargetId, reportingDate]`

---

## Sequence

### Step 1: Judgment acceptance
- **Artifact:** `ga4-read-surfaces-judgment.md`
- **Status:** COMPLETE
- **Gate:** Three bounded surfaces defined with route paths, ordering, dedup rule, honesty rules, and boundedness constraints.

### Step 2: Hammer story acceptance
- **Artifact:** `ga4-read-surfaces-hammer-story.md`
- **Status:** COMPLETE
- **Gate:** 45 test cases defined across 11 categories before route code exists.

### Step 3: Pure library implementation
- **File:** `src/lib/owned-performance/ga4/ga4-read-surfaces.ts`
- **Status:** COMPLETE
- **Gate:** Pure compute functions for all three surfaces. No I/O, no `Date.now()`, deterministic ordering. Typed inputs and outputs. Accepts pre-deduped observation arrays and breakdown arrays.
- **Expected functions:**
  - `computeTargetOverview(...)` — top pages, hostname inventory, device summary, totals
  - `computePageTrend(...)` — daily series for one page
  - `computeAttributionSummary(...)` — manual attribution aggregation with `(not set)` honesty
  - Helper: `dedupObservationsByLatestCapture(...)` — dedup logic for replay lineage (may live in the same file or as a shared helper)

### Step 4: Route implementation
- **Files:**
  - `src/app/api/owned-performance/ga4/targets/[id]/overview/route.ts`
  - `src/app/api/owned-performance/ga4/targets/[id]/page-trend/route.ts`
  - `src/app/api/owned-performance/ga4/targets/[id]/attribution/route.ts`
- **Status:** COMPLETE
- **Gate:** Thin GET handlers. Each: resolves project scope, validates params, looks up target with project-scoped non-disclosure, queries observations within window, dedup by latest captureRef, delegates to pure library, returns structured response. Read-only. No EventLog. No writes.

### Step 5: Hammer module
- **File:** `scripts/hammer/hammer-ga4-read-surfaces.ps1`
- **Status:** COMPLETE
- **Gate:** Registered in both parse-check and run sections of `scripts/api-hammer.ps1`. Seeds via `POST /api/owned-performance/ga4/ingest` with fixture payloads from hammer story. Tests all 45 cases.

### Step 6: Build / typecheck validation
- **Status:** COMPLETE
- **Gate:** `npm run build` passes clean. No type errors in new files.

### Step 7: Hammer validation
- **Status:** COMPLETE
- **Result:** Full coordinator run: 878 PASS / 0 FAIL / 9 SKIP. Zero regressions.

### Step 8: Doc truth-sync
- **Status:** COMPLETE
- **Gate:** Update:
  - `docs/DOCS-CLEANUP-TRACKER.md` — add GA4 read surfaces section
  - `docs/DOCS-CLEANUP-GROUNDED-IDEAS-EXTRACTION.md` — add resolution summary
  - `docs/systems/veda/owned-performance/overview.md` — add cross-reference to read surfaces docs
  - This implementation plan — update step statuses
  - `docs/ROADMAP.md` — update hammer baseline number and move GA4 read surfaces from optional enhancements to completed

---

## Done Criteria

GA4 Read Surfaces v1 is done when:

1. ☑ Judgment doc accepted
2. ☑ Hammer story accepted
3. ☑ Pure library implemented
4. ☑ Routes implemented
5. ☑ Hammer module implemented and registered
6. ☑ Build passes
7. ☑ Hammer passes (full coordinator, zero regressions) — 878 PASS / 0 FAIL / 9 SKIP
8. ☑ Docs updated

---

## Explicit Deferrals

These items are explicitly not in scope for v1:

- **Per-page device breakdown** — device breakdown for a specific page rather than whole target
- **Per-page attribution breakdown** — attribution for a specific page
- **Page comparison** — side-by-side comparison of two pages
- **Geography breakdown** — not in current GA4 observation floor
- **Engagement rate computation** — trivially derivable from response data
- **Cross-lane comparison** — GA4 vs Search Console page matching
- **Time-over-time change detection** — week-over-week, month-over-month trend signals
- **Cross-target aggregation** — project-wide GA4 summary across multiple targets
- **MCP tool definitions** — after routes are validated
- **VS Code extension integration** — after routes are validated
- **Schema expansion** — no new tables, columns, or indexes

---

## Suggested Implementation Order

If work must be prioritized aggressively, the order is:

1. Pure library (dedup helper + three compute functions)
2. Route handlers (overview, page-trend, attribution)
3. Hammer module (fixture seeding + 45 test cases)
4. Build + hammer validation
5. Doc truth-sync

That is the boring correct order.

---

## Risk Notes

- **Replay lineage dedup complexity:** The dedup-by-latest-captureRef rule requires careful query design. The simplest approach is to fetch all observations in the window and dedup in the pure library. If performance becomes a concern with large observation counts, a SQL-level dedup (window function or subquery) can be introduced. v1 can start with in-library dedup.
- **Attribution `(not set)` dominance:** If the target's attribution data is overwhelmingly `(not set)`, the attribution summary will honestly show that. This is not a bug — it is GA4 reality for many properties. The honesty fields (`notSetCount`, `notSetSessionFraction`) make this visible.
- **Fixture date range:** The hammer fixtures use specific reporting dates (20260301, 20260302). The `windowDays` filter in the route handler must compute the window cutoff from the current date. The hammer must account for this — either by using a very wide windowDays or by seeding dates that are always within range. Recommended: seed recent dates relative to test execution, or use `windowDays=90` in test requests to ensure fixture dates fall within the window.
