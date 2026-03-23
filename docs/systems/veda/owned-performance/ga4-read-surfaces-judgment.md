# GA4 Read Surfaces v1 — Judgment

## Purpose

This document pins the design decisions for the GA4 Owned-Performance Read Surfaces v1 package.

It exists to answer:

```text
What bounded read-only surfaces should VEDA expose over the existing GA4 observation floor,
and what must they not become?
```

This is a judgment artifact. It is not route code. It is not a schema migration.

---

## Authority

Subordinate to, in order:

1. `docs/architecture/V_ECOSYSTEM.md`
2. `docs/SYSTEM-INVARIANTS.md`
3. `docs/VEDA_WAVE_2D_CLOSEOUT.md`
4. `docs/ROADMAP.md`
5. `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
6. `docs/architecture/architecture/veda/observatory-models.md`
7. `docs/architecture/architecture/api/api-contract-principles.md`
8. `docs/architecture/architecture/api/validation-and-error-taxonomy.md`
9. `docs/architecture/testing/hammer-doctrine.md`
10. `docs/systems/veda/owned-performance/overview.md`
11. `docs/systems/veda/owned-performance/ga4-observatory.md`
12. `docs/systems/veda/owned-performance/ga4-schema-judgment.md`
13. `docs/systems/veda/owned-performance/ga4-hammer-story.md`
14. `docs/systems/veda/owned-performance/ga4-implementation-plan.md`

If this document conflicts with any of the above, the higher-authority source wins and this doc must be updated.

---

## What This Package Is

Three bounded compute-on-read surfaces over the existing GA4 observation floor (`Ga4PropertyTarget`, `Ga4PageObservation`, `Ga4PageBreakdown`).

These surfaces answer immediate operator questions about what the GA4 observatory has recorded, without schema expansion, new ingestion lanes, or materialized intelligence.

---

## What This Package Is Not

- Not a new ingestion lane
- Not a schema expansion
- Not a dashboard product
- Not a BI or analytics platform
- Not a campaign management surface
- Not an attribution engine
- Not a cross-lane GA4 + Search Console merge
- Not a recommendation or scoring surface
- Not a UI or MCP expansion
- Not cross-lane overlap work

---

## Existing Data Shape

The surfaces read from three existing tables:

- **`Ga4PropertyTarget`** — governance row: `projectId`, `propertyId`, `canonicalHostName`, `isActive`
- **`Ga4PageObservation`** — base observation: `hostName`, `pagePath`, `reportingDate` (YYYYMMDD), `sessions`, `engagedSessions`, `activeUsers`, `captureRef`, `rawPayload`
- **`Ga4PageBreakdown`** — subordinate breakdown: `breakdownKind` (device_category | manual_session_attribution), `breakdownSignature`, `deviceCategory`, `sessionManualSource`, `sessionManualMedium`, `sessionManualCampaignName`, metric trio, `rawPayload`

All tables are project-scoped. `projectId` is denormalized on observation and breakdown rows. `reportingDate` is a YYYYMMDD string matching GA4 API native format. `captureRef` is the replay boundary.

---

## Surfaces

### 1. Target Overview

**Route:** `GET /api/owned-performance/ga4/targets/:id/overview`

**Question answered:** What does this GA4 target currently look like? Which pages got traffic? What hostnames and devices appear?

**Scope:** Bounded recent window controlled by `windowDays` query param (1–90, default 30). Uses the most recent `captureRef` per unique page-date combination to avoid counting replay lineage as duplicate traffic.

**Output sections:**

**a) Summary metadata**
- Target metadata (propertyId, canonicalHostName, isActive, displayName)
- Date range covered in the window (earliest and latest `reportingDate`)
- Total unique page-date combinations in window
- Total sessions, engagedSessions, activeUsers summed across window

**b) Top pages**
- Top pages by total sessions within the window, bounded by `pageLimit` query param (1–50, default 20)
- Per page: `hostName`, `pagePath`, total `sessions`, total `engagedSessions`, total `activeUsers`, distinct `reportingDate` count
- Ordering: sessions DESC, pagePath ASC, hostName ASC

**c) Hostname inventory**
- Distinct hostnames observed in the window with per-hostname session totals
- Boolean flag `isCanonical` comparing each hostname to `Ga4PropertyTarget.canonicalHostName`
- Ordering: sessions DESC, hostName ASC

**d) Device summary**
- Aggregated device-category breakdown across the window (from `Ga4PageBreakdown` where `breakdownKind = 'device_category'`)
- Per category: total `sessions`, total `engagedSessions`, total `activeUsers`
- Ordering: sessions DESC, deviceCategory ASC

**Dedup rule for replay lineage:** When multiple observations exist for the same `(hostName, pagePath, reportingDate)` under different `captureRef` values, the overview uses only the row with the most recent `capturedAt`. This prevents replay lineage from inflating aggregate numbers.

**Why one composite route:** The operator question is "what does this target look like?" — not four separate questions. Loading observations once is cheaper than four queries. Follows the YouTube overview and SERP Promotions composite patterns.

---

### 2. Page Trend

**Route:** `GET /api/owned-performance/ga4/targets/:id/page-trend`

**Question answered:** How is a specific page performing day by day?

**Required query params:**
- `hostName` — exact match, required
- `pagePath` — exact match, required (caller must provide already-normalized path)

**Optional query params:**
- `windowDays` — int, 1–90, default 30

**Scope:** Daily series for one specific `(hostName, pagePath)` within the bounded window. Uses the most recent `captureRef` per `reportingDate` (same dedup rule as overview).

**Output:**
- Target metadata
- Page identity (`hostName`, `pagePath`)
- `isCanonicalHost` — whether `hostName` matches `Ga4PropertyTarget.canonicalHostName`
- Series: array of daily entries ordered by `reportingDate` ASC
  - Per entry: `reportingDate`, `sessions`, `engagedSessions`, `activeUsers`
- Summary: total sessions, total engagedSessions, total activeUsers across the series
- `dayCount` — number of days with observations in the window

**Ordering:** Series entries by `reportingDate` ASC (chronological). If same reportingDate appears (impossible after dedup), tie-break by `id` ASC.

**Empty-data behavior:** If no observations exist for the page in the window, return 200 with an empty series array and zero summary totals. Do not return 404 for a valid target with no matching page data — the page simply has no observations.

---

### 3. Attribution Summary

**Route:** `GET /api/owned-performance/ga4/targets/:id/attribution`

**Question answered:** What source/medium/campaign mix brought sessions to this target's pages?

**Optional query params:**
- `windowDays` — int, 1–90, default 30
- `hostName` — optional, filters to a specific hostname if provided

**Scope:** Aggregated manual session attribution across the window, from `Ga4PageBreakdown` where `breakdownKind = 'manual_session_attribution'`. Uses breakdown rows linked to the deduped base observations (most recent `captureRef` per page-date).

**Output:**
- Target metadata
- `hostNameFilter` — echoed back if provided, null if not
- `attributionEntries` — array of distinct (sessionManualSource, sessionManualMedium, sessionManualCampaignName) tuples with aggregated metric trio
  - Per entry: `source`, `medium`, `campaignName`, `sessions`, `engagedSessions`, `activeUsers`
- `totalAttributedSessions` — sum of sessions across all attribution entries
- `notSetCount` — number of entries where all three attribution fields are `(not set)`
- `notSetSessionFraction` — fraction of `totalAttributedSessions` that come from fully-`(not set)` entries (decimal 0–1, null if totalAttributedSessions is 0)
- `observationCount` — number of base observations that had attribution breakdown rows in the window
- `observationsWithoutAttribution` — number of base observations with no attribution breakdown rows

**Ordering:** Attribution entries by sessions DESC, source ASC, medium ASC, campaignName ASC.

**`(not set)` honesty:** GA4 manual attribution produces significant `(not set)` volume. The surface must not hide this. The `notSetCount` and `notSetSessionFraction` fields make the noise floor explicit. Operators can see exactly how much of the attribution picture is real vs unmeasured.

**Empty-data behavior:** If no attribution breakdowns exist in the window, return 200 with an empty `attributionEntries` array and zero totals.

---

## Schema Posture

**No schema changes.**

All three surfaces are compute-on-read over existing GA4 tables.

- No new tables
- No new columns
- No new enums
- No new indexes
- No new migrations

The existing indexes (`[projectId, reportingDate]`, `[projectId, hostName, pagePath, reportingDate]`, `[projectId, ga4PropertyTargetId, reportingDate]`) support all three read surfaces efficiently.

---

## Route Conventions

- Read-only: `resolveProjectId(request)` with default fallback (safe for reads per house style)
- Cross-project non-disclosure: target lookup enforces `projectId` match; mismatch returns 404
- Thin handlers: validate params, resolve scope, query DB, delegate to pure library, return response
- Pure library: `src/lib/owned-performance/ga4/ga4-read-surfaces.ts` — no I/O, no `Date.now()`, deterministic
- All routes receive `now` as a parameter from the route handler for window computation (pure library does not call `Date.now()`)

---

## Replay Lineage Dedup

A critical design decision for this package.

The GA4 ingest model allows multiple observations for the same `(hostName, pagePath, reportingDate)` under different `captureRef` values. This is correct for the write floor — it preserves capture lineage.

But for read aggregation, counting all lineage rows inflates numbers. If a page-date was ingested twice under two different captureRefs, the sessions should not be doubled.

**Dedup rule:** For any aggregation, when multiple observations exist for the same `(hostName, pagePath, reportingDate)`, use only the row with the most recent `capturedAt`. Tie-break by `id` DESC.

This is computed at query time, not materialized. The pure library accepts pre-deduped arrays.

**Implementation approach:** The route handler performs a SQL query that partitions by `(hostName, pagePath, reportingDate)` and takes the row with `MAX(capturedAt)` (tie-break `MAX(id)`). Or equivalently, fetch all rows and dedup in-library. The judgment does not prescribe the mechanism — only the invariant: each `(hostName, pagePath, reportingDate)` contributes exactly one observation to aggregation.

---

## Boundedness

- All surfaces: bounded by `windowDays` (max 90)
- Overview top pages: bounded by `pageLimit` (max 50)
- Page trend: one page only
- Attribution: bounded by window, optionally filtered by hostname
- No "return everything" mode
- No unbounded aggregation
- No cross-target aggregation

---

## Determinism

- All ordering is explicit with stable tie-breakers
- Repeated reads over unchanged data return identical responses
- Pure library functions are deterministic given identical input
- Replay lineage dedup is deterministic (most recent capturedAt, then id DESC)
- Daily series in page trend is in fixed chronological order

---

## Honesty Rules

### Hostname honesty
- The hostname inventory shows all hostnames actually observed, not just the canonical one
- `isCanonical` flag makes it clear which hostname matches the target's declared production hostname
- Non-canonical hostnames (localhost, staging) are not hidden or merged into canonical
- If the operator wants to filter to canonical only, they can use the `hostName` filter on attribution (and a future filter on other surfaces)

### Attribution honesty
- `(not set)` values are preserved exactly as stored
- `notSetCount` and `notSetSessionFraction` make the noise floor explicit
- The surface does not overclaim attribution certainty
- If most sessions are `(not set)` attribution, the operator sees that clearly
- No synthetic "unknown" or "unattributed" category is invented — `(not set)` is the GA4 truth

### Replay lineage honesty
- The dedup rule is explicit and documented
- Aggregate numbers reflect deduped observations, not inflated lineage
- The raw observation rows with full lineage remain queryable via the write floor

### General
- Do not invent data the observations do not contain
- Do not present read routes as universal business intelligence
- Do not silently merge incompatible identity spaces
- Report empty states honestly with zero totals, not fake data

---

## Deferred

### Deferred from v1
- Per-page device breakdown (device breakdown for a specific page rather than whole target)
- Per-page attribution breakdown (attribution for a specific page)
- Page comparison (side-by-side comparison of two pages)
- Geography breakdown (not in current GA4 write floor)
- Engagement rate computation (engagedSessions / sessions — trivially derivable but not promoted)
- Cross-lane comparison (GA4 vs Search Console for the same page)
- Time-over-time change detection (week-over-week, month-over-month)
- Bounce rate or exit rate (not in GA4 observation floor)
- Event count surfaces (not in GA4 observation floor)
- MCP tool definitions (after routes are validated)
- VS Code extension integration (after routes are validated)
- Cross-target aggregation (project-wide GA4 summary)
- Schema expansion for new metrics or dimensions

### Why per-page breakdowns are deferred
The v1 overview provides target-level device and attribution summaries. Per-page breakdowns require joining through the deduped base observations to their child breakdown rows per page — feasible but adds query complexity. The target-level aggregation answers the first useful question. Per-page detail can be added as a v2 enhancement if operators need it.

### Why engagement rate is deferred
Engagement rate is `engagedSessions / sessions`. It is trivially computable from the response data. Promoting it to a named field in the response does not add information. If operators want it, they can compute it from the returned metric trio. If demand proves real, it can be added later as a derived field.

---

## Placement

All docs for this package belong under `docs/systems/veda/owned-performance/`.

Implementation code will follow existing patterns:
- Pure library: `src/lib/owned-performance/ga4/ga4-read-surfaces.ts`
- Routes:
  - `src/app/api/owned-performance/ga4/targets/[id]/overview/route.ts`
  - `src/app/api/owned-performance/ga4/targets/[id]/page-trend/route.ts`
  - `src/app/api/owned-performance/ga4/targets/[id]/attribution/route.ts`
- Hammer: `scripts/hammer/hammer-ga4-read-surfaces.ps1`
