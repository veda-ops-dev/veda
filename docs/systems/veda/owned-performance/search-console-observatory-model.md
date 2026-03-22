# Search Console Observatory Model

## Purpose

This document defines the human-level observatory model for a future Search Console lane inside current VEDA.

It exists to answer:

```text
What are the entities, observations, time semantics, and interpretation boundaries for Search Console-based owned-property observability?
```

This is a doctrine and model doc.
It is not a schema file.
It is not a route contract.
It does not authorize implementation by itself.

If this document conflicts with the live schema or higher-order authority docs, the authoritative sources win.

---

## Ownership

This doc belongs to VEDA because it defines a possible observatory lane.

VEDA owns this lane only where it remains:
- observational
- project-scoped
- time-aware
- interpretation-safe

Project V and V Forge do not inherit ownership here.

---

## What This Doc Is and Is Not

### What it is

A doctrine-level statement of:
- the core pattern applied to Search Console
- the planning-posture entity and observation model
- the identity and joinability posture direction
- the time semantics that must be explicit in any implementation
- the truth surface split
- the interpretation boundary
- out-of-scope constraints

### What it is not

- Approved schema tables
- Final normalization rules
- Route contracts
- Final dimension allowlists
- Dashboard product scope
- Finalized hourly/final-data policy

Those must wait for the research brief to be executed against a real Search Console property.

---

## Core Pattern

The Search Console lane must follow the current VEDA pattern:

```text
entity + observation + time + interpretation
```

Applied here:

- **entity** = an owned property, owned page, query-page slice, or inspected URL within a VEDA project
- **observation** = Search Console-reported performance or inspection measurements for that subject
- **time** = report date or hour where supported, plus capturedAt when VEDA fetched the record
- **interpretation** = read-oriented diagnostics derived from captured observations; not materialized at v1

The lane fails if any one of those is replaced by planning or execution ownership.

---

## Primary Observatory Objects

The Search Console lane has two primary observatory object families.

### 1. Search Analytics observation

The primary performance observation for this lane is conceptually:

```text
A project-scoped Search Console performance observation, captured for a declared property,
for a specific reporting window, recording what Google Search reported for a bounded
page/query/device/country/appearance slice during that period.
```

This is not a rank-tracker row.
It is an observatory record: what Google reported, for which slice, for which time window.

### 2. URL Inspection observation

The primary inspection observation for this lane is conceptually:

```text
A project-scoped URL inspection record, captured for a declared property and inspection URL,
recording what Google reported about indexed state, canonical state, crawl/coverage state,
and related inspection fields at the time the inspection was requested.
```

This is not a live crawler result.
It is a Google-reported inspection observation.

These two families should remain separate in the model even if later read surfaces compare them.

---

## Entity Model

A future Search Console lane should distinguish clearly between:

### 1. Property configuration entity

The governed declaration of which Search Console property a VEDA project observes.

This is not an observation row.
It records:
- project identity
- Search Console property identity (`siteUrl` or equivalent declared property target)
- property-type posture (domain property vs URL-prefix property) where relevant
- optional operator notes

This is the configuration anchor that makes observations interpretable.

### 2. Search-performance observation entity

An immutable performance record for a bounded Search Analytics slice.

Conceptual fields that may belong here:
- project identity
- property identity
- page identity where present
- query identity where present
- grouping dimensions actually used for this observation
- reporting date or hour window
- captured-at time
- clicks
- impressions
- CTR
- average position
- freshness/finality state where relevant
- raw payload evidence
- promoted hot fields

The exact table structure, field names, and whether dimensions are represented as base rows plus breakdown rows, or via a narrower bounded family of observation tables, is not decided here.
That is a schema judgment deferred until after the research brief.

### 3. Inspection observation entity

An immutable inspection record for a single inspected URL under a declared property.

Conceptual fields that may belong here:
- project identity
- property identity
- inspected URL
- captured-at time
- inspection result state fields
- canonical signals
- crawl/fetch state
- sitemap references where present
- rich-results findings where present
- raw payload evidence
- promoted hot fields

Again, exact field names and table shape are deferred.

---

## Identity and Joinability Posture

Joinability matters more than metric volume here too.

The main identity surfaces in this lane are not identical to GA4 identity.

### Search Analytics page identity direction

At planning posture, page identity for Search Console observations likely uses the `page` dimension exactly as reported by Search Console.

That means:
- full URL identity is likely the source truth for Search Console page observations
- scheme and hostname are part of the page identity surface
- normalization must be minimal and carefully governed

Do not aggressively rewrite page URLs at ingest unless a specific normalization rule is justified by observed property data.

### Query identity direction

Queries are provider-reported values and should be preserved honestly.

That means:
- no stemming
- no clustering
- no speculative normalization
- no rewriting to planning vocabulary

### Inspection identity direction

Inspection identity is anchored by:
- declared property target
- inspected URL
- captured-at time

The same inspected URL may legitimately receive multiple inspection observations over time.

### Search Console identity vs GA4 identity

Search Console `page` values are full URLs.
GA4 `pagePath` values are path-only and typically require hostname to join meaningfully.

These are not the same identity space.
Any future GA4 ↔ Search Console comparison must apply explicit identity reconciliation at the comparison layer.
They must not be assumed to join automatically.

---

## Observation Model

The Search Console lane likely needs two separate observation families.

### Search-performance observation family

A useful Search Analytics observation should preserve:
- project scope
- property scope
- the exact dimension set used for the query
- reporting date or hour value where requested
- captured-at time
- clicks
- impressions
- CTR
- average position
- raw payload evidence
- promoted hot fields for diagnostics
- freshness/finality state when relevant

### Candidate dimension families

The following are plausible dimension families for bounded v1 use:
- `page`
- `query`
- `country`
- `device`
- `searchAppearance`
- `date`
- `hour`

Which combinations become real observation surfaces must be decided after the research brief confirms what is actually useful, stable, and bounded.

### Inspection observation family

A useful URL Inspection observation should preserve:
- project scope
- property scope
- inspection URL
- captured-at time
- Google-reported inspection state fields
- canonical signals
- coverage/crawl/fetch state
- rich-result state where present
- raw payload evidence
- promoted hot fields for diagnostics

Inspection observations are not time-series performance rows.
They are point-in-time Google inspection observations.

---

## Time Semantics

This lane must keep multiple distinct time values explicit.

### Reporting date

For Search Analytics date-grain records, the date dimension is the primary time anchor describing when the performance occurred.

### Reporting hour

For hourly records where supported, the hour value is the primary sub-day anchor describing when the performance occurred.

### Captured-at time

When VEDA fetched the performance or inspection observation.

This is server-assigned at ingest time.

### Fresh/non-final vs final state

Where the provider distinguishes between fresh/partial and finalized data, that distinction must remain explicit.

Do not silently mix partial/fresh observations into the same truth posture as final observations.

### Why these must stay distinct

Storing only `capturedAt` without provider-reported time anchors destroys time-series meaning.
Storing only provider-reported dates without `capturedAt` harms auditability.
Collapsing fresh and final states into one truth surface creates false certainty.

All of these must remain explicit where relevant.

---

## Truth Surface Split

### Primary truth for performance
Search Analytics API reporting data.

### Primary truth for inspection
URL Inspection API results.

### Secondary enrichment
No secondary enrichment is planned at v1.

Search Console observations should remain grounded in Google-controlled sources only for the first slice.

### Validation support
Manual/operator spot-checks where needed to confirm that preserved observations still match the Search Console product surfaces closely enough for the bounded questions being asked.

This supports readiness confirmation and can reveal access or semantics misunderstandings before ingest is built.

---

## Interpretation Boundary

Derived interpretation may include things like:
- which pages consistently receive impressions but weak clicks
- which query/page relationships appear materially stable over time
- whether inspection/index state appears related to visibility gaps for specific URLs
- how Search Console page-level visibility compares to GA4 post-click performance for reconciled URLs

Derived interpretation may not become:
- keyword strategy authority
- remediation workflow ownership
- canonicalization planning authority
- publishing workflow guidance
- execution ownership of any kind

Interpretation stays read-oriented and compute-on-read.
Planning and execution remain elsewhere.

---

## Relationship to Future Crawl / Indexation Work

The URL Inspection API gives bounded Google-reported inspection truth.
It does not make VEDA a crawler.

A future crawl or indexation lane may exist separately if bounded observability needs justify it.
That future lane must not be smuggled into the Search Console model by pretending inspection results are equivalent to full crawl state.

Search Console inspection truth is Google-reported point-in-time status for inspected URLs.
That is narrower than general crawl tooling and should stay narrower.

---

## Out of Scope

This model does not authorize:
- keyword clustering or topic inference
- generic site crawling
- remediation workflows
- SEO task orchestration
- full-history warehouse export posture
- BigQuery-first design at v1
- GA4 data in the Search Console observation layer
- dashboard product features
- SEO planning authority

Those may be discussed elsewhere.
They are not the observatory model here.

---

## Maintenance Note

If future work tries to force this lane into:
- an SEO platform
- a crawler product
- a merged GA4/Search Console warehouse
- a dashboard product
- an execution authority surface

stop and reassess.

The Search Console lane is valid only while it remains a narrow, time-aware, project-scoped observatory of Google-reported search-performance and inspection truth.
