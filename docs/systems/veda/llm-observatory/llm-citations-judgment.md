# LLM Citations / Mentions v1 — Judgment

## Purpose

This document pins the design decisions for the LLM Citations / Mentions v1 observability lane.

It exists to answer:

```text
What bounded observability over LLM mention and citation data
can VEDA provide using DataForSEO's LLM Mentions API as the source family,
and what must remain deferred until credits are enabled and first live payloads are captured?
```

This is a judgment artifact. It is not route code. It is not a schema migration.

---

## ⛔ ACTIVATION GATE

**Live implementation of this lane is deferred.**

Reasons:
1. DataForSEO credits / activation for the LLM Mentions API endpoints are not yet enabled on the VEDA account
2. First live provider payload capture has not occurred
3. Any schema or promoted-field assumptions that depend on actual payload shape remain provisional until live capture

**Coding does not start until:**
1. DataForSEO account has the LLM Mentions endpoints activated (requires $100/month minimum commitment)
2. First live payload from the Search Mentions endpoint has been captured and inspected
3. This judgment doc has been truth-synced against the actual payload shape

This gate is non-negotiable. Do not implement routes, schema, or ingestion code until it is satisfied.

---

## Authority

Subordinate to, in order:

1. `docs/architecture/V_ECOSYSTEM.md`
2. `docs/SYSTEM-INVARIANTS.md`
3. `docs/VEDA_WAVE_2D_CLOSEOUT.md`
4. `docs/ROADMAP.md`
5. `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
6. `docs/architecture/architecture/veda/observatory-models.md`
7. `docs/architecture/architecture/api/api-contract-principles.md`
8. `docs/architecture/architecture/api/validation-and-error-taxonomy.md`
9. `docs/architecture/testing/hammer-doctrine.md`

If this document conflicts with any of the above, the higher-authority source wins and this doc must be updated.

---

## What This Lane Is

A bounded VEDA observability lane for recording and reading LLM mention/citation observations using DataForSEO's LLM Mentions API as the source family.

The lane captures what DataForSEO reports about how keywords, domains, and pages appear in LLM-generated responses (currently Google AI Overviews and ChatGPT). It stores those observations as immutable point-in-time records and exposes bounded read surfaces over them.

---

## What This Lane Is Not

- Not a crawler or scraper of LLM outputs
- Not an AI visibility scoring system
- Not a recommendation or strategy engine
- Not a prompt engineering workflow
- Not a model benchmarking surface
- Not a dashboard product
- Not a "GEO domination center"
- Not a cross-lane mega-merge with SERP or Search Console data
- Not a sentiment analysis pipeline
- Not a real-time alerting system
- Not a schema empire built on guessed fields

---

## Provider Truth Basis

### Product Name

DataForSEO calls this surface **LLM Mentions API**, part of their **AI Optimization API** family.

### Endpoints Available (per official docs)

The LLM Mentions API provides five Live-only endpoints:

1. **Search Mentions** (`/v3/ai_optimization/llm_mentions/search/live`) — detailed mention data including question/answer pairs, cited sources, non-cited search results, AI search volume, monthly search volume trends
2. **Aggregated Metrics** (`/v3/ai_optimization/llm_mentions/aggregated_metrics/live`) — consolidated overview of mention metrics grouped by location, language, platform, and domains
3. **Cross Aggregated Metrics** (`/v3/ai_optimization/llm_mentions/cross_aggregated_metrics/live`) — multi-target comparison of mention metrics in a single request
4. **Top Domains** (`/v3/ai_optimization/llm_mentions/top_domains/live`) — aggregated mention metrics grouped by most frequently mentioned domains
5. **Top Pages** (`/v3/ai_optimization/llm_mentions/top_pages/live`) — aggregated mention metrics grouped by most frequently mentioned pages

### Platform Coverage (per official docs)

- **Google AI Overviews** — all locations listed in DataForSEO's location catalog
- **ChatGPT** — US only, model GPT-5 (per the November 2025 announcement)

This is a narrow coverage set. Do not pretend it represents "all LLMs."

### Data Retrieval Method

Live-only. No Standard (task-based) method available for LLM Mentions endpoints. Each request returns results immediately. Up to 2000 API calls per minute, max 30 concurrent.

### Activation Prerequisite

Per official DataForSEO documentation: LLM Mentions endpoints require a **$100 minimum monthly commitment**. This is not a separate fee — the amount stays in the account balance and can be spent on any DataForSEO API. But it must be topped up monthly to maintain access.

### Pricing Model

- $0.10 per API request (task setup)
- $0.001 per returned data row (item)
- Example: 5-item response = $0.105

### Known Response Fields (from official docs and examples, PROVISIONAL)

The Search Mentions endpoint appears to return per-mention items containing:

- `question` — the AI query/question text
- `answer` — the generated AI response text
- `sources[]` — array of cited source objects with `snippet`, `source_name`, `thumbnail`, `markdown`, `position`, `title`, `domain`, `url`, `publication_date`
- `search_results[]` — array of web search results the model retrieved (including non-cited)
- `ai_search_volume` — estimated search volume for the query in AI context
- `monthly_searches[]` — array of year/month/search_volume trend entries
- `platform` — which LLM platform (google, chat_gpt)
- `location_code` — geographic location code
- `language_code` — language code

**⚠️ PROVISIONAL:** These fields are derived from official documentation examples and public response samples. The exact field names, nesting, nullability, and edge cases MUST be verified against first live payload capture before schema decisions are finalized.

---

## V1 Lane Posture

### Observed Entity

A **project-scoped LLM mention target** — representing a keyword or domain being tracked for LLM mentions.

Likely model name: `LlmMentionTarget`

Fields (provisional):
- `id` — UUID primary key
- `projectId` — FK to Project
- `targetType` — "keyword" | "domain" (matching DataForSEO's target entity types)
- `targetValue` — the keyword string or domain string
- `platform` — "google" | "chat_gpt" (which LLM platform to observe)
- `locationCode` — DataForSEO location code (integer)
- `languageCode` — DataForSEO language code (string)
- `displayName` — optional human-readable label
- `isActive` — boolean governance flag
- `createdAt`, `updatedAt` — timestamps

**⚠️ PROVISIONAL:** Exact field set depends on first live payload inspection and what targeting parameters are actually required vs optional.

### Observed Observation

An **immutable point-in-time LLM mention observation** — one row per captured mention item from the Search Mentions endpoint.

Likely model name: `LlmMentionObservation`

Fields (provisional):
- `id` — UUID primary key
- `projectId` — FK to Project
- `llmMentionTargetId` — FK to LlmMentionTarget
- `captureRef` — capture batch identifier (replay gate key)
- `capturedAt` — when this observation was recorded
- `question` — the AI query text
- `answerDigest` — truncated/hashed answer for dedup (full answer in rawPayload)
- `platform` — "google" | "chat_gpt"
- `locationCode` — location code
- `languageCode` — language code
- `aiSearchVolume` — integer, nullable
- `rawPayload` — full JSON response item preserved verbatim

**Source citations within each observation** are stored in `rawPayload` at v1 — NOT promoted to separate rows.

**⚠️ PROVISIONAL:** Field names, types, and whether `answerDigest` is the right dedup strategy all depend on first live payload inspection. The answer text may be too large for a direct column, or the provider may already supply a stable identifier.

### Why Citations Stay in rawPayload at v1

Each mention item from DataForSEO contains a `sources[]` array of cited domains/pages and a `search_results[]` array of retrieved-but-not-cited results. Promoting these to separate junction tables at v1 would be:

1. Premature — we have not verified the actual shape, cardinality, or stability of these arrays
2. Complex — each mention can cite 10–30+ sources
3. Unnecessary — v1 read surfaces can extract citation data compute-on-read from rawPayload

Citation promotion to normalized tables is a valid future concern, but only after:
- Live payloads are inspected
- Cardinality and shape are confirmed stable
- A query pattern exists that cannot be served by compute-on-read

### Time Model

- Observations are immutable, timestamped at capture time
- No sliding window or retention policy at v1
- Replay gate: `captureRef` uniqueness per target prevents duplicate ingestion
- Monthly search volume trends are embedded in rawPayload, not promoted to a time-series table

### Promoted Fields vs Raw Preservation

**Promoted to columns (likely):** question, platform, locationCode, languageCode, aiSearchVolume, capturedAt, captureRef

**Preserved in rawPayload only (likely):** answer text, sources array, search_results array, monthly_searches array, all other provider-specific fields

**Rule:** When in doubt, keep it in rawPayload. Promote only what is needed for filtering, ordering, or dedup at the database level.

**⚠️ PROVISIONAL:** All promotion decisions must be revisited after first live payload inspection.

---

## What "Mention" vs "Citation" Means at v1

DataForSEO's terminology:

- **Mention** — a keyword, domain, or page appears anywhere in an LLM-generated response (question or answer text)
- **Citation / Source** — a specific URL/domain that the LLM explicitly cites as a source in its response (the `sources[]` array)

At v1, VEDA captures **mention observations** (the full question-answer-sources record from Search Mentions). Citations are a property of each observation, accessible via rawPayload extraction.

We do NOT create a separate "citation" entity or observation family at v1. Citations are a facet of mention observations, not an independent observation type.

---

## Route / Read-Surface Posture (Likely)

### Expected Route Family

v1 will follow write-floor-first, then bounded read surfaces.

**Ingest route (likely):**
```text
POST /api/llm-observatory/mentions/ingest
```

**Read surfaces (likely, after ingest floor is validated):**
```text
GET /api/llm-observatory/mentions/targets/:id/overview
GET /api/llm-observatory/mentions/targets/:id/mention-history
```

**⚠️ PROVISIONAL:** Route paths may be adjusted after first live payload capture reveals the natural query patterns.

### Query Parameters (likely)

- Standard project scoping (X-Project-Id / X-Project-Slug headers)
- `limit` — pagination for mention history
- `platform` — optional filter for overview surfaces

### Response Posture

- Read-only surfaces compute-on-read from stored observations
- No cross-project data disclosure
- Deterministic ordering (capturedAt DESC, id DESC)
- No hidden writes or EventLog entries from read routes

---

## Schema Posture (Likely)

**Two new tables** (provisional):
1. `LlmMentionTarget` — governance record for project-scoped mention tracking targets
2. `LlmMentionObservation` — immutable point-in-time mention observation rows

**No promoted citation tables at v1.**

**⚠️ PROVISIONAL:** Schema will not be created until after first live payload capture confirms field shapes.

---

## Source Honesty Rules

These are non-negotiable:

1. Do not pretend LLM Mentions data covers all LLMs — it currently covers Google AI Overviews (multi-region) and ChatGPT (US only)
2. Do not pretend AI search volume is actual traffic — it is a DataForSEO-calculated estimate
3. Do not pretend mentions are endorsements — LLMs mention things in negative, neutral, and positive contexts
4. Do not pretend citation source lists are exhaustive — they represent what the provider captured, not all sources an LLM considered
5. Do not invent sentiment, quality, or opportunity scores from raw mention data
6. Do not conflate "mentioned" with "recommended" or "ranked"
7. Do not pretend monthly_searches trend data is real-time — it is retrospective aggregate data
8. Do not overclaim platform coverage when new platforms are added — update docs explicitly

---

## Explicitly Out of Scope for v1

- AI visibility scoring or ranking
- Sentiment analysis
- Recommendation or strategy surfaces
- Prompt engineering workflow
- Model comparison benchmarking
- Cross-platform mention aggregation beyond what a single API call returns
- Real-time alerting or monitoring
- Citation graph construction
- Citation authority scoring
- Dashboard product behavior
- Schema empire (junction tables, citation tables, entity resolution tables)
- Cross-lane merges (LLM mentions + SERP data + Search Console data)
- Competitive intelligence surfaces beyond raw observation capture

---

## Deferred

- **Citation table promotion** — sources[] and search_results[] stay in rawPayload at v1
- **Aggregated Metrics endpoint integration** — deferred until Search Mentions floor is proven
- **Cross Aggregated Metrics endpoint integration** — deferred
- **Top Domains endpoint integration** — deferred
- **Top Pages endpoint integration** — deferred
- **Multi-platform aggregation surfaces** — deferred until at least two platforms are actively captured
- **Monthly search volume time-series** — embedded in rawPayload, not promoted
- **Sentiment extraction** — not a v1 concern
- **SIL layer number assignment** — assigned after implementation is validated, not before

---

## Placement

All docs for this lane belong under `docs/systems/veda/llm-observatory/`.

Implementation code will follow existing patterns:
- Normalizer: `src/lib/llm-observatory/normalize-llm-mentions.ts`
- Ingest route: `src/app/api/llm-observatory/mentions/ingest/route.ts`
- Read surfaces: `src/app/api/llm-observatory/mentions/targets/[id]/...`
- Hammer: `scripts/hammer/hammer-llm-mentions.ps1`

---

## Official Sources Used for This Judgment

| Source | URL | What it clarified |
|--------|-----|-------------------|
| LLM Mentions API Overview | https://docs.dataforseo.com/v3/ai_optimization-llm_mentions-overview/ | Five endpoints, Live-only method, rate limits, sandbox availability |
| Search Mentions endpoint docs | https://docs.dataforseo.com/v3/ai_optimization-llm_mentions-search-live/ | Request/response field structure, target array format, platform parameter |
| Aggregated Metrics endpoint docs | https://docs.dataforseo.com/v3/ai_optimization-llm_mentions-aggregated_metrics-live/ | Grouped metrics response shape, location/language/platform/domain breakdowns |
| Top Domains endpoint docs | https://docs.dataforseo.com/v3/ai_optimization-llm_mentions-top_domains-live/ | Domain-grouped mention metrics, links_scope parameter |
| DataForSEO LLM Mentions product page | https://dataforseo.com/apis/ai-optimization-api/llm-mentions-api | $100/month minimum commitment, pricing model, platform coverage |
| Introducing LLM Mentions API (announcement) | https://dataforseo.com/update/introducing-llm-mentions-api | Platform coverage (Google AI Overviews all locations, ChatGPT US only GPT-5), endpoint descriptions |
| DataForSEO blog: AI visibility guide | https://dataforseo.com/blog/ai-visibility-and-mentions-insights-with-dataforseo | Response field details (question, answer, sources, search_results, ai_search_volume, monthly_searches), use case patterns |
| Help Center: Define Targets in LLM Mentions | https://dataforseo.com/help-center/define-targets-and-analyze-data-in-llm-mentions-api | Target array structure, search_scope, match_type, platform selection |
| Help Center: AI Search Volume metric | https://dataforseo.com/help-center/how-the-ai-search-volume-metric-works-in-llm-mentions | Google platform uses Google Search Volume; ChatGPT uses People Also Ask algorithm |
| LLM Mentions pricing page | https://dataforseo.com/pricing/ai-optimization/llm-mentions | $0.10/request + $0.001/item, $100/month minimum |
