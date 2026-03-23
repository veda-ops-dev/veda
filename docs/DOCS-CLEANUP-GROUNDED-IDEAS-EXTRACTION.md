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

## SERP Promotions v1 Implementation-Decision Artifacts

### Resolution summary

The SERP promotions package now has the three implementation-decision artifacts needed to move from concept into coding posture. This package squeezes more signal out of existing `SERPSnapshot.rawPayload` data without schema expansion, new providers, or new ingestion lanes.

### Grounded ideas preserved
- compute-on-read is the correct posture for all four surfaces — the `items[]` array is already loaded by every existing read surface that touches `rawPayload`; promoting extracted fields to columns is not justified at v1
- featured snippet ownership is domain-level extraction from the payload's `url`/`domain` fields; no entity or brand inference beyond what the payload provides
- video carousel items in Google Organic SERPs do not expose YouTube channel IDs through DataForSEO; domain-level is the honest ceiling for occupant identity
- forum presence must use an explicit allowlist, not heuristic classification; the v1 allowlist (reddit, quora, stackexchange, stackoverflow) covers the domains that actually appear in Google organic SERPs with meaningful frequency
- stackexchange subdomain matching (`.stackexchange.com`) is correct because the network uses topic-specific subdomains
- local pack presence-only is the honest v1 surface; individual business listing extraction from local pack items has high variability and type-specific parsing risk
- a single composite route (`serp-promotions`) is cheaper and more operator-useful than four separate routes, following the keyword-overview composite pattern
- history support via `snapshotLimit` is appropriate for featured snippet owner, forum presence, and local pack; video carousel history (multi-item list comparison) is genuinely more complex and correctly deferred
- `present_unknown_owner` is a necessary status for featured snippets where the payload has a featured_snippet item but no extractable url/domain
- existing `extractFeatureSignals` already maps feature types to families; this package extends from "is it present?" to "who occupies it?" without replacing the existing detection

### Ideas explicitly rejected
- schema promotion of extracted fields to columns at v1
- YouTube channel inference from video URLs in Google Organic SERP results
- dynamic or heuristic forum domain classification
- local pack individual business listing extraction at v1
- cross-target or project-wide aggregation ("which keywords have Reddit presence?")
- scoring, recommendation, or opportunity surfaces
- new tables, enums, or migrations
- separate routes for each surface (composite is more efficient)
- cross-lane overlap work (YouTube observatory × Google SERP video items)
- "feature domination center" or dashboard-product behavior

### Active direction
- implementation complete and validated: 826 PASS / 0 FAIL / 8 SKIP
- SIL layer number assignment still deferred; will be assigned during next registry update
- MCP tool definitions and VS Code extension integration are deferred follow-on work
- video carousel history, local pack business listing extraction, and forum allowlist expansion remain deferred

## SERP Promotions v1 Implementation Complete

### Resolution summary

The SERP promotions package has moved from implementation-planning posture into implemented-and-validated repo reality. Four compute-on-read surfaces now extract structured ownership and presence information from existing `SERPSnapshot.rawPayload` data. No schema changes were required. The full coordinator run passed at **826 PASS / 0 FAIL / 8 SKIP**.

### Grounded ideas preserved
- compute-on-read is the correct posture for all four surfaces — the `items[]` array is already loaded by every existing read surface that touches `rawPayload`; promoting extracted fields to columns is not justified at v1
- featured snippet ownership is domain-level extraction from the payload's `url`/`domain` fields; `present_unknown_owner` is a necessary honesty status
- video carousel must be represented as a multi-occupant list, not a fake single owner; DataForSEO Google Organic does not expose YouTube channel IDs
- forum presence requires an explicit allowlist, not heuristic classification; the v1 allowlist (reddit, quora, stackexchange, stackoverflow) covers real SERP frequency
- `.stackexchange.com` subdomain matching is correct because the Stack Exchange network uses topic-specific subdomains
- local pack presence-only is the honest v1 surface; individual business listing extraction has high variability risk
- a single composite route is cheaper and more operator-useful than four separate routes
- `SERPSnapshot` is tuple-scoped (`projectId + query + locale + device`), not FK-linked to `KeywordTarget` — this is existing schema truth shared by all SERP read surfaces, not an oversight
- `windowDays` boundary is computed from request-time wall clock; hammer fixtures use short offsets (minutes) that cannot flake
- a separate hammer module is the cleaner boundary for a distinct bounded read contract than extending an existing SIL hammer

### Ideas explicitly rejected
- schema promotion of extracted fields to columns at v1
- YouTube channel inference from video URLs in Google Organic SERP results
- dynamic or heuristic forum domain classification
- local pack individual business listing extraction at v1
- separate routes for each surface
- cross-target or project-wide aggregation
- scoring, recommendation, or opportunity surfaces
- cross-lane overlap work (YouTube observatory × Google SERP video items)

### Active direction
- keep the four surfaces bounded and compute-on-read
- treat any future enrichment (video carousel history, local pack listings, forum allowlist expansion) as separate bounded follow-on work
- assign SIL layer number during next registry update
- MCP tool definitions and VS Code extension integration are deferred until needed

## Crawl / Indexation Observatory v1 — Docs-First Boundary Decision

### Resolution summary

The initial framing "Crawl / Indexation Observatory" was evaluated against repo truth. The conclusion is that v1 must be narrower than the name suggests. VEDA's only honest crawl/indexation data source is `ScUrlInspection` (Google URL Inspection API results), which is already captured and hammer-validated in the Search Console owned-performance lane. v1 is therefore an indexation eligibility read surface over existing data, not a new observatory domain or ingest lane.

### Grounded ideas preserved

- the only honest crawl/indexation evidence VEDA owns is `ScUrlInspection` — point-in-time Google-reported indexed state per URL
- URL Inspection is not a crawler, not a site audit, and not general site truth — source honesty must be explicit in every surface
- absence of an inspection record for a URL means VEDA has not inspected it, not that the URL is unindexed
- v1 is read-only compute-on-read over existing data — the correct next step after a validated write floor, following the YouTube/GA4/SERP Promotions pattern
- two bounded surfaces are justified: property-level indexation summary (latest inspection per URL, aggregated) and per-URL inspection history with state-change detection
- canonical alignment (googleCanonical vs userCanonical) is useful bounded interpretation that requires only existing promoted fields
- inspection history over time creates the trend dimension for the same URL — this is the time model for this lane
- a separate doc folder (`crawl-indexation/`) is justified because the interpretation concern is distinct from the SC ingest concern, even though the data source is SC

### Ideas explicitly rejected

- building a crawler inside VEDA
- site-audit platform or technical SEO command center
- sitemap monitoring (no data source exists)
- robots.txt parsing infrastructure (URL Inspection reports this per URL, but VEDA does not parse robots.txt files)
- log-file integration (no data source exists)
- claiming site-wide indexation truth from sparse per-URL inspection data
- schema changes, new tables, new ingest routes at v1
- remediation workflow or recommendations
- dashboard product behavior
- cross-lane comparison in this pass
- the name "Crawl / Indexation Observatory" at face value — v1 is honestly "Indexation Eligibility Read Surfaces"

### Active direction

- implement two bounded read surfaces per the implementation plan
- keep the lane honest about source limitations
- treat any future broader crawl data source (log files, external crawlers, BigQuery bulk export) as separate bounded work with its own doctrine

## GA4 Read Surfaces v1 Decision Artifacts

### Resolution summary

The GA4 read surfaces package has been scoped and documented in implementation-planning posture. Three compute-on-read surfaces have been defined over the existing GA4 observation floor (`Ga4PropertyTarget`, `Ga4PageObservation`, `Ga4PageBreakdown`). No schema changes are required. Docs are code-ready for implementation.

### Grounded ideas preserved
- replay lineage dedup is the critical design decision: when multiple observations exist for the same `(hostName, pagePath, reportingDate)` under different `captureRef` values, aggregation must use only the row with the most recent `capturedAt` — this prevents replay lineage from inflating aggregate numbers
- hostname honesty requires an inventory surface that shows all observed hostnames with `isCanonical` flags comparing each to the target's `canonicalHostName` — non-production traffic (localhost, staging) must not be hidden or silently merged into canonical
- attribution `(not set)` transparency requires explicit `notSetCount` and `notSetSessionFraction` fields — GA4 manual attribution produces significant `(not set)` volume and the surface must not hide this noise floor
- three routes (overview, page-trend, attribution) is the right split because the overview is a composite property-level surface, page-trend requires per-page query params, and attribution has enough distinct output shape and honesty requirements to warrant its own surface
- `windowDays` bounded to 1–90 is correct for this lane — GA4 observation history is daily-grain and 90 days is a reasonable maximum window without requiring pagination or heavy aggregation
- page-trend returns 200 with empty series for a valid target with no matching page data — this is not a 404 condition; the page simply has no observations in the window
- the `hostName` filter on the attribution route allows operators to scope attribution to production-only or any specific hostname
- in-library dedup (fetch all rows in window, dedup in pure function) is acceptable for v1 — SQL-level dedup can be introduced later if observation volume warrants it

### Ideas explicitly rejected
- schema expansion (new tables, columns, indexes)
- per-page device breakdown at v1 (adds query complexity for marginal v1 value)
- per-page attribution breakdown at v1 (same reasoning)
- engagement rate as a promoted response field (trivially derivable from metric trio)
- cross-lane GA4 + Search Console comparison (separate bounded concern)
- time-over-time change detection (week-over-week, month-over-month — useful but adds interpretation complexity beyond v1)
- cross-target project-wide aggregation
- geography breakdown (not in current GA4 observation floor)
- dashboard product behavior
- MCP or VS Code integration in this pass

### Active direction
- implementation complete and validated: 878 PASS / 0 FAIL / 9 SKIP
- per-page breakdowns and cross-lane comparison are the natural follow-on if v1 proves useful
- MCP tool definitions and VS Code extension integration are deferred follow-on work

## GA4 Read Surfaces v1 Implementation Complete

### Resolution summary

The GA4 read surfaces package has moved from implementation-planning posture into implemented-and-validated repo reality. Three compute-on-read surfaces now extract structured performance, trend, and attribution information from existing GA4 observation floor tables. No schema changes were required. The full coordinator run passed at **878 PASS / 0 FAIL / 9 SKIP**.

### Grounded ideas preserved
- replay lineage dedup is the critical correctness invariant: when multiple observations exist for the same `(hostName, pagePath, reportingDate)`, aggregation must use only the row with the most recent `capturedAt` — this prevents replay lineage from inflating aggregate numbers
- hostname honesty requires an inventory surface that shows all observed hostnames with `isCanonical` flags — non-production traffic must not be hidden or silently merged
- attribution `(not set)` transparency requires explicit `notSetCount` and `notSetSessionFraction` fields — the surface must not hide the GA4 noise floor
- three separate routes is the correct split because overview is composite property-level, page-trend requires per-page params, and attribution has distinct honesty requirements
- in-library dedup (fetch all rows, dedup in pure function) is acceptable for v1 observation volumes
- a separate hammer module is the cleaner boundary than extending the GA4 ingest hammer into a mixed concern blob
- fixture dates must be dynamic (relative to test execution time) so tests do not expire out of the default window
- empty-target behavior is achieved by seeding observations with old dates that fall outside the query window, not by creating a truly empty target

### Ideas explicitly rejected
- schema expansion (new tables, columns, indexes)
- per-page device or attribution breakdowns at v1
- engagement rate as a promoted response field (trivially derivable)
- cross-lane GA4 + Search Console comparison
- time-over-time change detection (week-over-week, month-over-month)
- cross-target project-wide aggregation
- dashboard product behavior
- MCP or VS Code integration in this pass

### Active direction
- keep the three surfaces bounded and compute-on-read
- treat any future per-page breakdown, enrichment, or cross-lane work as separate bounded follow-on
- MCP tool definitions and VS Code extension integration are deferred until needed

## SC Indexation Eligibility Read Surfaces v1 Implementation Complete

### Resolution summary

The initial crawl/indexation framing has now resolved into implemented-and-validated repo reality as a narrower package: Search Console indexation eligibility read surfaces over existing `ScUrlInspection` observations. No new observation family, no crawler, and no schema changes were required. The full coordinator run passed at **916 PASS / 0 FAIL / 11 SKIP**, and the standalone hammer module passed at **40 PASS / 0 FAIL / 0 SKIP**.

### Grounded ideas preserved
- the honest v1 shape is a read surface over existing `ScUrlInspection` rows, not a crawler lane
- indexation eligibility is a distinct interpretation concern worth its own bounded successor docs even though the source data lives in the Search Console owned-performance lane
- property-level summary and per-URL inspection history are enough for v1; anything broader would be pretending bounded inspection data is site-wide crawl truth
- source honesty requires explicit `inspected_urls_only` posture in route metadata and docs
- standalone hammer safety matters for new modules; coordinator-only assumptions should not remain hidden if the module may be run directly
- no schema changes were needed; compute-on-read over existing inspection rows was sufficient

### Ideas explicitly rejected
- building a crawler or crawl inventory
- creating a new observatory table family for v1
- inferring whole-site crawl/indexation truth from sparse inspected URLs
- turning the lane into remediation or dashboard behavior
- delaying validation even after the coordinator and standalone module were both green

### Active direction
- keep broader crawl work deferred unless a future source family justifies it explicitly
- treat any future expansion beyond Search Console inspection truth as separate bounded work
- preserve the current lane as an indexation eligibility read layer, not a generic technical SEO surface

## LLM Citations / Mentions Observatory v1 — Docs-Only Prep

### Resolution summary

The LLM observatory lane has been defined as a docs-only prep pass. Three artifacts establish the lane boundary, hammer story, and implementation plan. All are grounded by official DataForSEO documentation (10 official sources cited). Live implementation is explicitly deferred behind a non-negotiable activation gate: DataForSEO LLM Mentions credits must be enabled ($100/month minimum) and first live payload must be captured and inspected before any code is written.

### Grounded ideas preserved
- DataForSEO LLM Mentions API is the correct source family for this lane (five Live-only endpoints under the AI Optimization API umbrella)
- Platform coverage is narrow: Google AI Overviews (multi-region) and ChatGPT (US only, GPT-5) — do not pretend broader coverage
- The observation model is likely two tables: LlmMentionTarget (governance) + LlmMentionObservation (immutable, rawPayload-preserving)
- Citations (sources[] array) and search_results[] stay in rawPayload at v1 — no premature citation tables
- Write-floor-first is the correct implementation sequence
- All field/schema decisions are PROVISIONAL until first live payload capture
- Fixture-only hammer tests validate contract behavior, not provider semantics — the docs say this explicitly
- AI search volume is a DataForSEO-calculated estimate, not actual traffic — source honesty rules require this distinction

### Ideas explicitly rejected
- AI visibility scoring or ranking system
- Sentiment analysis pipeline
- Recommendation or strategy engine
- Prompt engineering workflow
- Building citation graphs or authority scoring at v1
- Cross-lane mega-merges with SERP, Search Console, or GA4 data
- Schema empire of junction tables and entity resolution before seeing actual payloads
- Dashboard product behavior

### Active direction
- Satisfy activation gate: enable DataForSEO LLM Mentions credits
- Capture and inspect first live payload from Search Mentions endpoint
- Truth-sync judgment doc against actual payload shape (resolve all PROVISIONAL markers)
- Then follow the bounded implementation sequence: schema → normalizer → ingest → read surfaces → hammer → validation

## Search Console Read Surfaces v1 Decision Artifacts

### Resolution summary

The Search Console lane now has a bounded performance read package scoped over existing `ScPageObservation` data. The honest v1 shape is two compute-on-read surfaces: a property performance overview and a page performance history surface. No schema changes are required, and replay lineage must be neutralized by latest-capture dedup before any aggregate totals are computed.

### Grounded ideas preserved
- the performance read layer belongs over `ScPageObservation`, not `ScUrlInspection`
- the right v1 shape is property overview plus page history, not a broad analytics blob
- Search Console CTR must be derived from total clicks / total impressions, not averaged blindly across rows
- Search Console position must be impression-weighted, not averaged blindly across rows
- full URL page identity should stay preserved exactly as stored
- latest-capture dedup is required to prevent replay inflation

### Ideas explicitly rejected
- query-level read surfaces in v1
- device/country/searchAppearance read surfaces in v1
- hourly reads
- dashboard-product scope
- GA4 x Search Console merged truth in the read layer
- schema expansion before existing page/day truth is fully exploited

### Active direction
- implement the two bounded read surfaces first
- validate them with a separate hammer module
- consider broader Search Console read work only after the page/day read layer is green and genuinely insufficient

## VS Code Successor Audit Preservation — Boundary / IA Freeze

### Resolution summary

The VS Code successor audit produced two classes of output:
1. active control-surface truth that needed to be promoted into docs now
2. useful future ideas that should be preserved without activating them yet

The active truth is now captured in:
- docs/systems/operator-surfaces/vscode/veda-surface.md
- docs/systems/operator-surfaces/vscode/information-architecture.md

### Grounded ideas promoted to active successor truth
- the VEDA portion of the extension must be defined explicitly rather than inferred from current commands
- the extension needs a frozen information architecture before more coding occurs
- the VEDA portion should optimize for fast orientation, observatory watch, bounded inspect surfaces, and evidence/source honesty
- current successor shape is intentionally small:
  - always visible context = environment, project, reachability, freshness
  - watch = Project Investigation Summary, SERP Weather
  - inspect = Keyword Overview
  - secondary = Keyword Volatility
- the extension gate should be repeated across all major VS Code successor docs to reduce future drift

### Preserved but intentionally deferred ideas
- Page Command Center-like page-aware inspect destination
- Search Console read-surface exposure in the extension
- GA4 read-surface exposure in the extension
- YouTube read-surface exposure in the extension
- SERP Promotions exposure in the extension
- proposal visibility surfaces
- stronger alert indicators and continuity hints
- richer route/file-aware repo context

### Explicitly reserved for Project V
- next-valid-action guidance
- sequencing/orchestration visibility
- strategic planning context
- planning-owned task direction

### Explicitly reserved for V Forge
- draft state
- revision state
- publishing readiness / publishing state
- execution or production output status

### Ideas explicitly rejected for the current VEDA extension pass
- turning the extension into a showroom for every available VEDA endpoint
- letting VEDA imply planning authority because there is only one operator
- letting VEDA imply execution authority because repo work is adjacent
- treating preserved future ideas as current coding scope merely because they were named in the audit
