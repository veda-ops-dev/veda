# GA4 Implementation Plan

## Purpose

This document defines the bounded implementation sequence for the GA4 owned-performance v1 observation floor.

It exists to answer:

```text
Now that doctrine, proving, API access, schema judgment, and hammer posture exist,
what is the straight-line implementation sequence for coding the GA4 lane without opening scope floodgates?
```

This is an implementation-decision artifact.
It is subordinate to the roadmap and lane doctrine.
It is not a diary.

---

## Authority and Inputs

Read this under:
- `docs/systems/veda/owned-performance/ga4-schema-judgment.md`
- `docs/systems/veda/owned-performance/ga4-hammer-story.md`
- `docs/systems/veda/owned-performance/ga4-proving-surface-findings.md`
- `docs/systems/veda/owned-performance/ingest-discipline.md`
- `docs/systems/veda/owned-performance/validation-doctrine.md`
- `docs/architecture/testing/hammer-doctrine.md`

---

## Current Readiness Judgment

The lane is now ready to move from proving posture into implementation-planning posture.

Why:
- doctrine pack exists
- proving surface exists
- live production tracking is proven
- API access is working
- hostname reality is confirmed by API
- manual session attribution is confirmed by API
- a bounded schema judgment now exists
- a bounded hammer story now exists

What is still intentionally not happening:
- Search Console merge
- generic analytics platform work
- dashboard product work
- conversion / revenue modeling
- public read routes before the observation floor is hammer-valid

---

## Straight-Line Sequence

## Step 1 - Add schema models to Prisma

Add the three models from `ga4-schema-judgment.md`:
- `Ga4PropertyTarget`
- `Ga4PageObservation`
- `Ga4PageBreakdown`

Add the necessary:
- `Project` reverse relations
- `EntityType` entries
- `EventType` entries

Suggested event names:
- `GA4_PROPERTY_TARGET_CREATED`
- `GA4_PAGE_CAPTURE_RECORDED`


### Done criteria
- Prisma schema compiles
- migration is generated cleanly
- migration shape matches the schema judgment

---

## Step 2 - Write the pure GA4 normalizer

Create a pure library under something like:

```text
src/lib/owned-performance/ga4/
```

Minimum responsibilities:
- normalize metadata-backed report rows into base observations
- normalize compatible breakdown rows
- preserve raw provider row payloads
- generate `breakdownSignature`
- separate base observation fields from breakdown fields
- reject malformed rows early

The normalizer must be:
- pure
- deterministic
- I/O free

### Done criteria
- one base-row normalizer exists
- one breakdown-row normalizer exists
- malformed fixture rows fail cleanly
- no DB or route code is mixed into the library

---

## Step 3 - Define the ingest request schema

Create a strict request schema under something like:

```text
src/lib/schemas/ga4-ingest.ts
```

Minimum request posture:
- project-scoped
- property target reference or target create payload
- explicit `captureRef`
- explicit date range / reporting slice
- explicit report mode for v1 floor

Keep it narrow.
No generic query builder.
No arbitrary dimension/metric free-for-all.

### Done criteria
- request schema is `.strict()`
- invalid requests fail before route mutation
- `captureRef` is required explicitly

---

## Step 4 - Implement the thin ingest route

Suggested route:

```text
POST /api/owned-performance/ga4/ingest
```

Responsibilities:
- resolve project strictly
- validate request with strict schema
- find or create target if allowed by contract
- call the GA4 normalizer
- write target / base observations / breakdown rows atomically
- write EventLog atomically
- honor replay/idempotency via `captureRef` with a `200 + replaySkipped: true` response and no extra replay EventLog row

The route must stay thin.
No analytics logic belongs in the handler.

### Done criteria
- route is thin
- route delegates to pure library code
- duplicate replay behavior matches schema judgment
- partial writes are impossible

---

## Step 5 - Capture fixture payloads for hammer

Create a bounded fixture set from the proving property/API pass.

Minimum fixture categories:
- production hostname rows (`www.vedaops.dev`)
- localhost proving rows
- device breakdown rows
- manual attribution rows with `test / manual / ga4_proving_clean`
- manual attribution rows with `(not set)`
- malformed rows for rejection tests

Do not rely on live GA4 API calls for the hammer module.
Fixtures are the hammer truth surface.

### Done criteria
- fixture set exists locally in a stable format
- each fixture category maps to a declared hammer case

---

## Step 6 - Implement the hammer module

Create a GA4 hammer module under:

```text
scripts/hammer/
```

Suggested name:

```text
hammer-ga4-owned-performance.ps1
```

It should execute the cases from `ga4-hammer-story.md`.

Minimum categories to cover first:
- target governance
- base observation uniqueness
- hostname separation
- breakdown correctness
- raw payload presence
- replay behavior
- atomicity
- project isolation

### Done criteria
- module is registered in the hammer surface
- module runs locally without live GA4 dependency
- expected PASS/FAIL behavior is explicit

---

## Step 7 - Run migration + build + hammer

In local dev:
- apply migration
- regenerate Prisma client
- build / typecheck
- run hammer

Do not proceed to read-route work until:
- migration is clean
- build is green
- GA4 hammer floor passes

### Done criteria
- build green
- hammer green
- no silent contract mismatch between schema judgment and implementation

---

## Step 8 - Only then consider read routes

Read routes are not part of the first observation-floor implementation.

Only after the ingest floor is hammer-valid should the lane consider:
- project-scoped page observation read route
- date-range filtered observation read route
- optional breakdown read expansion

Do not front-run this step.

### Done criteria
- read routes are deferred until the write floor is proven

---

## What Should Be Implemented First

If work must be prioritized aggressively, the order is:

1. Prisma schema
2. pure normalizer
3. strict request schema
4. thin ingest route
5. fixtures
6. hammer module
7. build + hammer validation

That is the boring correct order.

---

## What Should Not Be Implemented Yet

Do **not** add any of the following in the first coding pass:
- Search Console support
- read dashboards
- chart/report generation
- conversion / lead tables
- revenue / ecommerce fields
- geography breakdowns
- first-user attribution modeling
- page title modeling
- generic arbitrary dimension-picker routes
- public analytics query endpoints

The first job is the observation floor.
Not the cathedral.

---

## Suggested Folder / File Targets

Likely code surfaces:

- `prisma/schema.prisma`
- `src/lib/owned-performance/ga4/normalize-ga4.ts`
- `src/lib/schemas/ga4-ingest.ts`
- `src/app/api/owned-performance/ga4/ingest/route.ts`
- `scripts/hammer/hammer-ga4-owned-performance.ps1`
- hammer registration surface

These names can be adjusted slightly to match repo conventions, but the posture should stay the same.

---

## Done Definition for This Lane Slice

This GA4 slice is done when all are true:
- three schema models exist as judged
- ingest route exists and stays thin
- pure normalizer exists
- raw payload is preserved on both base + breakdown rows
- replay/idempotency works via `captureRef`
- hostname separation is preserved honestly
- manual attribution can be stored as subordinate breakdown truth
- hammer module exists and passes the declared v1 floor

If any of those are false, the lane is not done.

---

## Final Implementation Judgment

The implementation sequence is now a straight line:

```text
schema -> normalizer -> request schema -> ingest route -> fixtures -> hammer -> build/validation
```

That is enough to make the GA4 lane real without turning VEDA into analytics sludge.

