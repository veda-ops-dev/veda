# LLM Citations / Mentions v1 — Hammer Story

## Purpose

This document defines the hammer test cases for the LLM Citations / Mentions v1 package before route code exists.

It is subordinate to:
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/llm-observatory/llm-citations-judgment.md`

---

## ⛔ ACTIVATION GATE

This hammer story is written ahead of implementation.

**Implementation is deferred** until DataForSEO LLM Mentions credits are enabled and first live payload capture has occurred.

The test cases below define what the hammer WILL validate once routes exist. They are designed to be fixture-seeded and provider-independent.

**Critical honesty:** Fixture-only hammer tests validate local contract behavior (shape, isolation, ordering, validation). They do NOT validate provider semantics (whether DataForSEO actually returns what their docs describe). Provider semantic validation requires live payload capture and is explicitly deferred.

---

## Hammer Module

**File:** `scripts/hammer/hammer-llm-mentions.ps1`

**Registration:** Will be added to both parse-check and run sections of `scripts/api-hammer.ps1` when implementation begins.

**Routes under test (provisional):**
- `POST /api/llm-observatory/mentions/ingest` — ingest route
- `GET /api/llm-observatory/mentions/targets/:id/overview` — target overview read surface
- `GET /api/llm-observatory/mentions/targets/:id/mention-history` — per-target mention history

**Fixture strategy:** Seeds data via the ingest route using synthetic payloads with known structure. All assertions are against predictable fixture data. No DataForSEO provider dependency for core correctness testing.

---

## Fixture Design (Provisional)

The hammer requires at least two fixture ingest batches plus an empty target to test basic behavior.

### Fixture Set A (primary capture)

A synthetic ingest payload simulating Search Mentions results for a keyword target. Contains:
- 3 mention observations for target keyword "example brand"
- Platform: "google"
- Each observation includes: question, answer snippet in rawPayload, sources array, ai_search_volume
- Distinct questions to enable dedup and ordering testing
- At least one observation with non-null sources (cited domains)
- At least one observation with empty sources array

### Fixture Set B (second capture, same target)

A later ingest batch for the same target. Contains:
- 2 mention observations, including 1 with the same question as Set A (to test replay/dedup behavior)
- Different captureRef from Set A

### Fixture Set C (empty target)

A target created via ingest with a single minimal observation, to test empty/minimal read surface behavior.

**⚠️ PROVISIONAL:** Exact fixture payloads will be finalized after first live payload capture reveals actual field shapes and required fields.

---

## Test Cases

### Category 1: Ingest Contract (IN-*)

| ID | Name | Assertion |
|----|------|-----------|
| IN-01 | Valid ingest 201 | Correctly structured payload → 201, returns targetId, observationCount, captureRef |
| IN-02 | Target created on first ingest | Target findable after first ingest, correct projectId |
| IN-03 | Replay gate | Re-submitting same captureRef → 200 with replaySkipped: true |
| IN-04 | Second capture same target | Different captureRef for same target → 201, same targetId returned |
| IN-05 | Missing required fields | Payload without target → 400 |
| IN-06 | Empty observations array | Payload with observations: [] → 400 or 201 with 0 count (TBD after schema) |
| IN-07 | Invalid JSON body | Non-JSON body → 400 |

### Category 2: Target Overview (OV-*)

| ID | Name | Assertion |
|----|------|-----------|
| OV-01 | Shape correctness | 200, response contains target metadata, observation count, latest capture info |
| OV-02 | Observation count accurate | Reflects total unique observations across all captures (after dedup if applicable) |
| OV-03 | Platform present | Response includes platform identifier from target |

### Category 3: Mention History (MH-*)

| ID | Name | Assertion |
|----|------|-----------|
| MH-01 | Shape correctness | 200, response contains target metadata, observations array, meta |
| MH-02 | Ordering newest first | Observations sorted by capturedAt DESC, id DESC |
| MH-03 | Limit respected | limit=1 returns exactly 1 observation |
| MH-04 | Empty URL history | Nonexistent target → 404 |
| MH-05 | RawPayload preserved | Each observation includes rawPayload with original provider data |

### Category 4: Project Isolation (ISO-*)

| ID | Name | Assertion |
|----|------|-----------|
| ISO-01 | Cross-project ingest isolation | Ingest with project A headers creates target visible only to project A |
| ISO-02 | Cross-project overview → 404 | Overview request with project B headers for project A target → 404 |
| ISO-03 | Cross-project history → 404 | History request with project B headers for project A target → 404 |

### Category 5: Malformed Input (MI-*)

| ID | Name | Assertion |
|----|------|-----------|
| MI-01 | Invalid UUID overview | id=not-a-uuid → 400 |
| MI-02 | Nonexistent target overview | Random valid UUID → 404 |
| MI-03 | Invalid UUID history | id=bad → 400 |
| MI-04 | History limit=0 | → 400 |
| MI-05 | History limit=abc | → 400 |
| MI-06 | Missing project context on ingest | No project header → 400 |

### Category 6: Deterministic Ordering (DO-*)

| ID | Name | Assertion |
|----|------|-----------|
| DO-01 | Repeated overview identical | Two identical requests return identical JSON |
| DO-02 | Repeated history identical | Two identical history requests return identical JSON |

### Category 7: Read-Only Verification (RO-*)

| ID | Name | Assertion |
|----|------|-----------|
| RO-01 | Read routes read-only | Overview and history routes return 200, no state mutation |

### Category 8: Empty/Minimal Data (ET-*)

| ID | Name | Assertion |
|----|------|-----------|
| ET-01 | Minimal target overview | Target with 1 observation returns valid overview |
| ET-02 | Empty history for valid target with no observations in window | Returns 200 with empty array |

### Category 9: Source Honesty (SH-*)

| ID | Name | Assertion |
|----|------|-----------|
| SH-01 | Meta scope present | Overview response includes meta.scope or equivalent honesty marker |
| SH-02 | Platform coverage honest | Response does not claim coverage beyond what was captured |

---

## SKIP Policy

**Acceptable SKIPs:**
- Seed-dependent tests when ingest seeding fails
- Cross-project tests when other-project bootstrap fails

**Unacceptable SKIPs:**
- Malformed input validation tests must never SKIP
- Read-only verification must never SKIP

---

## Total Test Count

31 test cases across 9 categories (provisional — count may change after first live payload capture clarifies fixture requirements).

---

## Minimum v1 Hammer Floor

The following assertions constitute the minimum validation floor:

1. Ingest creates target and observations correctly
2. Replay gate prevents duplicate captureRef processing
3. Overview returns correct observation count and target metadata
4. History returns observations in deterministic order
5. rawPayload preserved verbatim in each observation
6. Cross-project non-disclosure returns 404
7. Invalid query parameters rejected with 400
8. Read routes are read-only (no state mutation)
9. Deterministic: repeated requests return identical results
10. Empty/minimal data handled without crash

---

## What This Hammer Does NOT Prove

This hammer validates local contract behavior using synthetic fixtures. It does NOT prove:

1. DataForSEO actually returns the fields described in their documentation
2. The `sources[]` array has the expected structure in production payloads
3. `ai_search_volume` is a meaningful or stable metric
4. Platform coverage is accurate or complete
5. Rate limits or pricing match documented values
6. Data freshness or update frequency

These concerns require live provider integration testing, which is deferred until the activation gate is satisfied.
