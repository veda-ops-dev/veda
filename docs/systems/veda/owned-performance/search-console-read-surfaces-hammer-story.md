# Search Console Read Surfaces v1 - Hammer Story

## Purpose

This document defines the hammer test cases for the Search Console performance read surfaces before route code exists.

It exists to answer:

```text
What must be proven by deterministic local validation before the Search Console
performance read layer is considered real?
```

This is a hammer-design artifact.
It is subordinate to the hammer doctrine and to the Search Console read-surfaces judgment.

---

## Authority and Inputs

Read this under:

- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/search-console-read-surfaces-judgment.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`
- `docs/systems/veda/owned-performance/search-console-implementation-plan.md`

---

## Validation Posture

These tests validate:

- contract shape
- project isolation
- deterministic ordering
- dedup correctness
- bounded window behavior
- aggregation honesty
- read-only behavior

They do not validate live Google semantics.
They validate repo implementation over fixture-seeded local data.

Fixtures should seed through the existing:

- `POST /api/owned-performance/search-console/ingest`

No live Search Console dependency.

---

## Planned Hammer Module

Expected module:

- `scripts/hammer/hammer-sc-read-surfaces.ps1`

It should be registered in both:

- parse-check targets in `scripts/api-hammer.ps1`
- run section in `scripts/api-hammer.ps1`

A separate module is preferred over extending the existing write-floor module because the concern is different.

---

## Fixture Shape

Minimum fixture family:

### Set A - primary property capture
A bounded set of page/day rows for one property target including:

- multiple pages
- at least two reporting dates
- varied clicks / impressions / ctr / position
- one page with stronger performance than others

### Set B - replay lineage capture
A second capture for at least one page/day pair with a later `capturedAt` and different metrics so dedup behavior can be proven.

### Set C - minimal target
A second property target with minimal data for empty / small-surface checks.

### Cross-project fixture
A second project must exist so isolation tests can prove 404 non-disclosure.

---

## Test Categories

### Category 1 - Property overview shape (PO-*)
Prove the overview route returns the expected sections.

Minimum:
- target metadata present
- summary block present
- topPages array present
- meta block present

### Category 2 - Property overview aggregation (PA-*)
Prove totals are computed from deduped rows, not raw duplicated rows.

Minimum:
- total clicks matches deduped expectation
- total impressions matches deduped expectation
- weighted CTR matches totalClicks / totalImpressions
- weighted average position matches impression-weighted expectation

### Category 3 - Top pages ordering (TP-*)
Prove `topPages` ordering is deterministic.

Minimum:
- clicks desc
- impressions desc tie-break
- page asc final tie-break
- pageLimit enforced

### Category 4 - Page history shape (PH-*)
Prove page history route returns the required structure.

Minimum:
- exact page echoed
- daily series present
- summary block present
- meta block present

### Category 5 - Page history ordering and dedup (PD-*)
Prove page history uses latest-capture dedup and stable ordering.

Minimum:
- one page/day row returned after dedup for replayed day
- later capture wins
- series ordered by reportingDate asc

### Category 6 - Malformed input (MI-*)
Prove invalid params fail deterministically.

Minimum:
- invalid UUID -> 400
- nonexistent target -> 404
- missing page param on history -> 400
- empty page param -> 400
- invalid `windowDays` -> 400
- invalid `pageLimit` -> 400

### Category 7 - Project isolation (ISO-*)
Prove cross-project reads do not disclose target existence.

Minimum:
- overview from other project -> 404
- page history from other project -> 404

### Category 8 - Read-only verification (RO-*)
Prove read routes do not mutate anything.

Minimum:
- both routes are GET only
- repeated reads over unchanged data return same payload
- no write side effects required for success

### Category 9 - Empty / minimal data (EM-*)
Prove bounded empty behavior is honest.

Minimum:
- minimal target overview succeeds with small counts
- page history for nonexistent page on valid target returns empty series, not 404

### Category 10 - Source honesty (SH-*)
Prove the route metadata and outputs do not overclaim.

Minimum:
- meta states bounded window applied
- meta states dedup applied
- no query/device/country language in response shape
- no invented position when impressions are zero

---

## Minimum v1 Floor

The package is hammer-valid when the module proves:

1. overview contract shape
2. overview aggregation correctness
3. topPages ordering
4. page history contract shape
5. latest-capture dedup
6. malformed input rejection
7. project isolation
8. read-only behavior
9. empty/minimal behavior
10. source honesty

---

## Standalone and Coordinator Posture

The preferred hammer module should be safe both:

- under `scripts/api-hammer.ps1`
- as a standalone module invocation

If bootstrap assumptions exist, they must be explicit rather than hidden.

---

## Final Hammer Judgment

The Search Console performance read package is real only when:

```text
fixture-seeded data
-> overview and history routes
-> dedup + honest aggregation proven
-> full coordinator passes with zero regressions
```

Anything less is still theory.


