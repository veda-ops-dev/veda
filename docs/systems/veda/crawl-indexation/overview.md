# Crawl / Indexation Observatory — v1 Lane Boundary

## Purpose

This document defines the v1 lane boundary for crawl and indexation observability inside VEDA.

It exists to answer:

```text
What crawl/indexation truth does VEDA have access to,
what is worth observing at v1,
and what must stay out?
```

This is a lane-boundary and judgment doc.
It is not a schema file.
It is not a route contract.
It does not authorize implementation by itself.

If this document conflicts with current higher-order truth, the higher-order truth wins and this document must be updated.

---

## Authority Order

Before using this doc, read these first:

1. `docs/architecture/V_ECOSYSTEM.md`
2. `docs/SYSTEM-INVARIANTS.md`
3. `docs/VEDA_WAVE_2D_CLOSEOUT.md`
4. `docs/ROADMAP.md`
5. `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
6. `docs/architecture/architecture/veda/observatory-models.md`
7. `docs/architecture/architecture/veda/search-intelligence-layer.md`
8. `docs/architecture/architecture/api/api-contract-principles.md`
9. `docs/architecture/architecture/api/validation-and-error-taxonomy.md`
10. `docs/architecture/testing/hammer-doctrine.md`
11. `docs/systems/veda/owned-performance/overview.md`
12. `docs/systems/veda/owned-performance/search-console-overview.md`
13. `docs/systems/veda/owned-performance/search-console-observatory-model.md`
14. `docs/systems/veda/owned-performance/search-console-schema-judgment.md`

This doc is subordinate to all of those authority surfaces.

---

## Critical Boundary Judgment

The initial framing was "Crawl / Indexation Observatory."

After reading repo truth, the honest v1 boundary is narrower than that name suggests.

### What VEDA actually has

VEDA already owns the only honest, bounded, Google-controlled crawl/indexation evidence available to the system: the `ScUrlInspection` model.

That model already captures, per inspected URL:

- `verdict` — overall indexing eligibility (PASS, PARTIAL, FAIL, NEUTRAL, VERDICT_UNSPECIFIED)
- `coverageState` — coverage status description
- `robotsTxtState` — whether robots.txt allows crawling
- `indexingState` — whether indexing is allowed or blocked (by meta tag, HTTP header, etc.)
- `pageFetchState` — whether Google could fetch the page (SUCCESSFUL, SOFT_404, NOT_FOUND, SERVER_ERROR, etc.)
- `googleCanonical` — the canonical URL Google selected
- `userCanonical` — the canonical URL the page declares
- `lastCrawlTime` — when Google last crawled the URL (RFC3339)
- `crawledAs` — the user agent type (DESKTOP, MOBILE)
- `rawPayload` — full `inspectionResult` preserved as evidence

This data is already ingested via `POST /api/owned-performance/search-console/inspect`, already hammer-validated, and already project-scoped with full isolation.

### What VEDA does not have

VEDA does not have:

- a web crawler
- server log file access
- robots.txt parsing infrastructure
- sitemap monitoring infrastructure
- Google's Index Coverage Report bulk export (this is a Search Console product feature, not an API surface)
- any crawl data source beyond what Google's URL Inspection API reports

### The honest v1 answer

The v1 crawl/indexation lane is not a crawl observatory. It is an **indexation eligibility read surface** over existing `ScUrlInspection` data.

The lane name "Crawl / Indexation Observatory" oversells what v1 can honestly provide.

The honest framing is:

```text
Indexation Eligibility Observatory v1 —
compute-on-read interpretation of existing ScUrlInspection records,
scoped to answering bounded questions about Google-reported indexed state
for project-owned URLs.
```

"Crawl" language is kept subordinate. VEDA does not crawl. VEDA preserves what Google reported about crawl/index state for specific inspected URLs.

---

## What This Lane Is

A bounded compute-on-read interpretation surface over existing `ScUrlInspection` observation records.

It answers questions like:

- which inspected URLs passed Google's indexation eligibility check?
- which inspected URLs were excluded, and what was the reported reason?
- is there a canonical mismatch between what the page declares and what Google selected?
- when was the URL last crawled, and by which user agent?
- how does indexation eligibility change over time for repeatedly-inspected URLs?
- what is the aggregate indexation posture across all inspected URLs for a property target?

This fits the VEDA pattern:

```text
entity + observation + time + interpretation
```

Applied here:

- **entity** = an inspected URL within a project-scoped Search Console property
- **observation** = the `ScUrlInspection` record already captured
- **time** = `capturedAt` when VEDA stored the inspection; `lastCrawlTime` as reported by Google
- **interpretation** = derived read surfaces computing eligibility summaries, canonical alignment, and trend over repeated inspections

---

## What This Lane Is Not

This lane is not:

- a crawler
- a site-audit platform
- a technical SEO command center
- a remediation workflow surface
- a sitemap monitoring system
- a robots.txt analyzer
- a broad site-inventory system
- a dashboard product
- a log-file analysis surface
- a replacement for external crawl tools (Screaming Frog, Sitebulb, etc.)
- general "crawl health" observability without a specific bounded source

If a proposed feature requires data that VEDA does not have from the URL Inspection API, it does not belong in this lane.

---

## Source Family

The v1 source family is exclusively **Google URL Inspection API** data as already captured in `ScUrlInspection`.

No other source is used at v1. No other source is planned at v1.

Source honesty rules:

- URL Inspection is point-in-time Google-reported state for one URL. It is not a live crawl. It is not general site truth.
- An inspection observation records what Google's index knew at capture time. It may be stale relative to the live page.
- Absence of an inspection record for a URL does not mean the URL is not indexed. It means VEDA has not inspected it.
- Inspection records for a URL captured at different times may show different states. This is expected and useful — it creates the time dimension for trend observation.
- The system must never claim site-wide indexation truth from sparse per-URL inspection data.

---

## Observed Entity

The observed entity is:

```text
A specific URL inspected under a project-scoped Search Console property target.
```

Identity is anchored by:

- `projectId`
- `scPropertyTargetId`
- `inspectedUrl`

Multiple inspection observations may exist for the same URL over time. That is the intended time model.

---

## Observed Evidence

The observed evidence is the set of promoted fields already stored on `ScUrlInspection`:

- `verdict` — overall eligibility
- `coverageState` — coverage classification
- `robotsTxtState` — crawl permission
- `indexingState` — indexing permission
- `pageFetchState` — fetch success/failure
- `googleCanonical` — Google's canonical selection
- `userCanonical` — the page's declared canonical
- `lastCrawlTime` — last Google crawl timestamp
- `crawledAs` — crawl user agent
- `capturedAt` — when VEDA captured this inspection
- `rawPayload` — full evidence

No additional evidence is captured for v1. The read surface derives interpretation from these existing fields.

---

## Time Model

Two time surfaces are relevant:

1. **`capturedAt`** — when VEDA stored the inspection observation. This is the primary sequencing anchor for trend analysis.
2. **`lastCrawlTime`** — when Google last crawled the URL, as reported by Google. This is useful context but is not controlled by VEDA.

Trend analysis over repeated inspections of the same URL uses `capturedAt` ordering.

---

## Scope: Target/URL Scoped

v1 is scoped to:

- **property-target level** for aggregate summaries ("across all inspected URLs for this property target, what is the indexation posture?")
- **URL level** for individual inspection history ("what has Google reported for this specific URL over time?")

v1 is not property-wide or site-wide. It only covers URLs that have been explicitly inspected.

---

## v1 Posture: Read-Only Over Existing Data

v1 is:

- **read-only** — no new writes, no new ingest routes, no new schema
- **compute-on-read** — pure library derivation from existing `ScUrlInspection` rows
- **no schema changes** — entirely over existing tables
- **no new tables, columns, enums, indexes, or migrations**

This follows the same posture as YouTube Y1 read surfaces, SERP Promotions, and GA4 read surfaces — squeezing more signal from existing observatory data before opening another ingest lane.

---

## Proposed Read Surfaces

The v1 package proposes two bounded read surfaces:

### 1. Property Indexation Summary

**Question answered:** Across all inspected URLs for this property target, what is the aggregate indexation posture?

**Conceptual output:**

- total inspected URLs (distinct URLs with at least one inspection)
- verdict distribution (count and proportion per verdict value)
- coverage state distribution
- canonical alignment rate (how often googleCanonical matches userCanonical)
- canonical mismatch list (URLs where they differ)
- robots/indexing block count
- fetch failure count by state
- crawl recency summary (how recently were these URLs last crawled by Google)

**Scope:** Latest inspection per URL only (dedup by most recent `capturedAt` per `inspectedUrl`).

**Route direction:** `GET /api/owned-performance/search-console/targets/:id/indexation-summary`

### 2. URL Inspection History

**Question answered:** For a specific inspected URL under this property target, what has Google reported over time?

**Conceptual output:**

- inspection timeline (ordered by `capturedAt` desc)
- per-inspection: verdict, coverageState, indexingState, pageFetchState, robotsTxtState, googleCanonical, userCanonical, lastCrawlTime, crawledAs
- canonical alignment per inspection
- state changes between inspections (if multiple exist)

**Scope:** Bounded by a `limit` query param (1–50, default 10).

**Route direction:** `GET /api/owned-performance/search-console/targets/:id/url-inspection-history`

With query param: `url` (required) — the inspected URL to retrieve history for.

---

## Schema Posture

**No schema changes at v1.**

All data already exists in `ScUrlInspection`. The read surfaces are pure compute-on-read.

If v1 proves useful and a future pass needs richer indexation observation (e.g., periodic bulk re-inspection with scheduling), that would be a separate bounded schema decision.

---

## Route Posture

Two thin GET routes under the existing Search Console route family:

```text
GET /api/owned-performance/search-console/targets/:id/indexation-summary
GET /api/owned-performance/search-console/targets/:id/url-inspection-history?url=<encoded-url>
```

Both routes:

- resolve project scope via `resolveProjectId(request)` with default fallback (safe for reads)
- enforce cross-project non-disclosure on property target lookup
- delegate to pure library functions
- return structured JSON responses
- are read-only — no writes, no EventLog entries

---

## Pure Library Direction

A pure library at `src/lib/owned-performance/search-console/sc-indexation-surfaces.ts` (or similar) containing:

- aggregate indexation summary computation
- per-URL inspection history assembly with dedup and ordering
- canonical alignment detection
- state-change detection between sequential inspections

No I/O, no `Date.now()`, deterministic ordering.

---

## Relationship to Search Console Lane

This lane is a **subordinate read extension** of the existing Search Console owned-performance lane.

It does not create a new observatory domain. It adds interpretation surfaces over an existing observation family (`ScUrlInspection`).

The placement under `docs/systems/veda/crawl-indexation/` is justified because the *interpretation concern* (indexation eligibility) is distinct from the Search Console *ingest concern* (capturing performance and inspection data). The docs make this source relationship explicit.

---

## Relationship to Future Crawl Work

If VEDA ever gains access to a broader crawl data source (e.g., log-file integration, external crawl tool integration, or Google's Index Coverage Report via BigQuery), that would be a separate lane with its own doctrine, schema judgment, and implementation plan.

This v1 lane does not pre-approve any of that future work. It stays bounded to what `ScUrlInspection` already provides.

---

## Explicitly Deferred

- **New ingest routes** — v1 is read-only over existing data
- **Schema changes** — no new tables, columns, enums, indexes
- **Sitemap monitoring** — no sitemap data source exists in VEDA
- **Robots.txt analysis** — URL Inspection reports robots.txt state per URL, but VEDA does not parse robots.txt files
- **Log file integration** — no log data source exists in VEDA
- **Bulk re-inspection scheduling** — VEDA does not schedule; operator-triggered inspection via existing route is sufficient
- **Site-wide crawl inventory** — VEDA only knows about URLs it has inspected
- **Cross-lane comparison** (SC inspection × SERP × GA4) — useful but separate
- **Remediation workflow** — does not belong in VEDA
- **Dashboard product behavior** — does not belong in VEDA
- **Alert surfaces** — deferred until v1 read surfaces prove useful
- **MCP tool definitions** — deferred follow-on
- **VS Code extension integration** — deferred follow-on

---

## Disagreements With Initial Framing

The initial package name "Crawl / Indexation Observatory" implies broader capability than what repo truth supports at v1.

1. **"Crawl" is misleading.** VEDA does not crawl. It preserves what Google reported. The crawl language should be subordinate, not co-equal.
2. **"Observatory" implies a new observation family.** v1 does not create a new observation family. It creates read surfaces over an existing one.
3. **A standalone lane folder is still justified** because the *interpretation concern* (indexation eligibility) is distinct from the Search Console *ingest concern* (capturing performance and inspection data). The docs make this subordinate relationship explicit.

The honest v1 name is **Indexation Eligibility Read Surfaces** over existing `ScUrlInspection` data. The folder remains `crawl-indexation` for future expansion if broader sources are ever added.

---

## Out of Scope

This document does not define:

- schema tables
- route code
- crawler architecture
- site-audit methodology
- remediation workflows
- dashboard UX
- SEO strategy authority
- cross-lane merge logic

---

## Maintenance Note

If future work tries to use this lane to justify:

- building a crawler inside VEDA
- adding a site-audit blob
- creating a remediation workflow
- pretending sparse inspection data is site-wide truth
- merging this into a technical-SEO command center

that is an architectural warning sign.

The durable rule remains:

- VEDA observes
- this lane interprets existing inspection observations
- source honesty beats helpful invention
- the lane stays bounded to what the data actually supports
