# LLM Citations / Mentions v1 — Implementation Plan

## Purpose

This document tracks the bounded implementation sequence for the LLM Citations / Mentions v1 package.

It is subordinate to `docs/ROADMAP.md` as a deferred bounded enhancement.
It is subordinate to `docs/systems/veda/llm-observatory/llm-citations-judgment.md` which governs this lane.

---

## ⛔ ACTIVATION GATE — NON-NEGOTIABLE

**This plan is docs-only. Coding does not start until the activation gate is satisfied.**

### Precondition 1: DataForSEO LLM Mentions activation
- The VEDA DataForSEO account must have LLM Mentions endpoint access enabled
- This requires the $100/month minimum commitment to be active
- **Status:** NOT ENABLED

### Precondition 2: First live payload capture
- At least one successful call to `POST /v3/ai_optimization/llm_mentions/search/live` must be completed
- The raw response must be captured and inspected
- Field names, types, nullability, and nesting must be documented against the actual response
- **Status:** NOT COMPLETED

### Precondition 3: Judgment truth-sync
- After first live payload capture, `llm-citations-judgment.md` must be updated:
  - Confirm or revise field names and types
  - Confirm or revise promoted-field decisions
  - Confirm or revise schema posture
  - Confirm or revise observation model
  - Mark all PROVISIONAL warnings as CONFIRMED or REVISED
- **Status:** BLOCKED on Precondition 2

**Until all three preconditions are satisfied, no implementation steps below should be started.**

---

## Readiness Posture

```text
Current status: DOCS-ONLY / DEFERRED / ACTIVATION-GATED
```

---

## Schema Posture (Provisional)

**Two new tables** (pending live payload confirmation):
1. `LlmMentionTarget` — project-scoped governance record
2. `LlmMentionObservation` — immutable point-in-time observation rows with rawPayload

**No citation junction tables at v1.** Sources and search_results stay in rawPayload.

**⚠️ PROVISIONAL:** Schema will not be created until Preconditions 1–3 are satisfied.

---

## Sequence

### Step 0: Activation gate
- **Artifact:** DataForSEO account activation, first live payload capture
- **Status:** BLOCKED
- **Gate:** All three preconditions above must be satisfied before proceeding.

### Step 1: Judgment acceptance
- **Artifact:** `llm-citations-judgment.md`
- **Status:** COMPLETE (docs-only, with PROVISIONAL markers)
- **Gate:** Lane boundary defined. Observation model sketched. Source honesty rules established. Official web research completed and cited.
- **Post-activation gate:** Truth-sync required after first live payload capture.

### Step 2: Hammer story acceptance
- **Artifact:** `llm-citations-hammer-story.md`
- **Status:** COMPLETE (docs-only, with PROVISIONAL markers)
- **Gate:** 31 test cases defined across 9 categories. Fixture design sketched. Honesty about what fixtures do and do not prove.
- **Post-activation gate:** Fixture payloads must be finalized against actual provider response shape.

### Step 3: Truth-sync after first live payload
- **Artifact:** Updated `llm-citations-judgment.md`
- **Status:** BLOCKED on Precondition 2
- **Gate:** All PROVISIONAL markers in judgment doc resolved to CONFIRMED or REVISED. Schema field list finalized. Promoted-field decisions confirmed.

### Step 4: Schema implementation
- **Artifact:** Prisma schema additions (LlmMentionTarget, LlmMentionObservation)
- **Status:** NOT STARTED
- **Gate:** Migration runs clean. Tables created with correct indexes and constraints. Project-scoped unique constraints on target. CaptureRef replay gate constraint on observations.

### Step 5: Normalizer implementation
- **File:** `src/lib/llm-observatory/normalize-llm-mentions.ts`
- **Status:** NOT STARTED
- **Gate:** Pure function. Accepts raw provider response. Extracts promoted fields. Preserves rawPayload. Validates required fields. Returns structured observation array or throws on malformed input.

### Step 6: Ingest route implementation
- **File:** `src/app/api/llm-observatory/mentions/ingest/route.ts`
- **Status:** NOT STARTED
- **Gate:** POST handler. Resolves project strictly. Validates request body with Zod. Runs normalizer. Find-or-creates target. CaptureRef replay gate. Atomic transaction for observations + EventLog. Returns 201 with observation count.

### Step 7: Read surface implementation (overview + history)
- **Files:**
  - `src/app/api/llm-observatory/mentions/targets/[id]/overview/route.ts`
  - `src/app/api/llm-observatory/mentions/targets/[id]/mention-history/route.ts`
- **Status:** NOT STARTED
- **Gate:** GET handlers. Project-scoped. Read-only. Deterministic ordering. Compute-on-read from stored observations.

### Step 8: Hammer module implementation
- **File:** `scripts/hammer/hammer-llm-mentions.ps1`
- **Status:** NOT STARTED
- **Gate:** Registered in both parse-check and run sections of `scripts/api-hammer.ps1`. Seeds via ingest route with synthetic fixtures. Tests all 31 cases.

### Step 9: Build / typecheck validation
- **Status:** NOT STARTED
- **Gate:** `npm run build` passes clean. No type errors in new files.

### Step 10: Hammer validation
- **Status:** NOT STARTED
- **Gate:** Full coordinator run passes. Zero regressions. All new test cases PASS or justified SKIP.

### Step 11: Doc truth-sync
- **Status:** NOT STARTED
- **Gate:** Update:
  - `docs/DOCS-CLEANUP-TRACKER.md` — add LLM Observatory section
  - `docs/DOCS-CLEANUP-GROUNDED-IDEAS-EXTRACTION.md` — add resolution if applicable
  - `docs/ROADMAP.md` — update with completion status
  - `docs/architecture/architecture/veda/observatory-models.md` — add registry entry
  - This implementation plan — update step statuses

---

## Done Criteria

LLM Citations / Mentions v1 is done when:

1. ☐ Activation gate satisfied (credits enabled, first live payload captured)
2. ☑ Judgment doc accepted (docs-only, with provisional markers)
3. ☑ Hammer story accepted (docs-only, with provisional markers)
4. ☐ Judgment truth-synced after first live payload
5. ☐ Schema implemented
6. ☐ Normalizer implemented
7. ☐ Ingest route implemented
8. ☐ Read surfaces implemented
9. ☐ Hammer module implemented and registered
10. ☐ Build passes
11. ☐ Hammer passes (full coordinator, zero regressions)
12. ☐ Docs updated

---

## Explicit Deferrals

These items are explicitly not in scope for v1:

- **Citation table promotion** — sources[] and search_results[] stay in rawPayload; promote only after validated query pattern requires it
- **Aggregated Metrics endpoint** — deferred until Search Mentions ingest floor is proven
- **Cross Aggregated Metrics endpoint** — deferred
- **Top Domains endpoint** — deferred
- **Top Pages endpoint** — deferred
- **Multi-platform aggregation** — deferred until multiple platforms are actively captured
- **Monthly search volume time-series tables** — embedded in rawPayload, not promoted
- **Sentiment analysis** — not a v1 concern, likely never a VEDA concern
- **AI visibility scoring** — explicitly out of scope
- **Cross-lane integration** — no merges with SERP, Search Console, or GA4 data
- **SIL layer number** — assigned after implementation is validated
- **MCP tool definitions** — after routes are validated
- **Competitive intelligence surfaces** — not v1
- **Real-time alerting** — not v1

---

## Risk Notes

- **Provider payload shape uncertainty:** All schema decisions are provisional until first live payload capture. DataForSEO may change field names, add/remove fields, or restructure responses between their documented examples and actual production output.
- **Platform coverage changes:** DataForSEO has stated they plan to expand platform coverage. When new platforms are added, the observation model may need adjustment. This is expected and manageable if rawPayload is preserved.
- **Cost exposure:** The $100/month minimum commitment plus per-request costs mean this lane has ongoing operational cost. Monitor actual usage against budget.
- **Rate limits:** 2000 calls/minute, 30 concurrent. If VEDA eventually tracks many targets with frequent capture cycles, rate limiting could become a concern. Capture scheduling is deferred.
- **Data freshness:** DataForSEO's LLM Mentions database is built from their own crawling/collection, not real-time LLM API access. Data freshness and completeness are provider-dependent and not directly controllable.

---

## Relationship to Existing Surfaces

This lane does NOT conflict with or replace any existing VEDA surface:

- **SERP Promotions** — extracts feature ownership from Google SERPs. LLM Mentions observes brand/keyword presence in AI-generated responses. Different data source, different question.
- **Search Console** — observes Google's indexation and search performance signals. LLM Mentions observes LLM citation behavior. Complementary but independent.
- **YouTube Observatory** — observes YouTube video performance. LLM Mentions may show YouTube domains in citation sources, but this is incidental, not a cross-lane merge.

Future cross-lane analysis (e.g., "keywords where we rank in organic AND are cited in AI Overviews") is a valid future concern but explicitly deferred from v1.
