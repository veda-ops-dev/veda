# Search Console Overview

## Purpose

This document defines what the Google Search Console lane means inside current VEDA.

It exists to answer:

```text
What part of Google Search visibility and Google-controlled crawl/index reality belongs inside VEDA, and what does it explicitly not mean?
```

This is a successor doctrine and lane-framing doc.
It is not a schema file.
It is not a route contract.
It is not authority for implementation by itself.

If this document conflicts with current higher-order truth, the higher-order truth wins and this document must be updated.

---

## Authority Order

Before using this doc, read these first:

1. `docs/architecture/V_ECOSYSTEM.md`
2. `docs/SYSTEM-INVARIANTS.md`
3. `docs/VEDA_WAVE_2D_CLOSEOUT.md`
4. `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
5. `docs/architecture/architecture/veda/search-intelligence-layer.md`
6. `docs/architecture/testing/hammer-doctrine.md`
7. `docs/systems/veda/owned-performance/overview.md`

This doc is subordinate to those authority surfaces.

The following Search Console lane docs are subordinate to this doc:

- `docs/systems/veda/owned-performance/search-console-observatory.md`
- `docs/systems/veda/owned-performance/search-console-observatory-model.md`
- `docs/systems/veda/owned-performance/search-console-ingest-discipline.md`
- `docs/systems/veda/owned-performance/search-console-validation-doctrine.md`
- `docs/systems/veda/owned-performance/search-console-research-brief.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- `docs/systems/veda/owned-performance/search-console-hammer-story.md`
- `docs/systems/veda/owned-performance/search-console-implementation-plan.md`

---

## What Search Console Means Inside VEDA

Inside current VEDA, Search Console is valid only as a **Google Search observability surface**.

If and when this lane is implemented, VEDA would own only the following observability concerns:
- project-scoped observation of Google Search performance for owned properties and owned pages
- project-scoped observation of query, page, device, country, appearance, date, and hour slices where the source supports them
- bounded observation of crawl and indexation reality through the URL Inspection API where the source supports it
- time-aware snapshots or observations that can later be compared against SERP, YouTube, citation, and owned-performance lanes
- bounded interpretation over recorded Search Console observations

This fits the current VEDA pattern:

```text
entity + observation + time + interpretation
```

The Search Console lane is valid only when it remains inside that pattern.

---

## What Search Console Does Not Mean Inside VEDA

Search Console in VEDA does not mean:
- SEO strategy ownership
- keyword planning ownership
- editorial planning ownership
- technical-SEO execution ownership
- site remediation workflow ownership
- dashboard-product ambition
- rank-tracker theater pretending to be Google truth
- generic site-monitoring sprawl

Those concerns belong elsewhere:
- Project V plans
- V Forge executes
- external operational systems may remediate infrastructure or site-state issues

If a proposed Search Console feature starts deciding what should be published, what should be fixed next as canonical planning truth, or how teams should execute remediation, it is not a VEDA feature.

---

## Current Framing

The valid Search Console lane is:
- **observability-only**
- **project-scoped**
- **read-oriented by default**
- **thin-route + pure-library + hammer-validated**
- **small enough to stay useful**

The invalid Search Console lane is:
- an all-purpose SEO platform
- a crawler replacement
- a warehouse blob without bounded observation questions
- a remediation workflow engine
- a merged GA4 + Search Console fake truth surface

---

## Search Console and GA4 Are Different Lanes

This matters enough to say plainly.

### Search Console

Search Console is useful for **pre-click search visibility and Google-controlled crawl/index reality**.

It can describe things like:
- queries
- clicks
- impressions
- CTR
- average position
- page/query/device/country/search-appearance performance in Google Search
- hourly or date-grain reporting where supported
- indexed-state and inspection findings for specific URLs

### Google Analytics 4

GA4 is useful for **post-click owned performance**.

It can describe things like:
- page or route activity after arrival
- traffic source mix
- engagement behavior
- device and geography context after arrival
- time-based post-click performance patterns

These must remain separate observatory lanes even when they are later compared.

VEDA must not collapse them into one fake truth surface.

---

## Why This Lane May Be Worth Collecting

SERP observation tells VEDA what the public search results looked like.
YouTube observation tells VEDA what discovery surfaces looked like in that lane.
GA4 tells VEDA what happened after arrival on owned surfaces.

Search Console adds a different truth surface:
- what Google reported for owned-property search clicks and impressions
- which pages and queries actually surfaced inside Google Search
- what device/country and search-appearance slices are visible from Google-controlled reporting
- what Google index/inspection truth says about specific URLs

That comparison becomes useful later for questions like:
- which owned pages receive Google Search impressions but weak click-through
- whether page-level search visibility aligns with post-click traffic reality
- whether inspection/index state explains visibility gaps
- whether device or country patterns differ between search visibility and post-click behavior

This is still observability.
It is not strategy authority.

---

## Preferred First Surface

The preferred first Search Console surface is narrow:
- Search Analytics API as the main performance-observation floor
- URL Inspection API as a companion diagnostic/inspection surface
- no warehouse-first posture for v1
- no crawl-spider imitation inside this lane

This keeps the lane useful without turning VEDA into SEO swamp.

---

## Boundary Checks

A proposed Search Console feature belongs in VEDA only if all are true:
- it records or interprets observed Google-controlled reality
- it is project-scoped or explicitly global by current system rule
- it preserves time-aware observation history where time matters
- it does not create planning ownership
- it does not create execution ownership
- it can be validated with hammer-style invariants

If any of those fail, it belongs elsewhere or should be rejected.

---

## Doc Naming and Placement Rules

Successor docs for this lane must follow these rules.

### Placement

Place Search Console docs only under:

`docs/systems/veda/owned-performance/`

Do not create root-level `VEDA-GSC-*.md` fossils.
Do not scatter Search Console notes across random folders.

### Naming

Use:
- lowercase
- hyphen-separated
- plain functional names

Examples:
- `search-console-overview.md`
- `search-console-observatory.md`
- `search-console-observatory-model.md`
- `search-console-ingest-discipline.md`
- `search-console-validation-doctrine.md`
- `search-console-research-brief.md`

### Content Rules

Each successor doc should state:
- purpose
- ownership
- what it governs
- what it does not govern
- authority relationship to higher docs

---

## Maintenance Note

If this lane grows, it must grow by explicit bounded increments.

Do not let:
- keyword-planning authority
- remediation workflow ownership
- dashboard-product ambition
- cross-lane schema collapse
- schema inflation without invariants

crawl back into VEDA through the Search Console lane.

This surface should remain boring, observational, and testable.
