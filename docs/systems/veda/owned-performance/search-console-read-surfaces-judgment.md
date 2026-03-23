# Search Console Read Surfaces v1 - Judgment

## Purpose

This document pins the design decisions for the first Search Console performance read-surface package.

It exists to answer:

```text
Now that the Search Console observation floor and indexation-eligibility read surfaces exist,
what bounded performance read surfaces should VEDA expose over existing ScPageObservation data
without opening a query-analysis warehouse or dashboard blob?
```

This is an implementation-decision artifact.
It is subordinate to the owned-performance doctrine, Search Console schema judgment, and system invariants.
It is not a dashboard brief.
It is not a generic analytics wishlist.

---

## Authority and Inputs

Read this under:

- `docs/architecture/V_ECOSYSTEM.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/VEDA_WAVE_2D_CLOSEOUT.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- `docs/architecture/architecture/veda/observatory-models.md`
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/overview.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- `docs/systems/veda/owned-performance/search-console-implementation-plan.md`

This document is subordinate to those surfaces.

---

## Current Repo Reality

The Search Console write floor already exists and is validated.

That means VEDA already has:

- `ScPropertyTarget`
- `ScPageObservation`
- `ScUrlInspection`
- `POST /api/owned-performance/search-console/ingest`
- `POST /api/owned-performance/search-console/inspect`

It also now has a separate indexation-eligibility read package over `ScUrlInspection`.

What is still missing is the bounded performance read layer over `ScPageObservation`.

---

## Exact v1 Boundary

**Search Console Read Surfaces v1** is a bounded, read-only, compute-on-read package over existing `ScPageObservation` rows.

It is:

- property-target scoped
- page-performance scoped
- page/day/final-data scoped
- based only on existing stored Search Analytics observations

It is not:

- query-level reporting
- device/country/searchAppearance reporting
- hourly reporting
- a generic analytics explorer
- a dashboard product
- a merged GA4/Search Console truth surface
- a remediation or recommendation layer

---

## Approved v1 Surfaces

### 1. Property performance overview

**Question answered:**

```text
What does this Search Console property look like over a bounded recent window,
using only existing page/day final observations?
```

Minimum useful output:

- target metadata
- earliest / latest reporting date in the bounded window
- total deduped page-day count
- total clicks
- total impressions
- weighted CTR derived from totals
- impression-weighted average position
- top pages summary

The overview may include a top-pages bucket directly in the response so long as it stays bounded.

### 2. Page performance history

**Question answered:**

```text
How has one page performed over time in Search Console,
using bounded page/day observations for that exact page URL?
```

Minimum useful output:

- exact page URL requested
- daily series ordered deterministically
- clicks / impressions / ctr / position per day
- earliest / latest date in returned history
- total clicks / impressions for the returned series

The page identity must stay the full URL as stored in `ScPageObservation`.
No path normalization.

---

## Why Only These Surfaces

These two surfaces are enough to make the existing Search Console floor speak back without pretending the lane is bigger than it is.

They align to the current schema reality:

- page-level daily final observations only
- full-URL page identity
- no query table
- no device/country tables
- no hourly table

Anything broader in v1 would either:

- overclaim from missing dimensions, or
- force a schema expansion that has not been justified.

---

## Dedup Rule

Search Console read surfaces must protect against replay lineage inflation.

When more than one `ScPageObservation` exists for the same:

- `scPropertyTargetId`
- `page`
- `reportingDate`

across different `captureRef` values, the read layer must use **only the latest captured row**.

The dedup rule is:

1. newest `capturedAt` wins
2. if `capturedAt` ties, highest `id` wins

This prevents repeated captures of the same provider truth from inflating overview totals and page history.

---

## Time and Window Posture

V1 is bounded-window only.

### Default window
- `windowDays = 30`

### Allowed range
- `1..90`

The route may compute its window cutoff from request-time wall clock.
That is acceptable so long as:

- the behavior is documented
- the hammer fixtures stay comfortably inside the window
- the response metadata states that a bounded window was applied

No unbounded full-history routes in v1.

---

## Aggregation Honesty Rules

### Clicks and impressions
These may be summed across deduped rows.

### CTR
Do not average stored CTR values naively.
Use:

```text
totalClicks / totalImpressions
```

when total impressions are greater than zero.

### Position
Do not average stored position values naively.
Use an **impression-weighted average position** over deduped rows.

If impressions are zero for all included rows, position should be `null` rather than invented.

These rules keep the surfaces honest relative to Search Console row semantics.

---

## Route Posture

Approved route family:

- `GET /api/owned-performance/search-console/targets/:id/performance-overview`
- `GET /api/owned-performance/search-console/targets/:id/page-performance-history?page=<encoded-url>`

### performance-overview query params
- `windowDays` - optional, default `30`, range `1..90`
- `pageLimit` - optional, default `20`, range `1..50`

### page-performance-history query params
- `page` - required exact full URL
- `windowDays` - optional, default `30`, range `1..90`

Routes must remain:

- thin
- project-scoped
- cross-project non-disclosing
- read-only
- deterministic

---

## Library Posture

Expected pure library:

- `src/lib/owned-performance/search-console/sc-performance-read-surfaces.ts`

Expected concerns:

- dedup latest page-day rows
- compute property overview aggregates
- compute page history series
- deterministic ordering
- response metadata

No I/O.
No `Date.now()`.
No DB access.
No request parsing.

---

## Deterministic Ordering Rules

### Property overview top pages
Order by:

1. clicks desc
2. impressions desc
3. page asc

### Page history series
Order by:

1. reportingDate asc
2. id asc (tie-break if needed after dedup this should normally be moot)

### Repeated reads
Repeated reads over unchanged data must return identical order.

---

## Response Honesty Rules

Responses must state boundedness and scope clearly.

At minimum, response metadata should include things like:

- surface name
- window applied
- target scope
- dedup applied

The overview must not pretend to summarize missing dimensions.
The history route must not pretend to be query-level history.

---

## Schema Posture

**No schema changes.**

V1 uses existing:

- `ScPropertyTarget`
- `ScPageObservation`

No new tables.
No new columns.
No new enums.
No new indexes.
No migrations.

---

## Explicit Deferrals

The following are explicitly deferred:

- query-level read surfaces
- device/country/searchAppearance read surfaces
- hourly read surfaces
- multi-surface analytics blobs
- GA4 x Search Console comparison surfaces
- alerting / anomaly detection
- MCP tool definitions
- VS Code extension integration
- dashboards
- recommendation or optimization guidance

---

## Final Judgment

The correct v1 Search Console performance package is:

```text
two bounded read-only surfaces
over existing ScPageObservation data
with latest-capture dedup
and honest aggregation rules
```

That is enough to make the Search Console performance floor useful without turning VEDA into an SEO warehouse.


