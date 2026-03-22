# Y1 Read Surfaces — Judgment

## Purpose

This document pins the design decisions for the YouTube Search Observatory Y1 read-surface package.

It is subordinate to:
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- `docs/systems/veda/youtube-observatory/overview.md`
- `docs/systems/veda/youtube-observatory/y1-schema-judgment.md`

---

## What This Package Is

Four bounded read-only surfaces over the existing Y1 observation floor (`YtSearchTarget`, `YtSearchSnapshot`, `YtSearchElement`).

These surfaces answer immediate operator questions about what the YouTube observatory has recorded, without schema expansion, provider expansion, or materialized intelligence.

---

## What This Package Is Not

- Not a new ingest lane
- Not a schema expansion
- Not cross-lane overlap work
- Not a recommendation or scoring surface
- Not a dashboard or UI component
- Not a channel analytics system

---

## Surfaces

### 1. Target Overview

**Route:** `GET /api/seo/youtube/targets/:id/overview`

**Question answered:** What does this YouTube target currently look like?

**Scope:** Latest snapshot only. Bounded to one snapshot's worth of data.

**Output:** Target metadata, latest snapshot metadata, recent snapshot count, element count, top result types, top channels (by appearance), freshness summary for video-like items.

**Ordering:** Result types by count desc then type asc. Channels by count desc, best rank asc, channelId asc.

### 2. Result-Type Composition

**Route:** `GET /api/seo/youtube/targets/:id/result-type-composition`

**Question answered:** What is the mix of result types for this target?

**Scope:** Bounded recent window controlled by `snapshotLimit` query param (1-20, default 5).

**Output:** Counts by elementType, proportions, percentages, snapshot count included.

**Ordering:** Count desc, elementType asc.

### 3. Freshness Distribution

**Route:** `GET /api/seo/youtube/targets/:id/freshness-distribution`

**Question answered:** How fresh or stale are the observed results?

**Scope:** Latest snapshot only. Freshness buckets computed relative to snapshot `capturedAt`, not wall clock.

**Buckets:** `last24h`, `last7d`, `last30d`, `last90d`, `older` — fixed chronological order.

**Honesty:** Elements without `observedPublishedAt` (channel items, some playlist items) are reported as `withoutPublishedAt` and excluded from bucket computation. Proportions are relative to `withPublishedAt` count only.

**Ordering:** Buckets in fixed order (not by count).

### 4. Channel Footprint

**Route:** `GET /api/seo/youtube/targets/:id/channel-footprint`

**Question answered:** Which channels are repeatedly occupying this target?

**Scope:** Bounded recent window controlled by `snapshotLimit` query param (1-20, default 5).

**Output:** Per-channel: channelId, appearance count, best rank, average rank, result-type mix. Elements with null channelId (radio/mix playlists) are counted as `elementsWithoutChannel` and excluded from channel aggregation.

**Ordering:** Appearance count desc, best rank asc, channelId asc. Type mix within channel: count desc, elementType asc.

---

## Schema Posture

**No schema changes.** All four surfaces are compute-on-read over existing Y1 tables.

- No new tables
- No new columns
- No new enums
- No new indexes

The denormalized `projectId` on `YtSearchElement` enables efficient project-scoped element queries without joining through snapshots.

---

## Route Conventions

- Read-only: `resolveProjectId(request)` with default fallback (safe for reads per house style)
- Cross-project non-disclosure: target lookup enforces `projectId` match; mismatch returns 404
- Thin handlers: validate params, resolve scope, query DB, delegate to pure library, return response
- Pure library: `src/lib/seo/youtube/yt-read-surfaces.ts` — no I/O, no Date.now(), deterministic

---

## Boundedness

- Overview: latest snapshot only
- Freshness: latest snapshot only
- Composition and footprint: bounded by `snapshotLimit` (max 20)
- No "return everything" routes
- No unbounded aggregation

---

## Determinism

- All aggregation ordering is explicit with stable tie-breakers
- Repeated reads over unchanged data return identical responses
- Freshness buckets are in fixed chronological order
- Pure library functions are deterministic given identical input

---

## Source Honesty

- Null `observedPublishedAt` is never bucketed — reported separately
- Null `channelId` is never aggregated as a channel — counted separately
- `observedPublishedAt` is documented as an approximation (vendor-computed)
- Response metadata explicitly states whether data is based on latest snapshot

---

## Deferred

- Cross-lane overlap (SERP × YouTube)
- Cross-query channel footprint (project-wide)
- Multi-snapshot freshness trend
- Channel enrichment (subscriber count, upload cadence)
- Batch ingest improvements
- MCP tool definitions
- VS Code extension integration
