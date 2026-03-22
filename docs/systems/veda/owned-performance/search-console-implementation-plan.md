# Search Console Implementation Plan

## Purpose

This document defines the bounded implementation sequence for the Search Console v1 observation floor.

It exists to answer:

```text
Now that doctrine, official API research, schema judgment, and hammer posture exist,
what is the straight-line implementation sequence for coding the Search Console lane
without opening scope floodgates?
```

This is an implementation-decision artifact.
It is subordinate to the roadmap and lane doctrine.
It is not a diary.

---

## Authority and Inputs

Read this under:
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- `docs/systems/veda/owned-performance/search-console-hammer-story.md`
- `docs/systems/veda/owned-performance/search-console-ingest-discipline.md`
- `docs/systems/veda/owned-performance/search-console-validation-doctrine.md`
- `docs/architecture/testing/hammer-doctrine.md`

---

## Current Readiness Judgment

**Implementation complete and validated.**

The lane has now completed implementation and validation for the v1 observation floor.

Why:
- doctrine pack exists (overview, observatory, model, ingest, validation)
- official API research is completed against Google documentation
- schema judgment exists with bounded three-table shape
- hammer story exists with v1 test expectations
- GA4 lane implementation provides a working reference pattern

What is still intentionally not happening:
- query-level observations
- hourly observations
- device/country breakdowns
- BigQuery bulk export
- GA4/SC merge
- dashboard product work
- remediation workflow
- public read routes before the write floor is hammer-valid

---

## Prerequisites

Before coding begins, confirm:

1. **API credential readiness** — operator has Search Console API access for the target property (either OAuth or service account with `webmasters.readonly` scope). This is an operator provisioning step, not a code step.
2. **Property identity** — the exact `siteUrl` value for the target property is documented (e.g., `sc-domain:vedaops.dev` or `https://www.vedaops.dev/`).

If credentials are not provisioned, the schema, normalizer, and hammer can still be built against fixtures. The ingest route simply cannot be tested against live data until credentials exist.

---

## Straight-Line Sequence

## Step 1 — Add schema models to Prisma

Add the three models from `search-console-schema-judgment.md`:
- `ScPropertyTarget`
- `ScPageObservation`
- `ScUrlInspection`

Add the necessary:
- `Project` reverse relations
- `ScPropertyType` Prisma enum with values `domain`, `url_prefix`
- `EntityType` entries: `scPropertyTarget`, `scPageObservation`, `scUrlInspection`
- `EventType` entries: `SC_PROPERTY_TARGET_CREATED`, `SC_PAGE_CAPTURE_RECORDED`, `SC_URL_INSPECTION_RECORDED`

Note:
- `clicks` and `impressions` are `Int` (semantic counts), not `Float`
- `ctr` and `position` are `Float`
- `propertyType` uses the `ScPropertyType` enum, not a plain string

### Done criteria
- Prisma schema compiles
- migration is generated cleanly
- migration shape matches the schema judgment

---

## Step 2 — Write the pure SC normalizer library

Create a pure library under:

```text
src/lib/owned-performance/search-console/
```

Two normalizer concerns:

### Search Analytics normalizer
- accepts raw Search Analytics response rows
- validates required fields: `page`, `reportingDate`, metric quartet
- validates provider `clicks` and `impressions` are whole numbers (e.g., `42.0` accepted as `42`; `3.7` rejected explicitly); no silent rounding or truncation
- preserves `ctr` and `position` as `Float`
- preserves raw row as `rawPayload` (original provider doubles preserved in evidence)
- applies v1 page normalization (minimal — preserve full URL)
- validates `reportingDate` is `YYYY-MM-DD` format
- validates `propertyType` is a governed `ScPropertyType` enum value
- rejects malformed rows

### URL Inspection normalizer
- accepts raw URL Inspection result
- extracts promoted fields from `indexStatusResult`: `verdict`, `coverageState`, `robotsTxtState`, `indexingState`, `pageFetchState`, `googleCanonical`, `userCanonical`, `lastCrawlTime`, `crawledAs`
- preserves full `inspectionResult` as `rawPayload`
- validates required fields: `inspectedUrl`
- stores unrecognized enum values as-is (plain strings)

Both normalizers must be:
- pure
- deterministic
- I/O free

### Done criteria
- Search Analytics normalizer exists
- URL Inspection normalizer exists
- malformed fixture rows fail cleanly
- no DB or route code is mixed into the library

---

## Step 3 — Define the ingest request schemas

Create strict Zod schemas under:

```text
src/lib/schemas/sc-ingest.ts
```

Two request schemas:

### Search Analytics ingest schema
- `captureRef` — required, non-empty, max 255
- `target` — `siteUrl` required, `propertyType` required (must be a governed `ScPropertyType` enum value: `domain` or `url_prefix`), optional `displayName`
- `rows` — array of page observation rows, each with `page`, `reportingDate`, `clicks` (integer), `impressions` (integer), `ctr` (float), `position` (float), `rawPayload`
- `dataState` — optional, defaults to `"final"`, v1 only accepts `"final"`

### URL Inspection ingest schema
- `captureRef` — required, non-empty, max 255
- `target` — `siteUrl` required, `propertyType` required
- `inspections` — array of inspection results, each with `inspectedUrl`, inspection fields, `rawPayload`

Both schemas must be `.strict()`.

### Done criteria
- both schemas validate correctly
- invalid requests fail before route mutation
- `captureRef` is required explicitly on both

---

## Step 4 — Implement the thin ingest routes

Two routes:

### Search Analytics ingest
```text
POST /api/owned-performance/search-console/ingest
```

Responsibilities:
- strict project resolution
- strict request validation
- find-or-create target with atomic EventLog
- delegate to Search Analytics normalizer
- atomic write of observations + EventLog
- captureRef-based replay gate (200 + replaySkipped if captureRef already exists for this target)

### URL Inspection ingest
```text
POST /api/owned-performance/search-console/inspect
```

Responsibilities:
- strict project resolution
- strict request validation
- find-or-create target with atomic EventLog
- delegate to inspection normalizer
- atomic write of inspections + EventLog
- captureRef-based replay gate

Both routes must stay thin. No analytics logic in handlers.

### Done criteria
- both routes are thin
- both delegate to pure library code
- replay behavior matches schema judgment
- partial writes are impossible

---

## Step 5 — Create fixture payloads for hammer

Create a bounded fixture set.

Minimum fixture categories:
- page observation rows for `https://www.vedaops.dev/` routes
- page observation rows with varying dates
- inspection fixtures for known URLs
- inspection fixture with `verdict: "FAIL"`, `indexingState: "BLOCKED_BY_META_TAG"`
- inspection fixture with `verdict: "PASS"`
- inspection fixture with canonical signals
- malformed rows for rejection tests (bad date format, missing fields, extra fields)

Do not rely on live Search Console API calls for the hammer module.

### Done criteria
- fixture set exists locally
- each fixture category maps to a declared hammer case

---

## Step 6 — Implement the hammer module

Create a Search Console hammer module:

```text
scripts/hammer/hammer-sc-owned-performance.ps1
```

It should execute the cases from `search-console-hammer-story.md`.

Minimum categories to cover:
- target governance
- page observation uniqueness and append history
- inspection observation uniqueness and append history
- reportingDate is YYYY-MM-DD (not YYYYMMDD)
- page URL preserved as full URL
- inspection fields preserved honestly
- dataState correctness
- raw payload presence
- replay behavior
- project isolation
- malformed input rejection
- atomicity with EventLog
- deterministic ordering

### Done criteria
- module registered in `scripts/api-hammer.ps1` (parse-check and run sections)
- module runs locally without live SC dependency
- expected PASS/FAIL behavior is explicit

---

## Step 7 — Run migration + build + hammer

In local dev:
- apply migration
- regenerate Prisma client
- build / typecheck
- run hammer

Do not proceed to read-route work until:
- migration is clean
- build is green
- SC hammer floor passes

### Done criteria
- build green
- hammer green
- no silent contract mismatch between schema judgment and implementation

---

## Step 8 — Only then consider read routes

Read routes are not part of the first observation-floor implementation.

Only after the ingest floor is hammer-valid should the lane consider:
- project-scoped page observation read route
- date-range filtered observation read route
- inspection history read route

Do not front-run this step.

---

## What Should Be Implemented First

If work must be prioritized aggressively:

1. Prisma schema
2. pure normalizers (Search Analytics + Inspection)
3. strict request schemas
4. thin ingest routes (both)
5. fixtures
6. hammer module
7. build + hammer validation

---

## What Should Not Be Implemented Yet

Do **not** add any of the following in the first coding pass:
- query-level observation tables
- hourly observation tables
- device/country breakdown tables
- BigQuery bulk export integration
- GA4/SC cross-lane comparison logic
- read dashboards
- keyword clustering
- remediation workflow
- site health scoring
- generic dimension-picker routes

The first job is the observation floor.
Not the SEO platform.

---

## Suggested Folder / File Targets

- `prisma/schema.prisma`
- `src/lib/owned-performance/search-console/normalize-sc-analytics.ts`
- `src/lib/owned-performance/search-console/normalize-sc-inspection.ts`
- `src/lib/schemas/sc-ingest.ts`
- `src/app/api/owned-performance/search-console/ingest/route.ts`
- `src/app/api/owned-performance/search-console/inspect/route.ts`
- `scripts/hammer/hammer-sc-owned-performance.ps1`
- hammer registration in `scripts/api-hammer.ps1`

---

## Done Definition for This Lane Slice

This SC slice is done when all are true:
- three schema models exist as judged
- both ingest routes exist and stay thin
- pure normalizers exist for both source families
- raw payload is preserved on all observation types
- replay/idempotency works via `captureRef`
- page URLs preserved as full URLs
- inspection truth preserved as point-in-time per URL
- `reportingDate` is `YYYY-MM-DD`, distinct from `capturedAt`
- `dataState` field stores `"final"` at v1
- hammer module exists and passes the declared v1 floor

If any of those are false, the lane is not done.

---

## Final Implementation Judgment

The implementation sequence is:

```text
schema -> normalizers -> request schemas -> ingest routes -> fixtures -> hammer -> build/validation
```

That is enough to make the Search Console lane real without turning VEDA into an SEO warehouse.

