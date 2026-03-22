# SERP Promotions v1 — Implementation Plan

## Purpose

This document tracks the bounded implementation sequence for the SERP Promotions v1 package.

It is subordinate to `docs/ROADMAP.md` as an optional bounded enhancement.
It is subordinate to `docs/systems/veda/search-intelligence/serp-promotions-judgment.md` which governs this package.

---

## Prerequisite

The SERP observation floor must be operational and hammer-validated. `SERPSnapshot` must contain `rawPayload` with DataForSEO `items[]` arrays.

**Status:** COMPLETE. SERP observation floor has been operational since reconstruction. Existing routes (`serp-snapshots`, `serp-snapshot`, `ingest/run`) and 24+ SIL layers validate this.

---

## Schema Posture

**No schema changes required.**

This package is entirely compute-on-read over existing `SERPSnapshot.rawPayload`. No new tables, columns, enums, indexes, or migrations.

---

## Sequence

### Step 1: Judgment acceptance
- **Artifact:** `serp-promotions-judgment.md`
- **Status:** COMPLETE
- **Gate:** Four bounded surfaces defined with extraction logic, honesty rules, route shape, and boundedness rules.

### Step 2: Hammer story acceptance
- **Artifact:** `serp-promotions-hammer-story.md`
- **Status:** COMPLETE
- **Gate:** 35 test cases defined across 9 categories before route code exists.

### Step 3: Pure library implementation
- **File:** `src/lib/seo/serp-promotions.ts`
- **Status:** COMPLETE
- **Gate:** Pure compute functions for all four surfaces. No I/O, no `Date.now()`, deterministic ordering. Typed inputs and outputs. Accepts snapshot `rawPayload` and returns structured extraction results.
- **Implemented functions:**
  - `extractFeaturedSnippetOwner(rawPayload: unknown): FeaturedSnippetExtraction`
  - `extractVideoCarouselOccupants(rawPayload: unknown): VideoCarouselExtraction`
  - `extractForumPresence(rawPayload: unknown): ForumPresenceExtraction`
  - `extractLocalPackPresence(rawPayload: unknown): LocalPackExtraction`
  - `buildSerpPromotions(input: SerpPromotionsInput): SerpPromotionsResponse` (composite)

### Step 4: Route implementation
- **File:** `src/app/api/seo/keyword-targets/[id]/serp-promotions/route.ts`
- **Status:** COMPLETE
- **Gate:** Thin GET handler. Resolves project scope, validates params, loads bounded snapshots, delegates to pure library, returns structured response. Read-only. No EventLog. No writes.

### Step 5: Hammer module
- **File:** `scripts/hammer/hammer-serp-promotions.ps1`
- **Status:** COMPLETE
- **Gate:** Registered in both parse-check and run sections of `scripts/api-hammer.ps1`. Seeds via `POST /api/seo/serp-snapshots` with synthetic fixture payloads. Tests all 35 cases.

### Step 6: Build / typecheck validation
- **Status:** COMPLETE
- **Gate:** `npm run build` passes clean. No type errors in new files.

### Step 7: Hammer validation
- **Status:** COMPLETE
- **Gate:** Full coordinator run passes. Zero regressions. All 35 new test cases PASS or justified SKIP.
- **Result:** 826 PASS / 0 FAIL / 8 SKIP (35 new SERP promotions tests all PASS, zero regressions from prior 791 baseline).

### Step 8: Doc truth-sync
- **Status:** COMPLETE
- **Gate:** Update:
  - `docs/DOCS-CLEANUP-TRACKER.md` — add SERP promotions section
  - `docs/DOCS-CLEANUP-GROUNDED-IDEAS-EXTRACTION.md` — add resolution summary
  - `docs/architecture/architecture/veda/search-intelligence-layer.md` — add registry entry if SIL number is assigned
  - This implementation plan — update step statuses

---

## Done Criteria

SERP Promotions v1 is done when:

1. ☑ Judgment doc accepted
2. ☑ Hammer story accepted
3. ☑ Pure library implemented
4. ☑ Route implemented
5. ☑ Hammer module implemented and registered
6. ☑ Build passes
7. ☑ Hammer passes (full coordinator, zero regressions) — 826 PASS / 0 FAIL / 8 SKIP
8. ☑ Docs updated

---

## Explicit Deferrals

These items are explicitly not in scope for v1:

- **Video carousel historical tracking** — multi-item list comparison across snapshots is complex; deferred
- **Video carousel channel-level ownership** — DataForSEO Google Organic does not expose YouTube channel IDs; deferred
- **Local pack business listing extraction** — nested local pack item structure varies; presence-only at v1
- **Forum allowlist expansion** — v1 set is reddit, quora, stackexchange, stackoverflow; expansion requires doc update + hammer re-validation
- **Dynamic forum classification** — no heuristic or ML classification at v1
- **Cross-target aggregation** — "which keywords have Reddit presence?" is a project-wide surface, not per-target
- **SIL layer number assignment** — assigned after implementation is validated, not before
- **MCP tool definitions** — after route is validated
- **VS Code extension integration** — after route is validated
- **Schema promotion** — no fields promoted to columns at v1; revisit only if query-by-owner becomes a validated need
- **Cross-lane overlap** — YouTube carousel vs Google SERP video items is a separate bounded concern

---

## Risk Notes

- **Payload structure assumptions:** The extraction logic assumes DataForSEO Google Organic Live Advanced response shape. If DataForSEO changes their `items[]` structure or type strings, extraction may need adjustment. Raw payloads are preserved, so historical data remains reinterpretable.
- **Forum allowlist staleness:** The v1 allowlist is intentionally conservative. If Google starts surfacing other forum-style domains (e.g., `discourse.org` communities), they will not be counted until the allowlist is expanded.
- **Featured snippet multi-item edge case:** The judgment handles the unlikely case of multiple `featured_snippet` items by taking the first by `rank_absolute`. If this proves to be a real pattern, the extraction may need refinement.

---

## Relationship to Existing Surfaces

This package does **not** conflict with or replace any existing SIL surface:

- **SIL-6 (SERP Time Series / `serp-history`)** — extracts organic results and AI overview status per snapshot. SERP Promotions extracts feature ownership. Different questions, same payload.
- **SIL-8 (Feature Transitions / `feature-transitions`)** — tracks which feature types appear/disappear between snapshots. SERP Promotions identifies who occupies those features. Complementary.
- **Feature Volatility (`feature-volatility`)** — measures how feature sets change over time. SERP Promotions identifies the occupants. Complementary.
- **`extractFeatureSignals`** — already detects presence of featured_snippet, local_pack, video, etc. SERP Promotions extends from "is it present?" to "who occupies it?"

The new pure library (`serp-promotions.ts`) may import shared helpers from `serp-extraction.ts` if useful, or may implement its own item iteration to keep concerns separate. That is an implementation decision, not an architectural one.
