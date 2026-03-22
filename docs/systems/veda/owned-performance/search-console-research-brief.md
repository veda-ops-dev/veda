# SC-OP — Search Console Observatory: Research Brief

## Document Authority

This brief is grounded against:
- Current clean-repo truth: `C:\dev\veda-ops-dev\veda`
- Authority order: V_ECOSYSTEM.md → SYSTEM-INVARIANTS.md → VEDA_WAVE_2D_CLOSEOUT.md → SCHEMA-REFERENCE.md → search-intelligence-layer.md → hammer-doctrine.md → owned-performance docs
- Official external references for this lane must prefer Google Search Console API and Help documentation
- No live Search Console property has been accessed yet in the repo workflow. This brief defines the research that must happen before schema or route design is justified.

---

## 1. Research Brief Framing

### What SC-OP Is

SC-OP is the minimum observation floor needed to record project-scoped, Google-controlled search-performance and inspection observations over time, drawn from a declared Search Console property, with explicit time semantics, bounded dimension posture, and a narrow enough source-honesty model to remain trustworthy and boring.

Its purpose is to create a repeatable, append-friendly, hammer-testable observation ledger for:
- Search Analytics performance observations
- URL Inspection observations

This is the substrate from which later read surfaces can be derived on read:
- page-level visibility trends
- bounded query/page comparison
- inspection-state diagnostics
- cross-lane Search Console ↔ GA4 comparison for reconciled URLs

SC-OP is not those read surfaces. It is the floor they require.

SC-OP fits the existing VEDA pattern:

```text
entity + observation + time + interpretation
```

Applied here:
- **entity** = a project-scoped Search Console property, page/query slice, or inspected URL
- **observation** = a Search Console-reported performance row or inspection result
- **time** = reporting date or reporting hour where supported, plus capturedAt when VEDA fetched the data
- **interpretation** = deferred to derived read surfaces; not materialized at SC-OP v1

### What SC-OP Is Not

SC-OP is not:
- an SEO platform
- a keyword-planning system
- a remediation workflow surface
- a crawler replacement
- a rank-tracker clone
- a merged Search Console + GA4 truth layer
- a BigQuery-first warehouse project at v1
- a content planning or publishing surface

SC-OP is also not the derived read surfaces it enables. Cross-lane comparison and site-state interpretation are later derivation layers, not the observation floor itself.

### Why the Observation Floor Must Come First

Without a confirmed observation floor:
- row-limit and truncation behavior gets ignored instead of designed around
- fresh/non-final data gets mixed with final data and produces false certainty
- dimension combinations are chosen because they sound useful rather than because they are bounded and stable
- inspection results get over-interpreted as general crawl truth
- hammer-testable behavior is impossible to define before the ingest contract is clear
- schema design becomes speculative rather than grounded in what the real property and APIs actually deliver

The current VEDA pattern is to nail the observation floor first, then build derivation on top of it. SC-OP must follow the same discipline.

---

## 2. Research Buckets

### Bucket 1: Property Access and SiteUrl Reality

**What must be confirmed:**

1. What Search Console property is the source of truth for each VEDA-managed project?
   - URL-prefix property?
   - domain property?
   - multiple properties per owned surface?

2. What exact `siteUrl` value must be used for API calls for the target property?

3. Can the Search Analytics API be reached with available operator credentials for that property?

4. Can the URL Inspection API be reached with available operator credentials for that property?

5. Are there property-type constraints that change how observations should be modeled or how inspected URLs must be scoped?

**Why it matters:**

Every downstream design decision depends on knowing the real property target and whether both source families are actually reachable for that property. Search Console property identity is not hand-wavy metadata; it is the governed anchor that makes all later observations interpretable.

**What outcome is sufficient to proceed:**

A successful operator-confirmed access check for the real property, with the correct `siteUrl` form documented and both Search Analytics and URL Inspection reachability confirmed or explicitly bounded.

---

### Bucket 2: Search Analytics Dimension Posture

**What must be confirmed:**

1. Which dimension combinations are actually worth observing first?
   - `page + date`
   - `page + query + date`
   - `page + device + date`
   - `page + country + date`
   - `page + searchAppearance + date`
   - hourly variants where supported

2. Which dimension combinations remain bounded enough to stay useful without turning into row-exhaust theater?

3. What practical value do `query`-level rows add for the owned properties in scope?

4. Are there dimensions that are technically available but strategically poor for v1 because they blow up row count or weaken joinability?

**Why it matters:**

Search Analytics is not useful just because it can return rows. The lane needs a bounded observation shape. A page-level anchor is likely more durable than a giant query exhaust dump, but that must be decided against real use and real property scale.

**What outcome is sufficient to proceed:**

A documented first observation shape for v1, likely centered on page-grain and a small number of bounded comparison shapes, with a clear rejection of unbounded query exhaust at the floor layer.

---

### Bucket 3: Row Limits, Truncation, and Quota Reality

**What must be confirmed:**

1. How does the property behave under the intended dimension combinations and date windows?

2. What practical row counts are returned for the likely v1 queries?

3. Does the property hit top-row truncation quickly for page/query combinations?

4. Which fetch patterns are quota-safe and which are not?

5. Is the lane better served by narrower repeated bounded pulls rather than large, expensive requests?

**Why it matters:**

Search Analytics API behavior is explicitly bounded by row limits, top-row behavior, and quota rules. Ignoring those constraints will produce a design that pretends to observe more than it really does. That is architectural dishonesty.

**What outcome is sufficient to proceed:**

A bounded fetch posture that is honest about:
- which rows are intentionally observed
- which rows are not guaranteed to be present
- what date windows and dimension shapes are quota-safe

---

### Bucket 4: Freshness and Finality Semantics

**What must be confirmed:**

1. Does the v1 lane need only final daily observations, or is there real value in preserving fresh/non-final observations too?

2. If fresh/non-final observations are preserved, how are they labeled and kept distinct from final observations?

3. Is hourly data genuinely useful for the bounded observability questions, or is it noise bait for v1?

4. If hourly data is used, what observation shape keeps it bounded and interpretable?

**Why it matters:**

Search Console distinguishes between final and fresher partial states. If the lane collapses those into one truth posture, downstream readers will infer a certainty the source does not provide.

**What outcome is sufficient to proceed:**

A declared v1 freshness posture, likely one of:
- final daily only
- final daily plus explicitly separate fresh/hourly observation family

But not a muddled mix.

---

### Bucket 5: URL Inspection Value and Boundaries

**What must be confirmed:**

1. Which inspection fields are worth preserving as promoted fields at v1?

2. Which URLs are worth inspecting first?
   - all pages?
   - only priority owned pages?
   - only URLs already observed in page-level Search Analytics?

3. How often would repeated inspection of the same URL be useful?

4. Which inspection results are stable enough to preserve as observatory truth, and which are too episodic to justify wide collection?

5. What exactly does the property return for canonical, coverage, crawl, sitemap, and rich-result findings on representative URLs?

**Why it matters:**

The URL Inspection API is valuable, but it is easy to over-claim from it. This bucket prevents the lane from turning one inspected-URL response into fake whole-site truth.

**What outcome is sufficient to proceed:**

A bounded v1 inspection posture, likely focused on targeted inspections of declared priority URLs or URLs already observed at page level, with a small promoted-field surface and strong source-honesty rules.

---

### Bucket 6: Page Identity and Cross-Lane Joinability

**What must be confirmed:**

1. What do Search Console `page` values actually look like for the target property?
   - scheme present?
   - hostname present?
   - trailing slash consistency?
   - parameterized URLs appearing materially?

2. How often do Search Console page URLs align cleanly with owned canonical URLs?

3. What is the minimum safe reconciliation rule for future GA4 ↔ Search Console comparison?

4. Are there meaningful property realities such as multiple hostnames, locale prefixes, or alternate canonicals that complicate simple joins?

**Why it matters:**

Search Console and GA4 do not share the same page identity shape. Search Console page values are full URLs; GA4 typically gives path plus hostname dimensions. A future cross-lane comparison needs explicit reconciliation, but the observation floor must first understand the actual page-shape reality.

**What outcome is sufficient to proceed:**

A documented page-identity posture that preserves Search Console values honestly at ingest and defers cross-lane reconciliation to a later comparison layer, with known gotchas documented.

---

### Bucket 7: History Depth and Bulk-Export Escalation Posture

**What must be confirmed:**

1. How much useful Search Console history is needed for the first bounded lane?

2. Is the regular API sufficient for the intended property scale and questions?

3. At what point would BigQuery bulk export become a justified escalation path?

4. What would be lost or gained by starting warehouse-first instead of API-first?

**Why it matters:**

The API and bulk export are different architectural moves. VEDA should not escalate to warehouse posture just because it exists. But the lane should also know when API limits become a real blocker for bounded questions.

**What outcome is sufficient to proceed:**

A declared v1 posture of API-first unless property scale or research results prove that bounded observability questions cannot be answered honestly without bulk export.

---

## 3. Priority Ranking

Research buckets ranked by importance for unblocking SC-OP:

**1. Bucket 1 — Property Access and SiteUrl Reality**
Nothing else matters if the real property target and credential posture are not confirmed.

**2. Bucket 2 — Search Analytics Dimension Posture**
The lane cannot be designed until the bounded observation shape is chosen.

**3. Bucket 3 — Row Limits, Truncation, and Quota Reality**
This is the key source-honesty constraint. The lane must know what it can actually observe reliably.

**4. Bucket 5 — URL Inspection Value and Boundaries**
Important because the inspection lane is useful but easy to over-claim from.

**5. Bucket 4 — Freshness and Finality Semantics**
Important for correctness, but it can be decided after the basic floor shape is known.

**6. Bucket 6 — Page Identity and Cross-Lane Joinability**
Important for future comparison layers and page-anchor confidence.

**7. Bucket 7 — History Depth and Bulk-Export Escalation Posture**
Important, but lower priority than proving the first bounded API-based floor.

---

## 4. Failure Modes

**1. Designing a schema that implies exhaustive site truth**
If schema is designed as though Search Analytics returns complete site exhaust for all relevant dimensions, downstream readers will interpret missing rows as missing performance rather than unobserved scope. That is false.

**2. Mixing final and fresh data silently**
If fresh/non-final rows and final rows are stored as if they are the same truth state, later comparisons will show noisy drift that looks like system error rather than source finalization behavior.

**3. Treating URL Inspection like a crawler**
If one inspection result is treated as equivalent to full crawl or index truth for a site section, the lane will over-claim beyond what the source provides.

**4. Letting query exhaust drive the architecture**
If `query`-level appetite drives v1 schema before page-anchor questions are settled, the lane turns into warehouse bait and loses bounded observability discipline.

**5. Pretending cross-lane joins are solved when they are not**
If Search Console page URLs are treated as trivially identical to GA4 page identity, later comparison layers will silently misjoin or drop meaningful rows.

**6. Ignoring quotas and request cost**
If the lane assumes it can repeatedly query wide windows and expensive dimension shapes without consequence, the operational posture will be brittle and dishonest.

---

## 5. Recommended Research Sequence

The exact bounded research sequence to run before SC-OP schema/route judgment:

**Step 1: Property and access confirmation (Bucket 1)**

Before anything else:
- confirm the real Search Console property for the target project
- document the correct `siteUrl`
- confirm Search Analytics reachability
- confirm URL Inspection reachability
- document any property-type caveats

If property access is unclear: stop until it is resolved.

**Step 2: Bounded Search Analytics shape decision (Bucket 2 + Bucket 3)**

Using official docs and small proving-surface queries:
- test likely dimension shapes
- observe practical row behavior
- document which shapes remain bounded and useful
- reject warehouse-style exhaust posture for v1

**Step 3: Freshness policy decision (Bucket 4)**

Once the floor shape is clearer:
- decide whether v1 is final-daily only or includes a separately-modeled fresh/hourly family
- document the distinction explicitly

**Step 4: URL Inspection proving pass (Bucket 5)**

Using a bounded set of representative URLs:
- inspect what fields actually come back
- identify the minimal promoted-field surface
- define which URLs are worth inspecting at v1

**Step 5: Page identity and cross-lane notes (Bucket 6)**

Using representative page-level Search Analytics values:
- document page URL reality
- note join gotchas relative to GA4
- keep reconciliation rules out of the ingest floor for now

**Step 6: Escalation posture review (Bucket 7)**

After the bounded API floor is understood:
- decide whether regular API is sufficient for v1
- document when BigQuery bulk export would become justified later

**Step 7: Schema and route judgment**

Only after Steps 1–6 are complete: design the SC-OP observation schema and ingest route contract.

The schema must follow the existing VEDA pattern:
- thin route handler
- pure normalizer / shape interpreter library
- atomic write with EventLog where required
- idempotency on a declared uniqueness key
- `rawPayload` preserved
- hot fields promoted explicitly

Write the hammer spec before writing the route.
The hammer spec is the proof that the design is testable.

---

## 6. Official API Research Findings

External official-source research against Google documentation has been completed. Key findings are summarized here for reference. These findings informed the schema judgment in `search-console-schema-judgment.md`.

### Search Analytics API (confirmed from official docs)

- Dates use `YYYY-MM-DD` format in PT timezone (not `YYYYMMDD`)
- Dimensions: `date`, `hour`, `page`, `query`, `country`, `device`, `searchAppearance`
- Metrics per row: `clicks` (double), `impressions` (double), `ctr` (double 0–1), `position` (double)
- `dataState` parameter: omitted or `"final"` (finalized only), `"all"` (includes fresh), `"hourly_all"` (hourly with partial data)
- Response metadata: `first_incomplete_date` or `first_incomplete_hour` marks the boundary of incomplete data
- `rowLimit`: 1–25,000 per request; max 50,000 rows per day per site per search type
- API returns **top rows only** sorted by clicks descending — not exhaustive
- Anonymized queries are omitted from results (privacy filtering)
- Data availability: typically 2–3 days latency for final data
- Load quota: queries grouped/filtered by page AND query are the most expensive
- QPS quota: 1,200 QPM per site, 1,200 QPM per user

### URL Inspection API (confirmed from official docs)

- Request: `inspectionUrl` + `siteUrl` + optional `languageCode`
- Returns indexed version only — not a live-fetch crawl of the current URL
- Response includes `indexStatusResult` (verdict, coverageState, robotsTxtState, indexingState, lastCrawlTime, pageFetchState, googleCanonical, userCanonical, crawledAs, sitemap[], referringUrls[]), plus optional `ampResult` and `richResultsResult`
- Quota: 2,000 QPD per site, 600 QPM per site

### BigQuery Bulk Export (confirmed from official docs)

- Push-based: Search Console pushes to BigQuery daily, not pull-based
- No row limits (unlike the API)
- Requires Google Cloud project with billing
- Not accessible through the Search Console API — separate setup
- Clearly a future escalation path, not a v1 default

### Implications for v1 Design

- `YYYY-MM-DD` date format must be stored as-is (different from GA4's `YYYYMMDD`)
- Page-level daily final data is the correct v1 floor (query-level is most expensive and hits row limits fastest)
- `dataState` field should be present in schema even if v1 only stores `"final"` — prevents future migration
- Metrics should be stored as `Float` (API type is double)
- The lane must be honest about top-row truncation: absent pages are not-observed, not observed-absent
- URL Inspection is point-in-time diagnostic, not general site truth

---

## Document Notes

- This brief was produced against current clean-repo truth in `C:\dev\veda-ops-dev\veda`.
- Official API research has been completed against Google Search Console documentation.
- Schema judgment, hammer story, and implementation plan have been produced based on these findings.
- Bulk export to BigQuery is a possible future escalation path, not the default architectural posture for v1.
