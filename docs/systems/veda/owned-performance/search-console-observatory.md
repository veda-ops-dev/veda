# Search Console Observatory

## Purpose

This document defines how Google Search Console should be understood inside current VEDA.

It exists to answer:

```text
What is the bounded observability role of Search Console inside VEDA, and what questions must it answer without turning VEDA into SEO warehouse theater?
```

This is a successor doctrine and research-alignment doc.
It is not a schema file.
It is not a route contract.
It is not a dashboard product plan.

If this document conflicts with current higher-order truth, the higher-order truth wins and this document must be updated.

---

## Authority

Read this doc under:
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/VEDA_WAVE_2D_CLOSEOUT.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- `docs/architecture/architecture/veda/search-intelligence-layer.md`
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/overview.md`
- `docs/systems/veda/owned-performance/search-console-overview.md`

Official external references for this lane should prefer:
- Google Search Console API official documentation
- Google Search Console Help documentation where API behavior and product limits intersect

The model posture for this lane is defined in:
- `docs/systems/veda/owned-performance/search-console-observatory-model.md`

The research sequence that must run before schema/route judgment is defined in:
- `docs/systems/veda/owned-performance/search-console-research-brief.md`

---

## What Search Console Is Inside VEDA

Inside current VEDA, Search Console is a **Google Search visibility and inspection observatory surface**.

That means Search Console may be used to observe things like:
- how owned properties and owned pages performed inside Google Search
- which queries, pages, devices, countries, and appearances are visible through Google-controlled reporting
- how clicks, impressions, CTR, and average position change over time
- what the URL Inspection API reports about indexing, canonicalization, crawl, and sitemap relationships for specific owned URLs

This fits the VEDA pattern:

```text
entity + observation + time + interpretation
```

Applied here:
- **entity** = an owned property, owned page, query-page slice, or inspection target URL within a VEDA project
- **observation** = Search Console-reported performance or inspection measurements for that subject
- **time** = report date or hour where supported, paired with the time VEDA captured the data
- **interpretation** = later read-oriented comparison against SERP, YouTube, citation, or GA4 lanes

The formal entity model, time semantics, and observation floor posture are defined in `search-console-observatory-model.md`.

---

## What Search Console Is Not Inside VEDA

Search Console inside VEDA is not:
- a rank tracker pretending to see all of Google
- a keyword strategy engine
- a remediation workflow surface
- a technical-SEO command center
- a dashboard product
- a replacement for GA4
- a crawler or site-audit spider
- a planning or execution system

If a proposed Search Console feature starts deciding what should be built next, what should be fixed next, how pages should be optimized next, or what canonical strategy should be executed, it has crossed out of VEDA.

---

## Why Search Console May Be Worth Collecting

SERP observation shows what the public search surface looked like when VEDA searched.
Search Console shows what Google reports for the owned property itself.

That makes Search Console useful for bounded questions like:
- which owned pages actually received impressions and clicks from Google Search
- which query/page combinations matter enough to preserve as observatory truth
- whether device, country, or appearance slices change materially over time
- whether Google index/inspection state helps explain visibility gaps for specific URLs
- whether page-level search visibility aligns with post-click traffic reality in GA4

This is still observability.
It is not SEO strategy authority.

---

## What Makes Search Console Useful But Dangerous

Search Console is useful because it comes from Google-controlled reporting for owned properties.

Search Console is dangerous because it can tempt the system toward:
- keyword obsession
- full-firehose warehouse ambition
- crawl-tool imitation
- dashboard sprawl
- remediation workflow creep

The lane stays clean only if VEDA asks the narrower question:

```text
What observed Google Search and inspection signals materially help interpret owned-property visibility and index state?
```

Not:

```text
How can VEDA become the whole SEO department?
```

---

## Preferred First Questions

A bounded first Search Console slice should focus on questions like:
- which owned pages received meaningful Google Search impressions and clicks
- which page/query relationships are worth preserving at bounded scope
- what device, country, and search-appearance slices are stable enough to matter
- what hourly freshness, if any, is useful without turning the lane into noisy partial-data theater
- what URL Inspection findings are worth preserving as bounded diagnostic observations

A bounded first Search Console slice should not try to answer everything Search Console can theoretically expose.

---

## Search Analytics and URL Inspection Must Stay Distinct

The Search Console lane contains two clearly different source families.

### Search Analytics API

Useful for time-aware search-performance observation:
- clicks
- impressions
- CTR
- average position
- grouped by dimensions such as query, page, country, device, appearance, date, and hour where supported

### URL Inspection API

Useful for targeted URL-state observation:
- indexing verdicts
- coverage state
- crawl state
- canonical signals
- referring sitemap information
- rich-results findings where present

These may later be compared.
They must not be collapsed into one fake row shape at v1.

The Search Analytics floor and the inspection floor should be modeled as separate but related observatory surfaces.

---

## Freshness and Completeness Posture

Search Console data is useful only if the lane is honest about completeness.

Key posture rules:
- Search Analytics API is suitable for a bounded observation floor, not a fantasy promise of complete site exhaust
- partial/fresh data and finalized data are different truth states and must not be silently mixed
- hourly data is useful only when explicitly requested and clearly labeled as fresh/non-final where applicable
- URL Inspection describes indexed-state truth for the version known to Google, not a live-fetch crawl of the current URL

This lane must preserve source honesty rather than smoothing inconvenient distinctions away.

---

## Query and Page Scope Posture

The first lane must stay bounded.

That means:
- page-level observation is likely the most durable anchor for joins to other VEDA lanes
- query-level detail is valuable but must be bounded to avoid warehouse sprawl
- dimension combinations should be chosen because they answer stable observability questions, not because the API technically allows them
- top-row limits, quotas, and data truncation behavior are design constraints, not annoying footnotes to ignore

A smaller, honest observatory is more useful than a larger but misleading row pile.

The row-limit and scope posture for this lane is defined more concretely in `search-console-research-brief.md`.

---

## Relationship to GA4

Search Console and GA4 must remain distinct.

### Search Console
Describes pre-click search visibility and inspection reality.

### GA4
Describes post-click owned-performance observation.

These may later be compared.
They must not be collapsed into one fake truth surface.

GA4 identity and Search Console identity are not guaranteed to match automatically.
Any future comparison layer must apply explicit identity reconciliation.

---

## Access and Property Reality

This lane depends on two different truths:

### 1. Property-side access reality
If the property is not accessible with the right siteUrl / credential posture, the observatory does not exist.

### 2. API-side behavior reality
If dimension support, quotas, row limits, freshness states, and inspection semantics are misunderstood, the observatory lies differently.

That means official-source research and small proving-surface checks matter before schema ambition.

The structured research sequence that must run before schema/route judgment is defined in:
- `docs/systems/veda/owned-performance/search-console-research-brief.md`

---

## Current Implementation Posture

The current posture must stay conservative.

Schema and route work should not begin until the research brief has been executed against a real Search Console property.

Until then:

### 1. Confirm the research brief first
Run the research sequence defined in `search-console-research-brief.md` before any implementation judgment.

### 2. Keep the first surface small
A narrow Search Console floor is better than broad SEO sprawl.

### 3. Prefer explicit observations over dashboard imitation
VEDA should preserve queryable observatory truth, not build a keyword museum.

### 4. Keep Search Console separate from GA4
Comparison can come later. Collapse must not.

### 5. Use official source documentation
This lane should be grounded in official Search Console API and Help behavior, not SEO-tool folklore.

---

## Out of Scope

This document does not define:
- schema tables
- route contracts
- keyword clustering logic
- dashboard UX
- site remediation workflows
- generic crawl tooling
- ad-platform or campaign data collection
- business-intelligence product scope

Those concerns require separate explicit judgment if they ever become real work.

---

## Maintenance Note

If this lane grows, it must grow by explicit bounded increments.

Do not let:
- remediation ownership
- SEO strategy ownership
- analytics-product ambition
- crawl-spider imitation
- schema inflation without invariants

crawl back into VEDA through the Search Console lane.

This surface should remain boring, observational, and testable.
