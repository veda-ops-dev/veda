# Docs Cleanup Tracker

## Purpose

This document tracks the cleanup status of remaining docs during the post-Wave-2D alignment pass.

It exists so we can answer, at any point:

- what has been reviewed
- what was classified
- what is being rewritten
- what is being archived
- what successor docs are needed
- what ideas were extracted into the grounded salvage layer

This is a workflow tracker, not canonical architecture truth.

Canonical truth remains:

- `docs/architecture/V_ECOSYSTEM.md`
- `docs/VEDA_WAVE_2D_CLOSEOUT.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- `docs/systems/veda/observatory/EVENT-VOCABULARY.md`

Related working doc:
- `docs/DOCS-CLEANUP-GROUNDED-IDEAS-EXTRACTION.md`

---

## Status Legend

- `pending` — not yet reviewed
- `reviewed` — read and classified
- `rewrite-needed` — useful but stale; replacement or rewrite needed
- `move-planned` — has a likely target in the new docs structure
- `archive-planned` — should be archived after extraction/classification
- `active-survivor` — appears to survive as an active doc after rewrite/move
- `historical-only` — retain only as archive/history
- `legacy-reference` — implementation or doc remains useful as evidence/input, but is not active architecture truth

---

## VEDA tool list note

- added `docs/systems/operator-surfaces/mcp/veda-tool-list.md` as the portable VEDA tool reference for building additional MCP servers and other API-driven operator surfaces
- this complements the MCP registry by focusing on the VEDA capability list, required inputs, scope behavior, and portability rules rather than just the current server inventory

---

## Audit notes — what to watch for

These are recurring patterns identified during MCP tool audits.  
They are not tool-specific bugs, but structural risks that must be preserved or monitored across implementations.

### 1. Shared handler coupling (junction writes)

Applies to:
- create_cg_page_topic
- create_cg_page_entity

Both rely on a shared handler pattern (handleCreateCgJunction).

What to watch:
- handler assumes identical body shape across routes
- handler assumes identical optional role behavior
- handler assumes identical validation expectations

If any route diverges (extra fields, different defaults, different invariants),
the shared handler must be split or adjusted.

---

### 2. Enum drift between MCP and API

Applies to:
- page roles
- link roles
- publishing states

What to watch:
- MCP input enums must match server Zod enums exactly
- no extra values in MCP
- no missing values from API

If enums diverge, MCP becomes a silent source of invalid requests.

---

### 3. Optional field semantics (undefined vs empty)

Applies broadly to write tools.

What to watch:
- undefined means "not provided"
- empty string must not bypass validation
- handlers must use explicit checks (e.g. !== undefined)

---

### 4. Cross-project non-disclosure

Applies to all project-scoped writes.

What to watch:
- cross-project references must return 404
- not 403
- not descriptive errors

---

### 5. Uniqueness invariants enforced at API layer

Examples:
- pageId + entityId
- pageId + topicId
- pageId + schemaType

What to watch:
- MCP must not attempt to enforce uniqueness
- API is the source of truth
- MCP only forwards valid shape

---

These rules are part of the VEDA system invariants and must be preserved across all operator surfaces.


---

## Roadmap reconciliation note

- `docs/ROADMAP.md` Phase 3 has been reconciled to repo reality and is now marked `complete`
- reconciliation basis: MCP audit/documentation work was already completed in practice and recorded by commits `ab4a622` and `2a90e81`
- practical next execution lane remains Phase 4 — Ingestion Pipeline Validation
- this status reconciliation is a control-surface update, not a new architecture decision

## Phase 4 ingestion audit correction

- Phase 4 ingestion audit (docs/audits/phase4-ingestion-audit.md) found roadmap text drift only
- Route reference corrected: `POST /api/seo/ingest` → `POST /api/seo/ingest/run` in docs/ROADMAP.md
- "Already implemented" reference tightened: `src/app/api/seo/ingest/` → `src/app/api/seo/ingest/run/`
- Hammer modules and fixture scripts were already aligned to the correct route
- No implementation bug found; no code changes required
- Credential provisioning (DATAFORSEO_LOGIN/PASSWORD) is an operator decision, not a doc or code gap

## Phase 4 completion note

- Phase 4 is now complete in docs/ROADMAP.md
- retained docs/audits/phase4-ingestion-audit.md as the audit record for the route-reference correction
- route reference correction preserved: POST /api/seo/ingest → POST /api/seo/ingest/run
- scripts/hammer/hammer-dataforseo-ingest.ps1 now self-bootstraps s3KtId when standalone execution lacks SIL-3 coordinator context
- validated new full coordinator baseline: **680 PASS / 0 FAIL / 10 SKIP**
- no schema changes or endpoint additions were required to close Phase 4

## Phase 5 documentation alignment — path-truth corrections

- 18 active docs had broken path references due to nesting drift: they used `docs/architecture/X` instead of `docs/architecture/architecture/X`
- All 18 files corrected to use the actual nested paths
- Duplicate `V_ECOSYSTEM.md` resolved: `docs/architecture/V_ECOSYSTEM.md` kept as canonical; `docs/architecture/architecture/V_ECOSYSTEM.md` deleted
- Duplicate `SCHEMA-REFERENCE.md` resolved: `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md` kept as canonical (per ROADMAP "Read This First"); `docs/architecture/veda/SCHEMA-REFERENCE.md` deleted; empty `docs/architecture/veda/` directory removed
- 5 additional active docs corrected from `docs/architecture/veda/SCHEMA-REFERENCE.md` to the nested canonical path
- Legacy provenance refs (`docs/archive/`, `docs/VSCODE-EXTENSION-*.md`) in successor "Supersedes" sections left intact — they document what each doc replaced in the legacy repo
- Phase 4 status updated to complete in ROADMAP (680 PASS / 0 FAIL / 10 SKIP)
- `docs/architecture/architecture/` nesting retained as-is; path references now consistently use the correct nested form

## Phase 6 operator surface foundation

- `extensions/veda-vscode/` created as the successor VS Code extension
- This is a new structure, not a rehab of the legacy `vscode-extension/` from `C:\dev\veda`
- Extension is a thin API consumer: no Prisma, no DB, no local business logic, no hidden mutation
- Two read surfaces wired: SERP weather (project-level) and keyword volatility (focused diagnostic)
- Both surfaces use existing hammer-validated API routes
- No new routes or schema were required
- No endpoint rules or schema rules were triggered
## Phase 7 legacy decommission

- Active reference audit run across all clean repo files: src/, scripts/, mcp/, extensions/, all configs — 0 active code/script/config leaks
- All 30 legacy path references in docs classified: historical provenance only or self-referential roadmap language
- No active workflow dependency on `C:\dev\veda` found
- `ARCHIVED.md` written to `C:\dev\veda` — explicit archival marker placed in legacy repo root
- Legacy repo is now explicitly decommissioned; it is not renamed/deleted (provenance preserved), but it is marked non-operational
- ROADMAP.md Phase 7 status updated to complete; sequencing summary updated
- Clean repo is the sole operational repository
## Roadmap consolidation — post-reconstruction

- `docs/ROADMAP.md` rewritten from reconstruction execution diary to post-reconstruction control surface
- Completed phases 0–7 compressed into short closeout summaries — outcomes preserved, implementation target lists removed
- Definition-of-done section added as explicit operational criteria (8 criteria, all currently met)
- Future work separated into: maintenance (apply when needed), optional bounded enhancements, belongs-outside-VEDA
- Drift-bait removed: stale "immediate updates required" language, intermediate checkpoint detail, repeated target lists, duplicated phase scaffolding
- Self-referential "eliminate dependency on C:\dev\veda" mission statement removed — that mission is complete
- System invariants, non-goals, and implementation pattern preserved in condensed form
- Provenance section added recording legacy repo origin coordinates
- VEDA is operationally complete per explicit definition-of-done criteria

## YouTube observatory successor docs

- Added new successor doc set under `docs/systems/veda/youtube-observatory/`
- Canonical doc names are now:
  - `overview.md`
  - `observatory-model.md`
  - `ingest-discipline.md`
  - `validation-doctrine.md`
- These docs define YouTube inside VEDA as an observability-only lane, not a publishing, planning, or execution system
- Placement rule established: future YouTube observatory docs belong only under `docs/systems/veda/youtube-observatory/`
- Naming rule established: lowercase, hyphen-separated, functional successor names only; no new root-level `VEDA-YOUTUBE-*.md` fossils
- Historical YouTube/SEO docs from `C:\dev\veda\docs` remain salvage input only, not active truth
- This is a control-surface and doctrine addition; no schema or route authority was created by these docs alone

## YouTube observatory Y1 research artifacts

- Added `docs/systems/veda/youtube-observatory/Y1-RESEARCH-BRIEF.md` — bounded research brief defining five research buckets before schema/route design
- Added `docs/systems/veda/youtube-observatory/Y1-STEP1-INSPECTION-REPORT.md` — Step 1 payload inspection report; documents live DataForSEO YouTube Organic SERP field truth
- Added `docs/systems/veda/youtube-observatory/y1-payload-findings.md` — findings note recording confirmed and unverified payload facts from live inspection
- Added `scripts/yt-payload-inspect.mjs` — inspection script for running remaining query sample passes; not production code
- These are research-phase artifacts; no schema or route authority has been established yet
- Placement rule followed: all YouTube observatory docs under `docs/systems/veda/youtube-observatory/` only

## Owned-performance observatory successor docs

- Added initial successor doc set under `docs/systems/veda/owned-performance/`
- First-pass docs (existed prior): `overview.md`, `ga4-observatory.md`, `instrumentation-and-access.md`
- GA4 doctrine pack completed in this pass:
  - `overview.md` — revised: authority chain updated, Search Console lane now listed as a separately documented companion lane, new lane docs listed
  - `ga4-observatory.md` — revised: attribution model decision noted as required pre-schema step, observatory-model.md and ga4-research-brief.md cross-referenced
  - `instrumentation-and-access.md` — revised: instrumentation.ts ≠ GA4 clarification added, @next/third-parties noted as official path, vedaops.dev proving surface note added, research brief cross-referenced
  - `observatory-model.md` — created: entity model, observation model, joinability posture, time semantics, truth surface split, interpretation boundary, out-of-scope constraints
  - `ingest-discipline.md` — created: operator-triggered default, project scoping, joinability posture at boundary, raw evidence vs promoted fields, time discipline, idempotency posture, event logging/atomicity
  - `validation-doctrine.md` — created: hammer expectations, fixture-based vs live-source posture, PASS/FAIL/SKIP guidance, minimum v1 validation floor
  - `ga4-research-brief.md` — created: six priority-ranked research buckets, failure modes, bounded research sequence before schema/route judgment
- Search Console doc pack added under `docs/systems/veda/owned-performance/`:
  - `search-console-overview.md` — created: lane purpose, authority order, GA4 separation, boundary rules, placement/naming rules
  - `search-console-observatory.md` — created: doctrine-level definition of Search Console as a Google Search visibility and inspection observatory surface; bounded first questions and source-honesty posture
  - `search-console-observatory-model.md` — created: entity model, observation families, time semantics, identity/joinability posture, truth-surface split, interpretation boundary
  - `search-console-ingest-discipline.md` — created: operator-triggered ingest rules, project scoping, minimal-normalization posture, Search Analytics boundedness, URL Inspection discipline, idempotency posture
  - `search-console-validation-doctrine.md` — created: fixture-based validation posture, dimension-shape preservation, freshness/finality rules, inspection source-honesty expectations, minimum v1 validation floor
  - `search-console-research-brief.md` — created: seven research buckets, priority ranking, failure modes, bounded research sequence before schema/route judgment
- Placement rule in force: all owned-performance docs belong only under `docs/systems/veda/owned-performance/`
- Naming rule in force: lowercase, hyphen-separated, functional names
- No schema tables or route contracts were created by any of these docs
- No live GA4 or Search Console property has been accessed in repo workflow; the research briefs define what must happen before schema/route judgment is permitted
- `https://www.vedaops.dev/` remains noted as a possible small-scope proving surface for instrumentation sanity and joinability confirmation

## YouTube observatory Y1 implementation-decision artifacts

- Strict audit performed against all seven YouTube lane docs; readiness verdict: almost ready, blocked by two missing implementation-planning artifacts
- Doctrine pack confirmed strong and internally consistent; payload research confirmed sufficient for schema design
- Three new implementation-decision docs created:
  - `docs/systems/veda/youtube-observatory/y1-schema-judgment.md` — pins the three-table shape (YtSearchTarget, YtSearchSnapshot, YtSearchElement), column decisions, uniqueness keys, EventLog integration, ingest route contract, and normalizer contract
  - `docs/systems/veda/youtube-observatory/y1-hammer-story.md` — defines actual test cases across nine categories before route code exists: target-definition, snapshot ingest, element-row, project isolation, determinism/ordering, mixed-result-type, malformed input, read/write boundary, transaction atomicity
  - `docs/systems/veda/youtube-observatory/y1-implementation-plan.md` — bounded eight-step implementation sequence with done criteria; subordinate to ROADMAP as optional bounded enhancement
- Minor revision applied to `observatory-model.md`: Y1 identity posture note added (identity lives on element rows at Y1, not in a separate lookup table)
- Minor revision applied to `Y1-RESEARCH-BRIEF.md`: status annotations added to all five research buckets reflecting resolution from payload inspection
- Minimal ROADMAP.md update: one line added under Optional Bounded Enhancements referencing `y1-implementation-plan.md`
- Placement rule followed: all new docs under `docs/systems/veda/youtube-observatory/` only
- No application code written; no schema migration applied; no routes created
- These are implementation-decision artifacts bridging doctrine/research to coding posture

## YouTube observatory Y1 implementation complete

- Y1 observation floor implemented: schema migration, pure normalizer, ingest route, hammer module
- Full coordinator baseline: **705 PASS / 0 FAIL / 11 SKIP**
- Schema adds: `YtSearchTarget`, `YtSearchSnapshot`, `YtSearchElement` + `EntityType` and `EventType` enum extensions + `Project` reverse relations
- Route: `POST /api/seo/youtube/search/ingest` — thin handler, Zod `.strict()`, find-or-create target, 60s idempotency gate, atomic write with EventLog
- Normalizer: `src/lib/seo/youtube/normalize-yt-search.ts` — pure, type-branching, atomic rejection on missing `rank_absolute` or `type`
- Hammer: `scripts/hammer/hammer-youtube-y1.ps1` registered in both parse-check and run sections of `api-hammer.ps1`
- `SCHEMA-REFERENCE.md` updated with YouTube Search Observatory section (domain 5)

## YouTube Y1 playlist verification pass — truth-sync

- Playlist-heavy verification pass completed: query `lofi playlist`, 20 items, 5 `youtube_playlist` items
- `playlist_id` confirmed as a direct field on all playlist items
- `channel_id` present on 4/5 playlist items; null on 1/5 (radio/mix-style, `RD`-prefixed `playlist_id`)
- The null case is a real YouTube result (auto-generated radio/mix playlist with no owning channel), not a malformed payload
- Schema implication: `channelId` remains nullable on `YtSearchElement` at Y1 — this is now confirmed schema truth, not temporary migration caution
- Docs updated to reflect this finding:
  - `y1-schema-judgment.md` — channelId section rewritten from "NOT NULL with caution" to "nullable by design"
  - `Y1-STEP1-INSPECTION-REPORT.md` — section 9 added (Playlist Verification Pass); sections 5, 6.5, 7 updated
  - `y1-payload-findings.md` — playlist findings added; unverified section narrowed; recommended next step updated
  - `y1-implementation-plan.md` — step statuses updated to reflect completed implementation and playlist pass
- Grounded ideas extraction update: `channelId` nullable caveat upgraded from "low-risk" to "confirmed by live evidence"
- Working artifacts NOT committed: `scripts/yt-playlist-raw.json`, `scripts/yt-playlist-pass-results.json`, `scripts/yt-inspect.ps1`, `scripts/yt-payload-inspect.mjs`

## GA4 proving surface findings

- Added `docs/systems/veda/owned-performance/ga4-proving-surface-findings.md`
- Records first live-property confirmation from the bounded `vedaops.dev` GA4 proving surface
- Confirmed truths recorded:
  - production GA4 collection is live on `https://www.vedaops.dev/`
  - route-level tracking works in production for `/`, `/about`, `/contact`
  - `pagePath` is clean on the proving surface so far
- This note does **not** authorize schema or routes; API metadata/compatibility, hostname reality, and source/medium usefulness remain open
- Placement rule followed: working findings note added under `docs/systems/veda/owned-performance/` only

## GA4 API proving pass - first real-property slice

- `ga4-proving-surface-findings.md` updated after the first successful GA4 Data API pass
- API-confirmed hostname reality:
  - `www.vedaops.dev` for live production traffic
  - `localhost` for prior local proving traffic
  - no Vercel preview hostname appeared in the first API slice
- API-confirmed manual session attribution rows:
  - `test / manual / ga4_proving_clean`
  - `test / manual / ga4_proving`
- The GA4 UI remained misleading on this tiny property (`(not set)`), so API truth now outranks UI interpretation for hostname/manual attribution questions
- Metadata and first compatibility slice confirmed for:
  - dimensions: `hostName`, `pagePath`, `date`, `sessionManualSource`, `sessionManualMedium`, `sessionManualCampaignName`
  - metrics: `sessions`, `engagedSessions`, `activeUsers`
- Lane remains pre-schema, but no longer blocked by pure API uncertainty

## GA4 owned-performance implementation-decision artifacts

- Added `docs/systems/veda/owned-performance/ga4-schema-judgment.md`
- Added `docs/systems/veda/owned-performance/ga4-hammer-story.md`
- Added `docs/systems/veda/owned-performance/ga4-implementation-plan.md`
- Schema judgment pins the three-table minimum shape:
  - `Ga4PropertyTarget`
  - `Ga4PageObservation`
  - `Ga4PageBreakdown`
- First API-backed judgment established:
  - `hostName + pagePath + reportingDate` is the v1 floor
  - `sessions`, `engagedSessions`, `activeUsers` are the base metric trio
  - `deviceCategory` is a justified breakdown dimension
  - manual session attribution is preserved as a subordinate breakdown, not the base identity
- Hammer story now defines the v1 validation floor before code exists
- Implementation plan now defines the straight-line sequence from schema to hammer validation
- Lane is now in implementation-planning posture, not just doctrine/proving posture

## Search Console owned-performance implementation-decision artifacts

- Official Google API research completed against Search Console documentation (Search Analytics query, URL Inspection, Usage Limits)
- `search-console-research-brief.md` updated with API research findings section
- Added `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- Added `docs/systems/veda/owned-performance/search-console-hammer-story.md`
- Added `docs/systems/veda/owned-performance/search-console-implementation-plan.md`
- `docs/systems/veda/owned-performance/overview.md` updated with new SC implementation-decision doc references
- Schema judgment pins three-table minimum shape:
  - `ScPropertyTarget`
  - `ScPageObservation`
  - `ScUrlInspection`
- Key API-grounded judgments:
  - `reportingDate` stored as `YYYY-MM-DD` string (SC API format, different from GA4's `YYYYMMDD`)
  - v1 is page-level daily final data only
  - query-level and hourly observations deferred from v1
  - device/country breakdowns deferred from v1
  - BigQuery bulk export out of scope for v1
  - URL Inspection is point-in-time per URL, not general site truth
  - `clicks`/`impressions` stored as `Int` (semantic counts); `ctr`/`position` stored as `Float`
  - `dataState` field present for future fresh-data support
  - page URLs preserved as full URLs (SC identity includes scheme + hostname)
  - existing `SearchPerformance` model is not modified or replaced
- Hammer story covers: target governance, page observation ingest, URL inspection ingest, project isolation, date format correctness, source honesty, replay behavior, malformed input rejection
- Implementation plan defines straight-line sequence: schema → normalizers → request schemas → ingest routes → fixtures → hammer → build/validation
- Lane is now in implementation-planning posture, ready for coding

## Search Console doc-tightening pass

- `search-console-schema-judgment.md` revised:
  - `clicks` and `impressions` changed from `Float` to `Int` (semantically counts; raw provider doubles preserved in `rawPayload`)
  - `ctr` and `position` remain `Float`
  - `propertyType` changed from plain string to `ScPropertyType` Prisma enum (values: `domain`, `url_prefix`)
- `search-console-hammer-story.md` revised:
  - T1-01 updated: `propertyType` must be a governed enum value
  - T1-01b added: invalid propertyType rejected at boundary
  - T2-05b added: clicks/impressions must be integers
  - T2-05c added: ctr/position must be floats
  - T7-03b added: non-integer clicks rejected
  - minimum v1 hammer floor updated with new assertions
- `search-console-implementation-plan.md` revised:
  - schema step updated: `ScPropertyType` enum, `Int` counts, `Float` rates
  - normalizer step updated: rounding, enum validation
  - request schema step updated: integer counts, enum-backed propertyType
- No scope changes, no new tables, no new routes, no code yet

## Search Console owned-performance v1 implementation complete

- Search Console v1 observation floor is now implemented and validated in the clean repo
- Added application code for:
  - src/lib/owned-performance/search-console/normalize-sc-analytics.ts
  - src/lib/owned-performance/search-console/normalize-sc-inspection.ts
  - src/lib/schemas/sc-ingest.ts
  - src/app/api/owned-performance/search-console/ingest/route.ts
  - src/app/api/owned-performance/search-console/inspect/route.ts
  - scripts/hammer/hammer-sc-owned-performance.ps1
- Prisma schema now includes:
  - ScPropertyType
  - ScPropertyTarget
  - ScPageObservation
  - ScUrlInspection
  - EntityType additions: scPropertyTarget, scPageObservation, scUrlInspection
  - EventType additions: SC_PROPERTY_TARGET_CREATED, SC_PAGE_CAPTURE_RECORDED, SC_URL_INSPECTION_RECORDED
- SCHEMA-REFERENCE.md updated with Search Console observatory section and enum listings
- Search Analytics normalizer preserves full page URLs, enforces YYYY-MM-DD, accepts whole-number numeric counts, rejects fractional counts, stores clicks/impressions as Int, preserves ctr/position as Float
- URL Inspection normalizer preserves point-in-time Google inspection truth for a specific URL and promotes bounded state fields without turning inspection into site-wide crawl truth
- Two thin operator-triggered routes now exist:
  - POST /api/owned-performance/search-console/ingest
  - POST /api/owned-performance/search-console/inspect
- Hammer module registered in coordinator surface and validated green
- Full coordinator baseline after SC implementation: **761 PASS / 0 FAIL / 11 SKIP**
- Lane status is now implementation complete and validated

## LLM Citations / Mentions Observatory v1 — docs-only prep pass

- New doc folder created: `docs/systems/veda/llm-observatory/`
- Three docs-only artifacts created:
  - `docs/systems/veda/llm-observatory/llm-citations-judgment.md` — lane boundary judgment with official DataForSEO web research; defines observation model, source honesty rules, explicit activation gate
  - `docs/systems/veda/llm-observatory/llm-citations-hammer-story.md` — 31 test cases across 9 categories; honest about what fixtures prove vs provider semantics
  - `docs/systems/veda/llm-observatory/llm-citations-implementation-plan.md` — activation-gated implementation sequence: credits → first payload → truth-sync → schema → routes → hammer
- Key decisions:
  - **Source family:** DataForSEO LLM Mentions API (AI Optimization family)
  - **Platform coverage (per official docs):** Google AI Overviews (multi-region) and ChatGPT (US only, GPT-5)
  - **Activation gate:** $100/month DataForSEO commitment must be active + first live payload captured before coding starts
  - **All field/schema decisions marked PROVISIONAL** until first live payload inspection
  - **v1 observation model:** LlmMentionTarget (governance) + LlmMentionObservation (immutable, rawPayload-preserving)
  - **Citations stay in rawPayload at v1** — no junction tables, no citation graph
  - **Write-floor-first** sequence: ingest route before read surfaces
  - **Explicitly out of scope:** AI visibility scoring, sentiment analysis, recommendation engine, cross-lane merges
- No application code written; no schema changes; no routes created
- Lane is in docs-only / deferred / activation-gated posture
- Read routes remain deferred; v1 remains bounded to write-floor observability only

## YouTube observatory Y1 read surfaces implementation

- Four bounded read-only surfaces implemented over existing Y1 observation floor tables
- No schema changes — pure compute-on-read over `YtSearchTarget`, `YtSearchSnapshot`, `YtSearchElement`
- Added docs:
  - `docs/systems/veda/youtube-observatory/y1-read-surfaces-judgment.md` — pins four surfaces, route paths, ordering, boundedness, honesty rules
  - `docs/systems/veda/youtube-observatory/y1-read-surfaces-hammer-story.md` — 28 test cases across 8 categories
  - `docs/systems/veda/youtube-observatory/y1-read-surfaces-implementation-plan.md` — bounded implementation sequence
- Added pure compute library:
  - `src/lib/seo/youtube/yt-read-surfaces.ts` — four pure functions, no I/O, deterministic ordering
- Added routes:
  - `GET /api/seo/youtube/targets/[id]/overview`
  - `GET /api/seo/youtube/targets/[id]/result-type-composition`
  - `GET /api/seo/youtube/targets/[id]/freshness-distribution`
  - `GET /api/seo/youtube/targets/[id]/channel-footprint`
- Added hammer:
  - `scripts/hammer/hammer-youtube-read-surfaces.ps1` — registered in both parse-check and run sections of `api-hammer.ps1`
  - Seeds via existing Y1 ingest route, tests all four read routes
- Updated `y1-implementation-plan.md` with read-surfaces follow-on reference
- Placement rule followed: all YouTube observatory docs under `docs/systems/veda/youtube-observatory/` only
- Read routes use `resolveProjectId` (with default fallback — safe for reads per house style)
- Cross-project non-disclosure enforced on all four routes (target lookup + projectId match)
- Composition and footprint routes support `snapshotLimit` query param (1-20, default 5)
- Freshness distribution computes buckets relative to snapshot `capturedAt`, not wall clock
- Null `channelId` elements excluded from channel aggregation, counted separately
- Null `observedPublishedAt` elements excluded from freshness buckets, counted separately

## SERP Promotions v1 implementation-decision artifacts

- New doc folder created: `docs/systems/veda/search-intelligence/`
- This is the first successor doc set for search-intelligence surfaces that extend beyond the existing SIL registry entries
- Three implementation-decision docs created:
  - `docs/systems/veda/search-intelligence/serp-promotions-judgment.md` — pins four compute-on-read surfaces over existing `SERPSnapshot.rawPayload`: featured snippet owner, video carousel occupants, Reddit/forum presence, local pack presence
  - `docs/systems/veda/search-intelligence/serp-promotions-hammer-story.md` — 35 test cases across 9 categories before route code exists
  - `docs/systems/veda/search-intelligence/serp-promotions-implementation-plan.md` — bounded implementation sequence: pure library → single composite route → hammer → validation
- Key design decisions:
  - **No schema changes** — entirely compute-on-read over existing `rawPayload` JSON
  - **No new tables, columns, enums, indexes, or migrations**
  - **Single composite route** (`GET /api/seo/keyword-targets/:id/serp-promotions`) following the keyword-overview pattern
  - **Pure library** (`src/lib/seo/serp-promotions.ts`) with no I/O, deterministic ordering
  - Featured snippet owner: domain-level from payload `url`/`domain` fields; `present`, `absent`, or `present_unknown_owner`
  - Video carousel: multi-occupant list, not fake single owner; no YouTube channel inference
  - Forum presence: explicit allowlist (reddit, quora, stackexchange, stackoverflow); no heuristic classification
  - Local pack: presence-only at v1; individual business listing extraction deferred
  - History support via `snapshotLimit` param (1–20) for featured snippet, forum presence, and local pack; video carousel history deferred
- Placement rule established: search-intelligence successor docs belong under `docs/systems/veda/search-intelligence/`
- No application code written; no schema migration applied; no routes created
- Lane is now in implementation-planning posture, ready for coding after doc acceptance

## SERP Promotions v1 implementation complete

- SERP Promotions v1 package is now implemented and validated in the clean repo
- Added application code for:
  - `src/lib/seo/serp-promotions.ts` — pure library, 5 exported functions, no I/O, deterministic ordering
  - `src/app/api/seo/keyword-targets/[id]/serp-promotions/route.ts` — thin GET handler, project-scoped, read-only
  - `scripts/hammer/hammer-serp-promotions.ps1` — 35 test cases across 9 categories, registered in coordinator
- No schema changes — entirely compute-on-read over existing `SERPSnapshot.rawPayload`
- Single composite route: `GET /api/seo/keyword-targets/:id/serp-promotions`
- Query params: `snapshotLimit` (1–20, default 1), `windowDays` (1–365, optional)
- Featured snippet: domain-level owner extraction with `present`/`absent`/`present_unknown_owner` honesty
- Video carousel: multi-occupant list preserving rank order; no YouTube channel inference
- Forum presence: explicit allowlist (reddit, quora, stackexchange, stackoverflow) with `.stackexchange.com` subdomain matching
- Local pack: presence-only with rank; individual business listing extraction deferred
- History support for featured snippet, forum presence, and local pack via `snapshotLimit`; video carousel history deferred
- Snapshot lookup uses tuple-scoped matching (`projectId + query + locale + device`) — consistent with all existing SERP read surfaces; `SERPSnapshot` has no FK to `KeywordTarget`
- Full coordinator baseline after implementation: **826 PASS / 0 FAIL / 8 SKIP**
- SIL layer number not yet assigned; will be assigned when registry update is made
- Lane status is now implementation complete and validated

## GA4 Read Surfaces v1 implementation-decision artifacts

- Three implementation-decision docs created under `docs/systems/veda/owned-performance/`:
  - `ga4-read-surfaces-judgment.md` — pins three compute-on-read surfaces over existing GA4 observation floor: target overview, page trend, attribution summary
  - `ga4-read-surfaces-hammer-story.md` — 45 test cases across 11 categories before route code exists
  - `ga4-read-surfaces-implementation-plan.md` — bounded implementation sequence: pure library → three routes → hammer → validation
- Key design decisions:
  - **No schema changes** — entirely compute-on-read over existing `Ga4PropertyTarget`, `Ga4PageObservation`, `Ga4PageBreakdown`
  - **No new tables, columns, enums, indexes, or migrations**
  - **Three routes** following the owned-performance route family pattern:
    - `GET /api/owned-performance/ga4/targets/:id/overview` — composite: top pages, hostname inventory, device summary
    - `GET /api/owned-performance/ga4/targets/:id/page-trend` — daily series for one page
    - `GET /api/owned-performance/ga4/targets/:id/attribution` — manual attribution summary with `(not set)` honesty
  - **Replay lineage dedup rule**: when multiple observations exist for the same page-date under different captureRefs, use only the row with the most recent capturedAt
  - **Hostname honesty**: hostname inventory shows all observed hostnames with `isCanonical` flag; non-production hostnames are not hidden
  - **Attribution honesty**: `(not set)` fraction is computed and exposed via `notSetCount` and `notSetSessionFraction` fields
  - Pure library at `src/lib/owned-performance/ga4/ga4-read-surfaces.ts` — no I/O, deterministic ordering
  - Hammer at `scripts/hammer/hammer-ga4-read-surfaces.ps1`
- Deferred: per-page breakdowns, cross-lane comparison, geography, engagement rate, cross-target aggregation, MCP/VS Code integration
- No application code written; no schema migration applied; no routes created
- Lane is now in implementation-planning posture, ready for coding after doc acceptance

## GA4 Read Surfaces v1 implementation complete

- Three bounded compute-on-read surfaces implemented over existing GA4 observation floor tables
- No schema changes — pure compute-on-read over `Ga4PropertyTarget`, `Ga4PageObservation`, `Ga4PageBreakdown`
- Added pure compute library:
  - `src/lib/owned-performance/ga4/ga4-read-surfaces.ts` — four exported functions (dedup + three compute), no I/O, deterministic ordering
- Added routes:
  - `GET /api/owned-performance/ga4/targets/:id/overview` — composite: top pages, hostname inventory, device summary
  - `GET /api/owned-performance/ga4/targets/:id/page-trend` — daily series for one page
  - `GET /api/owned-performance/ga4/targets/:id/attribution` — manual attribution summary with `(not set)` honesty
- Added hammer:
  - `scripts/hammer/hammer-ga4-read-surfaces.ps1` — registered in both parse-check and run sections of `api-hammer.ps1`
  - Seeds via existing GA4 ingest route, tests all three read routes across 11 categories
- Replay lineage dedup rule: when multiple observations exist for the same `(hostName, pagePath, reportingDate)`, uses only the row with the most recent `capturedAt`; tie-break by `id` DESC
- Hostname honesty: inventory shows all observed hostnames with `isCanonical` flag; non-production hostnames are not hidden
- Attribution honesty: `(not set)` fraction computed and exposed via `notSetCount` and `notSetSessionFraction`
- Cross-project non-disclosure enforced on all three routes (target lookup + projectId match)
- Three separate routes (not composite) because overview, page-trend, and attribution have distinct query params and output shapes
- Full coordinator baseline after implementation: **878 PASS / 0 FAIL / 9 SKIP**
- Lane status is now implementation complete and validated

## Search-intelligence registry cleanup

- `docs/architecture/architecture/veda/search-intelligence-layer.md` updated to register **Layer 25 - SERP Promotions**
- Registry anchor pinned to:
  - `src/lib/seo/serp-promotions.ts`
  - `src/app/api/seo/keyword-targets/[id]/serp-promotions/route.ts`
- This resolves the post-validation note that SERP Promotions had no assigned SIL layer number yet
- PR stack remains ordered and mergeable:
  - PR #1 `search-console-owned-performance-v1` -> `main`
  - PR #2 `youtube-read-surfaces-v1` -> `search-console-owned-performance-v1`
  - PR #3 `serp-promotions-v1` -> `youtube-read-surfaces-v1`
- Recommended merge order is PR #1 -> PR #2 -> PR #3

## Crawl / Indexation Observatory v1 — docs-first pass

- New doc folder created: `docs/systems/veda/crawl-indexation/`
- Three docs-first artifacts created:
  - `docs/systems/veda/crawl-indexation/overview.md` — lane boundary judgment; concludes v1 is an indexation eligibility read surface over existing `ScUrlInspection` data, not a crawler or site-audit lane
  - `docs/systems/veda/crawl-indexation/crawl-indexation-hammer-story.md` — 30 test cases across 10 categories before route code exists
  - `docs/systems/veda/crawl-indexation/crawl-indexation-implementation-plan.md` — bounded implementation sequence: pure library → two routes → hammer → validation
- Key boundary decisions:
  - **v1 is read-only over existing data** — no schema changes, no new tables, no new ingest routes
  - **Source is exclusively `ScUrlInspection`** — no crawler, no log files, no sitemap monitoring
  - **"Crawl" language is subordinate** — VEDA does not crawl; it preserves what Google reported about crawl/index state
  - **Two read surfaces** proposed:
    - `GET /api/owned-performance/search-console/targets/:id/indexation-summary` — aggregate indexation posture across all inspected URLs for a property target
    - `GET /api/owned-performance/search-console/targets/:id/url-inspection-history` — per-URL inspection timeline with state-change detection
  - Pure library at `src/lib/owned-performance/search-console/sc-indexation-surfaces.ts`
  - Hammer at `scripts/hammer/hammer-sc-indexation-surfaces.ps1`
- Deferred: schema changes, new ingest routes, crawler, sitemap monitoring, remediation workflow, cross-lane comparison, MCP/VS Code integration
- No application code written; no schema migration applied; no routes created
- Lane is now in implementation-planning posture, ready for coding after doc acceptance

## SC Indexation Eligibility Read Surfaces v1 implementation complete

- Search Console indexation eligibility read package is now implemented and validated in the clean repo
- Added application code for:
  - `src/lib/owned-performance/search-console/sc-indexation-surfaces.ts`
  - `src/app/api/owned-performance/search-console/targets/[id]/indexation-summary/route.ts`
  - `src/app/api/owned-performance/search-console/targets/[id]/url-inspection-history/route.ts`
  - `scripts/hammer/hammer-sc-indexation-surfaces.ps1`
- No schema changes — entirely compute-on-read over existing `ScUrlInspection` rows
- Two read-only routes now exist:
  - `GET /api/owned-performance/search-console/targets/:id/indexation-summary`
  - `GET /api/owned-performance/search-console/targets/:id/url-inspection-history?url=<encoded-url>`
- Package remains an indexation eligibility read layer over existing Search Console inspection truth, not a crawler and not a new observation family
- Hammer module is registered in the coordinator and now works both standalone and under `scripts/api-hammer.ps1`
- Full coordinator baseline after implementation: **916 PASS / 0 FAIL / 11 SKIP**
- Standalone module baseline: **40 PASS / 0 FAIL / 0 SKIP**
- Lane status is now implementation complete and validated

## Search Console Read Surfaces v1 implementation-decision artifacts

- Three implementation-decision docs created under `docs/systems/veda/owned-performance/`:
  - `search-console-read-surfaces-judgment.md` - pins two compute-on-read surfaces over existing `ScPageObservation` data: property performance overview and page performance history
  - `search-console-read-surfaces-hammer-story.md` - bounded local validation plan for overview, history, dedup, ordering, malformed input, isolation, and source honesty
  - `search-console-read-surfaces-implementation-plan.md` - straight-line implementation sequence: pure library -> routes -> hammer -> validation -> truth-sync
- Key design decisions:
  - **No schema changes** - entirely compute-on-read over existing `ScPropertyTarget` and `ScPageObservation`
  - **Two routes** following the owned-performance target route family pattern
  - **Latest-capture dedup** per `(page, reportingDate)` inside one target
  - **Aggregation honesty** - CTR derived from totals, position impression-weighted
  - **Full URL identity preserved** for page history and top-pages output
- Deferred: query-level reads, device/country/searchAppearance reads, hourly reads, dashboard behavior, cross-lane comparisons, MCP/VS Code integration
- No application code written yet
- Lane is now in implementation-planning posture, ready for coding after doc review

## VS Code successor boundary / IA truth-sync

- Added docs/systems/operator-surfaces/vscode/veda-surface.md
- Added docs/systems/operator-surfaces/vscode/information-architecture.md
- Both docs are active successor docs and now govern what the VEDA portion of the extension is and how the current extension surface is structured
- Added a standing extension gate to all major VS Code successor docs (eda-surface.md, information-architecture.md, phase-1-spec.md, oadmap.md, epo-native-workflow.md, operator-gap-map.md)
- Gate rule preserved: do not add a VS Code surface unless it is observational, helps repo-native work, belongs to VEDA rather than Project V / V Forge, stays read-only/evidence-first/bounded, and improves continuity instead of just making the extension busier
- Updated active successor docs to remove broken dependencies on absent legacy clean-repo files (docs/VSCODE-EXTENSION-SPEC.md, docs/VSCODE-EXTENSION-LIFECYCLE-UX.md, docs/First-run operator journey.md, archived post-wave2 cleanup refs)
- Historical VS Code materials are now treated as optional recovered input only; active successor docs no longer depend on absent files
- xtensions/veda-vscode/README.md truth-synced to the governed successor surface shape: watch = Project Investigation Summary + SERP Weather, inspect = Keyword Overview, Keyword Volatility retained as secondary fallback
- docs/ROADMAP.md truth-synced so the VS Code operator surface foundation now points at the governed VEDA boundary / information architecture instead of stale surface counts
