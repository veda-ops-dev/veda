# Search Console Schema Judgment

## Purpose

This document pins the minimum justified Search Console schema posture for the owned-performance lane.

It exists to answer:

```text
Given the current doctrine, official Google API documentation, and bounded observability discipline,
what is the narrowest v1 schema shape that VEDA can justify without turning into SEO warehouse theater?
```

This is a schema-decision artifact.
It is not a migration.
It is not route code.
It is not permission to add speculative fields.

If this document conflicts with higher-order truth, the higher-order truth wins and this doc must be updated.

---

## Authority and Inputs

Read this under:
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/overview.md`
- `docs/systems/veda/owned-performance/search-console-overview.md`
- `docs/systems/veda/owned-performance/search-console-observatory-model.md`
- `docs/systems/veda/owned-performance/search-console-ingest-discipline.md`
- `docs/systems/veda/owned-performance/search-console-validation-doctrine.md`
- `docs/systems/veda/owned-performance/search-console-research-brief.md`

This judgment is grounded by official Google Search Console API documentation (Search Analytics query method, URL Inspection API, Usage Limits page), not by SEO-blog folklore.

---

## Official API Research Summary

The following facts are confirmed from official Google documentation and inform this schema judgment.

### Search Analytics API

- Request shape: `POST .../searchAnalytics/query` with `startDate`, `endDate` (both `YYYY-MM-DD` in PT timezone), `dimensions[]`, optional `type`, `dimensionFilterGroups[]`, `aggregationType`, `rowLimit` (1–25,000), `startRow`, `dataState`
- Dimensions: `date`, `hour`, `page`, `query`, `country`, `device`, `searchAppearance`
- Metrics per row: `clicks` (double), `impressions` (double), `ctr` (double 0–1), `position` (double)
- `dataState` values: omitted or `"final"` (finalized data only), `"all"` (includes fresh/non-final), `"hourly_all"` (hourly breakdown with partial data)
- Response metadata: `first_incomplete_date` (when `dataState: "all"` + grouped by `date`) or `first_incomplete_hour` (when `dataState: "hourly_all"` + grouped by `hour`)
- Row limit: max 25,000 per request, paginable via `startRow`; max 50,000 rows per day per site per search type
- API returns **top rows only** sorted by clicks descending. Not exhaustive. Anonymized queries are omitted.
- Data availability: typically 2–3 days latency for final data
- Load quota: queries grouped/filtered by page AND query are the most expensive
- QPS quota: 1,200 QPM per site, 1,200 QPM per user

### URL Inspection API

- Request: `inspectionUrl` (required, full URL), `siteUrl` (required), `languageCode` (optional)
- Returns indexed version only — not a live-fetch crawl
- Response: `indexStatusResult` containing `verdict`, `coverageState`, `robotsTxtState`, `indexingState`, `lastCrawlTime`, `pageFetchState`, `googleCanonical`, `userCanonical`, `crawledAs`, `sitemap[]`, `referringUrls[]`
- Also returns: `ampResult`, `richResultsResult` (both optional)
- Quota: 2,000 QPD per site, 600 QPM per site

### BigQuery Bulk Export

- Push-based: Search Console pushes to BigQuery daily
- No row limits (unlike the API)
- Requires Google Cloud project with billing
- Not available through the Search Console API — separate setup entirely
- Clearly a future escalation path, not a v1 default

---

## Current Judgment Summary

The correct v1 Search Console model is a **three-table minimum shape**:

1. **`ScPropertyTarget`** — governance/config row for a project-scoped Search Console property
2. **`ScPageObservation`** — immutable page-level daily search-performance observation
3. **`ScUrlInspection`** — immutable point-in-time URL inspection observation

The v1 observation floor is:
- page-level daily final data only
- metric quartet: `clicks`, `impressions`, `ctr`, `position`
- `captureRef` replay boundary
- `reportingDate` as `YYYY-MM-DD` string (matching SC API format)
- `capturedAt` distinct from `reportingDate`
- raw payload preserved

The critical judgment is:

```text
page × reportingDate is the v1 floor
query-level is deferred from v1
hourly is deferred from v1
device/country breakdowns are deferred from v1
BigQuery bulk export is out of scope for v1
```

---

## Why This Shape

The v1 floor must be the narrowest useful thing:
- page-level daily is the most durable anchor for joins to other VEDA lanes (GA4, SERP, content graph)
- query-level observation is valuable but hits row limits much faster, is the most expensive API query shape per Google's load quota docs, and creates warehouse sprawl risk at the floor layer
- hourly data is always non-final and adds complexity without answering the core v1 observability question
- device and country are useful but belong in a breakdown or separate observation shape, not the v1 floor identity

The existing `SearchPerformance` model in the Prisma schema is a legacy model with different field shapes (dateStart/dateEnd range), no property-target governance, no captureRef, no rawPayload, and no dataState tracking. The SC lane creates new properly-governed tables rather than repurposing the legacy model.

---

## Table 1 — `ScPropertyTarget`

### Role

Governance/config surface for a project-scoped Search Console property.

This row defines:
- which project owns the property relationship
- which Search Console property is being observed (via `siteUrl`)
- what property type is declared
- whether the target is active for ingest

### Minimum Fields

- `id`
- `projectId`
- `siteUrl` — the Search Console property identifier exactly as used in API calls. Examples: `https://www.example.com/` (URL-prefix) or `sc-domain:example.com` (domain property). Stored as `String`.
- `propertyType` — `ScPropertyType` Prisma enum. Values: `domain`, `url_prefix`.
- `displayName` — nullable
- `isActive` — default `true`
- `createdAt`
- `updatedAt`

### Uniqueness

```text
@@unique([projectId, siteUrl])
```

### Why `siteUrl` as the identity

Search Console API calls require `siteUrl` as the property identifier. It is the governed anchor for all downstream observations.

### Why `propertyType` as a Prisma enum

URL-prefix and domain properties behave differently. Recording the type preserves operational clarity.

This is a small, governed set — Google has supported exactly two property types (domain and URL-prefix) since 2019. Unlike URL Inspection verdict strings (which Google extends occasionally), property type is a fundamental structural concept that changes extremely rarely. A Prisma enum provides strong DB-level constraints and makes invalid values impossible at the storage layer.

If Google ever introduces a third property type, that should be handled as an explicit migration decision, not silently accepted as an arbitrary string.

---

## Table 2 — `ScPageObservation`

### Role

Immutable page-level daily search-performance observation row.

This is the v1 observation floor for Search Analytics data.

### Minimum Fields

- `id`
- `projectId` — denormalized for project-scoped reads
- `scPropertyTargetId`
- `captureRef` — caller-provided opaque non-empty string, max 255 chars
- `page` — full URL as reported by Search Console. Preserved honestly with minimal normalization.
- `reportingDate` — stored as `String` in `YYYY-MM-DD` format (matches SC API date format exactly)
- `capturedAt` — VEDA server time when the API response was stored
- `dataState` — `String`. v1 stores only `"final"`. Field exists so future fresh-data support does not require migration.
- `clicks` — `Int` (semantically a count; see rationale below)
- `impressions` — `Int` (semantically a count; see rationale below)
- `ctr` — `Float` (0–1 range)
- `position` — `Float`
- `rawPayload` — `Json`
- `createdAt`

### Uniqueness

```text
@@unique([projectId, scPropertyTargetId, page, reportingDate, captureRef])
```

### Indexes

```text
@@index([projectId, reportingDate])
@@index([projectId, page, reportingDate])
@@index([scPropertyTargetId, capturedAt])
@@index([projectId, scPropertyTargetId, reportingDate])
```

### Why `page` is preserved as-is

Search Console `page` dimension returns full URLs including scheme and hostname. This is the provider's identity surface. Normalization should be minimal at ingest — only strip known-noisy trailing variations if proven necessary against real property data. Do not aggressively rewrite URLs.

### `reportingDate` format

`YYYY-MM-DD` matches the Search Console API date format exactly. This is different from GA4's `YYYYMMDD` format. Each lane stores dates in the format its provider uses. No timezone conversion.

### `dataState` posture

v1 stores only `"final"` rows. The field is present so that future support for fresh/non-final data does not require a schema migration — only a normalizer and ingest logic update.

### `captureRef` format

Same as GA4: caller-provided opaque non-empty string, max 255 chars. VEDA validates presence, does not generate it.

### Why `clicks` and `impressions` are `Int`

`clicks` and `impressions` are semantically counts of discrete events. They should be stored as integers.

The Search Console API technically returns these as `double` values in its JSON response. However, in practice these are always whole numbers — you cannot have 3.7 clicks.

The normalizer must validate that provider values are whole numbers (e.g., `42.0` is accepted as `42`; `3.7` is rejected). Fractional count values are not silently rounded or truncated — they cause explicit rejection. This is an observability lane; silent mutation of source values is not acceptable.

The raw provider values are preserved in `rawPayload` for evidence. If live proving ever reveals genuinely non-integer count values from the API, that becomes an explicit future migration decision, not a casual v1 assumption.

### Why `ctr` and `position` are `Float`

`ctr` (0–1 range) and `position` (average rank) are genuinely non-integer values. These remain `Float`.

---

## Table 3 — `ScUrlInspection`

### Role

Immutable point-in-time URL inspection observation.

This records what Google reported about a specific URL's indexed state at the time the inspection was requested.

### Minimum Fields

- `id`
- `projectId` — denormalized
- `scPropertyTargetId`
- `captureRef` — same rules as page observations
- `inspectedUrl` — the full URL that was inspected
- `capturedAt` — VEDA server time when the inspection was captured
- `verdict` — `String`. From `IndexStatusInspectionResult.verdict`: `PASS`, `PARTIAL`, `FAIL`, `NEUTRAL`, `VERDICT_UNSPECIFIED`
- `coverageState` — `String`, nullable
- `robotsTxtState` — `String`, nullable. `ALLOWED`, `DISALLOWED`, or `ROBOTS_TXT_STATE_UNSPECIFIED`
- `indexingState` — `String`, nullable. `INDEXING_ALLOWED`, `BLOCKED_BY_META_TAG`, `BLOCKED_BY_HTTP_HEADER`, etc.
- `pageFetchState` — `String`, nullable. `SUCCESSFUL`, `SOFT_404`, `NOT_FOUND`, `SERVER_ERROR`, etc.
- `googleCanonical` — `String`, nullable
- `userCanonical` — `String`, nullable
- `lastCrawlTime` — `String`, nullable. RFC3339 timestamp as reported by Google.
- `crawledAs` — `String`, nullable. `DESKTOP` or `MOBILE`
- `rawPayload` — `Json`. Full `inspectionResult` object.
- `createdAt`

### Uniqueness

```text
@@unique([projectId, scPropertyTargetId, inspectedUrl, captureRef])
```

### Indexes

```text
@@index([projectId, inspectedUrl])
@@index([scPropertyTargetId, capturedAt])
@@index([projectId])
```

### Why inspection fields are stored as plain strings

Google defines these as enums in the API spec, but storing as plain strings avoids Prisma enum migration churn if Google adds new enum values. The normalizer validates against known values but preserves unrecognized values honestly.

### Why `lastCrawlTime` is stored as a string

The API returns an RFC3339 timestamp string. Storing as-is preserves provider format. Parsing to DateTime can happen at read time if needed.

### Source honesty

An inspection observation records what Google's index reported at capture time. It is not a live crawl result. It is not general site-state truth. It is a point-in-time diagnostic for one specific URL.

---

## Page Identity Posture

Search Console `page` values are full URLs: `https://www.vedaops.dev/about`.

v1 normalization rules:
1. **Preserve as-is by default** — the full URL reported by Search Console is the identity anchor
2. **Strip known-noisy trailing query parameters** only if proven necessary against real property data
3. **Do not strip scheme or hostname** — they are part of SC identity
4. **Do not lowercase** unless the property demonstrably returns mixed-case for the same page

This is different from GA4's normalization posture because GA4 gives path-only values while SC gives full URLs. Each lane normalizes according to its source shape.

### Cross-lane joinability

SC `page` is a full URL. GA4 identity is `hostName + pagePath`.
These are not the same identity space.
Any future cross-lane comparison must apply explicit reconciliation at the comparison layer.
The v1 ingest floor does not attempt this reconciliation.

---

## What Is In the v1 Floor

- page-level daily final search-performance observation
- URL inspection point-in-time observation
- property-target governance
- metric quartet: clicks, impressions, CTR, position
- explicit time semantics: `reportingDate` + `capturedAt`
- `dataState` field for future fresh-data support
- `captureRef` replay boundary
- raw payload preservation on both observation types
- project isolation

---

## What Is Explicitly Not in the v1 Floor

- query-level observations (deferred — most expensive API query shape, warehouse sprawl risk)
- hourly observations (deferred — always non-final, adds complexity)
- device/country breakdown rows (deferred — can be added as breakdown table similar to GA4)
- `searchAppearance` dimension (deferred)
- BigQuery bulk export (out of scope — different architectural move entirely)
- AMP inspection results (deferred — store in rawPayload, promote later if justified)
- rich results inspection details (deferred — store in rawPayload, promote later if justified)
- cross-lane GA4 ↔ SC comparison logic
- any planning, remediation, or execution features

---

## Route Posture

The minimum route surface for v1 is:

- one operator-triggered Search Analytics ingest route
- one operator-triggered URL Inspection ingest route
- no public read routes yet

Suggested shapes:

```text
POST /api/owned-performance/search-console/ingest
POST /api/owned-performance/search-console/inspect
```

Request posture:
- project-scoped
- property-target scoped
- operator-triggered
- explicit `captureRef`
- explicit date range for Search Analytics
- explicit URL for inspection

Do not design read routes until the observation floor is hammer-valid.

---

## EventLog Posture

At minimum, the implementation should emit events for:
- target creation: `SC_PROPERTY_TARGET_CREATED`
- page observation capture: `SC_PAGE_CAPTURE_RECORDED`
- URL inspection capture: `SC_URL_INSPECTION_RECORDED`

Replay skip is handled as an idempotent 200 response with `replaySkipped: true` and no additional EventLog row. Same pattern as GA4.

Write behavior should remain atomic with EventLog.

---

## Relationship to Existing `SearchPerformance` Model

The existing `SearchPerformance` model in the Prisma schema predates the owned-performance lane doctrine. It uses different field shapes (`dateStart`/`dateEnd` range, no `captureRef`, no `rawPayload`, no `dataState`, no property-target governance).

The SC lane creates new properly-governed tables.
The existing `SearchPerformance` model is not modified or replaced by this lane.
If a future reconciliation is needed, it would be a separate bounded decision.

---

## Final Judgment

The correct v1 Search Console schema is:

```text
ScPropertyTarget
ScPageObservation
ScUrlInspection
```

with this governing rule:

```text
page/day is the performance floor
inspection is point-in-time per URL
query-level and hourly are deferred
source honesty is mandatory
```

That is small enough to stay honest, useful enough to implement, and boring enough not to become SEO warehouse theater.
