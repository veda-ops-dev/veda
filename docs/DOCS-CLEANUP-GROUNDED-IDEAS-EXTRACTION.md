# Docs Cleanup - Grounded Ideas Extraction

## Purpose

This document preserves grounded ideas extracted from reviewed legacy docs, partial rewrites, and successor work so useful insights are not lost during cleanup.

It is not canonical architecture truth.
It is a salvage and extraction surface subordinate to the active authority chain.

Canonical truth remains:
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/VEDA_WAVE_2D_CLOSEOUT.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- active successor docs under `docs/systems/`

---

## Extraction format

For each resolved cluster, preserve only:
- what was actually learned
- what was rejected
- what direction remains active

Do not preserve stale planning prose for its own sake.
Do not elevate speculative notes into authority truth.
Do not duplicate canonical docs here unless a short extracted summary is genuinely useful.

---

## YouTube / SEO / observatory cleanup clusters

### Cluster rules

- Preserve only grounded implementation or doctrine ideas.
- Reject planning/execution ownership leakage.
- Keep platform-specific observability ideas bounded.

---

## Source / capture cleanup clusters

### Cluster rules

- Preserve observatory capture ideas.
- Reject workflow and editorial ownership.

---

## Operator-surface cleanup clusters

### Cluster rules

- Preserve portability and API-surface ideas.
- Reject hidden state and local-business-logic drift.

---

## Search-intelligence / observatory cleanup clusters

### Cluster rules

- Preserve entity + observation + time + interpretation patterns.
- Reject score blobs, dashboard theater, and planning drift.

---

## GA4 API Proving Pass - First Real Property Slice

### Resolution summary

The first successful GA4 Data API pass moved the owned-performance lane past pure API uncertainty. On the proving property, the API confirmed both live production hostname reality (`www.vedaops.dev`) and prior local proving hostname reality (`localhost`). It also confirmed that manual UTM attribution is recoverable through the API even when the GA4 UI still shows `(not set)` on this tiny property.

### Grounded ideas preserved
- For this lane, the GA4 Data API is a more trustworthy truth surface than the GA4 UI when the property is tiny and fresh
- Hostname/environment separation is real and must be modeled honestly: production hostname and localhost proving traffic are distinct surfaces
- Manual session attribution is queryable through `sessionManualSource`, `sessionManualMedium`, and `sessionManualCampaignName`
- Early proving should distinguish between UI ambiguity and API-confirmed truth instead of treating the UI as final authority
- The lane is not yet at schema authority, but API access is no longer a blocking unknown

### Ideas explicitly rejected
- Treating `(not set)` in the GA4 UI as proof that manual attribution failed completely
- Treating localhost and production hostnames as one fuzzy identity surface
- Continuing to rely on UI screenshot archaeology once the API can answer the question directly

### Active direction
- Expand the bounded API pass slightly, then decide whether GA4 is ready for schema judgment, hammer story, and implementation plan

## GA4 Owned-Performance Implementation-Decision Artifacts

### Resolution summary

The owned-performance lane now has the three implementation-decision artifacts needed to move from proving/API validation into coding posture:
- `ga4-schema-judgment.md`
- `ga4-hammer-story.md`
- `ga4-implementation-plan.md`

The schema judgment is now pinned around a narrow page/day/host observation floor, with device and manual attribution preserved as subordinate breakdowns instead of polluting the base identity.

### Grounded ideas preserved
- `hostName + pagePath + reportingDate` is the correct v1 base identity posture
- `sessions`, `engagedSessions`, and `activeUsers` are the justified base metric trio
- hostname/environment separation is real and must remain explicit (`www.vedaops.dev` vs `localhost`)
- device category is compatible enough to keep as a breakdown surface
- manual session attribution is real but still mixed with `(not set)`, so it belongs in a subordinate breakdown surface
- the correct GA4 implementation sequence is schema -> normalizer -> request schema -> ingest route -> fixtures -> hammer -> build/validation

### Ideas explicitly rejected
- making source/campaign part of the base uniqueness identity
- merging localhost proving traffic into the canonical production host
- designing read routes before the write floor is hammer-valid
- broad analytics/dashboard ambition in the first coding pass

### Active direction
- implement the GA4 observation floor per the new schema judgment, hammer story, and implementation plan
- keep the first coding pass narrow and operator-triggered
- defer read routes until the write floor is hammer-valid

## Search Console Owned-Performance Implementation-Decision Artifacts

### Resolution summary

The Search Console lane now has the three implementation-decision artifacts needed to move from doctrine into coding posture. Official Google API research was completed against Search Console documentation before schema decisions were made.

### Grounded ideas preserved
- SC `reportingDate` is `YYYY-MM-DD` (different from GA4's `YYYYMMDD`) - each lane stores dates in the format its provider uses
- page-level daily final data is the correct v1 floor - query-level hits row limits fastest and is the most expensive API query shape per Google's load quota docs
- `dataState` field is present in schema even though v1 only stores `"final"` - prevents future migration when fresh/hourly support is added
- SC API returns top rows only sorted by clicks descending - the lane must not pretend absent pages were observed and found to have zero performance
- URL Inspection is point-in-time Google-reported indexed-state truth for one URL - not a live crawl, not general site truth
- SC page identity is a full URL (scheme + hostname + path) - different from GA4 path-only identity; cross-lane joins require explicit reconciliation
- existing `SearchPerformance` model is not modified - new properly-governed tables with captureRef, rawPayload, dataState, and property-target governance
- BigQuery bulk export is a future escalation path (push-based, no row limits, requires GCP billing) - not v1
- `clicks`/`impressions` stored as `Int` (semantic counts; raw provider doubles preserved in `rawPayload`; non-integer counts rejected explicitly)
- `ctr`/`position` stored as `Float` (genuinely non-integer values)
- `propertyType` governed by `ScPropertyType` Prisma enum (`domain`, `url_prefix`) - small governed set, DB-level constraint preferred

### Ideas explicitly rejected
- query-level observation in v1 floor (deferred - warehouse sprawl risk, most expensive API shape)
- hourly observation in v1 (deferred - always non-final, adds complexity without answering core v1 question)
- merging GA4 and SC into one observation table or one identity space
- aggressive URL rewriting at ingest (SC URLs should be preserved as reported)
- treating URL Inspection results as general crawl or site-state truth
- BigQuery-first architecture at v1
- repurposing the legacy `SearchPerformance` model
- storing clicks/impressions as Float (they are counts; raw doubles preserved in rawPayload)
- storing propertyType as plain string (small governed set, DB enum preferred)

### Active direction
- implement the SC observation floor per the new schema judgment, hammer story, and implementation plan
- two ingest routes: Search Analytics + URL Inspection
- keep the first coding pass narrow: page-level daily final only
- defer read routes until the write floor is hammer-valid
- defer query-level, hourly, and breakdown dimensions to bounded future expansions

## Search Console Owned-Performance v1 Implementation Complete

### Resolution summary

The Search Console lane has now moved from doctrine and implementation-planning posture into implemented-and-validated repo reality. The v1 observation floor exists in code, schema, routes, fixtures, and hammer coverage, and the full coordinator run passed at **761 PASS / 0 FAIL / 11 SKIP**.

### Grounded ideas preserved
- Search Console needed its own bounded observation floor rather than reuse of the legacy SearchPerformance model
- Search Analytics and URL Inspection remain separate source families with separate routes and separate observation semantics
- page/day final Search Analytics truth is enough for v1 and remains more honest than query/hourly/blob ambition
- full URL identity should be preserved exactly at ingest for SC page observations
- whole-number numeric provider counts can be accepted and stored as Int; fractional counts must be rejected explicitly; no silent rounding or truncation
- ScPropertyType as a small governed enum is the correct constraint posture for property identity
- URL Inspection remains point-in-time Google-reported state for one URL, not a crawler or general site-state surface
- hammer-first validation is what turned the lane from plausible into real

### Ideas explicitly rejected
- broadening v1 into query-level, hourly, device/country/searchAppearance breakdowns
- merging Search Console and GA4 into one table or one route family
- aggressive SC URL normalization at ingest
- treating URL Inspection as site-wide crawl truth
- calling the lane done before coordinator validation was green

### Active direction
- keep Search Console read routes deferred until there is a bounded need and explicit judgment for them
- treat future query/hourly/breakdown expansion as separate bounded work
- preserve the current narrow observation-floor posture unless a future lane decision explicitly broadens it

## YouTube Observatory Y1 Read Surfaces Implementation Complete

### Resolution summary

The YouTube lane has now moved from write-floor-only observability into implemented-and-validated read-surface reality. Four bounded read-only surfaces now exist over the existing Y1 tables, the package required no schema expansion, and the full coordinator run passed at **788 PASS / 0 FAIL / 11 SKIP**.

### Grounded ideas preserved
- the correct next move after a validated YouTube write floor was bounded read surfaces, not a new ingest lane
- overview and freshness should be latest-snapshot surfaces, not fake blended "current state" across many captures
- result-type composition and channel footprint are clean compute-on-read surfaces over bounded recent snapshots
- freshness must be computed relative to snapshot `capturedAt`, not wall clock, to preserve determinism
- null `observedPublishedAt` values must remain explicit and excluded from freshness buckets rather than silently bucketed
- null `channelId` values must remain explicit and excluded from channel aggregation rather than turned into fake channels
- deterministic ordering and explicit tie-breakers matter just as much on read surfaces as on write surfaces
- a separate hammer module for read surfaces is the cleaner validation boundary than mutating the Y1 ingest hammer into a mixed concern blob
- no schema changes were needed; the existing `YtSearchTarget`, `YtSearchSnapshot`, and `YtSearchElement` tables were sufficient for the bounded read package

### Ideas explicitly rejected
- cross-lane SERP × YouTube overlap in this pass
- project-wide cross-query channel footprint in this pass
- channel scoring, recommendation, or strategy surfaces
- schema expansion just to make read routes feel more product-like
- treating read routes as dashboard-product permission to become unbounded analytics blobs
- inventing freshness or channel identity where the stored evidence is null or absent

### Active direction
- keep YouTube read routes bounded and compute-on-read
- treat any future overlap work, enrichment, or operator-surface integration as separate bounded follow-on work
- use the newly validated YouTube read package as the model for squeezing more signal out of existing observatory data before opening another large ingest lane
