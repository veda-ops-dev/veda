# GA4 Read Surfaces v1 — Hammer Story

## Purpose

This document defines the hammer test cases for the GA4 Owned-Performance Read Surfaces v1 package before route code exists.

It is subordinate to:
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/validation-doctrine.md`
- `docs/systems/veda/owned-performance/ga4-read-surfaces-judgment.md`

---

## Hammer Module

**File:** `scripts/hammer/hammer-ga4-read-surfaces.ps1`

**Registration:** Added to both parse-check and run sections of `scripts/api-hammer.ps1`.

**Routes under test:**
- `GET /api/owned-performance/ga4/targets/:id/overview`
- `GET /api/owned-performance/ga4/targets/:id/page-trend`
- `GET /api/owned-performance/ga4/targets/:id/attribution`

**Why a separate module:** The GA4 write-floor hammer (`hammer-ga4-owned-performance.ps1`) tests the ingest route. The read-surface hammer tests three distinct read routes with different contracts. Separate module keeps concern boundaries clean per hammer doctrine.

**Fixture strategy:** Seeds data via the existing `POST /api/owned-performance/ga4/ingest` route using synthetic payloads with known hostnames, page paths, dates, device categories, and attribution values. All assertions are against predictable fixture data. No live GA4 API dependency.

---

## Fixture Design

### Fixture Set A — Primary property target

**Target:** propertyId `999999`, canonicalHostName `www.example-ga4.com`

**Observations seeded via ingest (captureRef: `hammer-ga4-rs-a`):**

| hostName | pagePath | reportingDate | sessions | engagedSessions | activeUsers |
|----------|----------|---------------|----------|-----------------|-------------|
| www.example-ga4.com | / | 20260301 | 100 | 60 | 80 |
| www.example-ga4.com | /about | 20260301 | 40 | 25 | 30 |
| www.example-ga4.com | /contact | 20260301 | 10 | 5 | 8 |
| www.example-ga4.com | / | 20260302 | 120 | 75 | 90 |
| www.example-ga4.com | /about | 20260302 | 35 | 20 | 28 |
| localhost | / | 20260301 | 5 | 3 | 4 |
| localhost | /about | 20260301 | 2 | 1 | 2 |

This gives:
- 5 production observations (canonical host), 2 localhost observations
- `/` is the top page (220 sessions across 2 days for production)
- Two distinct hostnames for hostname inventory test
- Two reporting dates for page trend test

**Breakdown rows seeded with the observations:**

Device breakdowns (linked to the base observations for `www.example-ga4.com`):

| baseIndex (logical) | breakdownKind | deviceCategory | sessions | engagedSessions | activeUsers |
|---------------------|---------------|----------------|----------|-----------------|-------------|
| / 20260301 | device_category | desktop | 60 | 35 | 45 |
| / 20260301 | device_category | mobile | 35 | 22 | 30 |
| / 20260301 | device_category | tablet | 5 | 3 | 5 |
| /about 20260301 | device_category | desktop | 25 | 15 | 18 |
| /about 20260301 | device_category | mobile | 15 | 10 | 12 |

Attribution breakdowns (linked to the base observations for `www.example-ga4.com`):

| baseIndex (logical) | breakdownKind | source | medium | campaign | sessions | engagedSessions | activeUsers |
|---------------------|---------------|--------|--------|----------|----------|-----------------|-------------|
| / 20260301 | manual_session_attribution | google | organic | (not set) | 70 | 45 | 55 |
| / 20260301 | manual_session_attribution | (not set) | (not set) | (not set) | 30 | 15 | 25 |
| /about 20260301 | manual_session_attribution | google | organic | (not set) | 30 | 18 | 22 |
| /about 20260301 | manual_session_attribution | (not set) | (not set) | (not set) | 10 | 7 | 8 |

### Fixture Set B — Replay lineage test

**Same target as Set A.**

Ingest the same `(hostName=www.example-ga4.com, pagePath=/, reportingDate=20260301)` under a different captureRef `hammer-ga4-rs-b`, with different session numbers (sessions=110 instead of 100).

This creates a second lineage row for the same page-date. The read surfaces must dedup to the most recently captured row (Set B's row, which has the later `capturedAt`).

### Fixture Set C — Empty target

**Target:** propertyId `888888`, canonicalHostName `www.empty-ga4.com`

No observations seeded. Tests empty-data behavior.

---

## Test Cases

### Category 1: Overview — Shape and Aggregation (OV-*)

| ID | Name | Assertion |
|----|------|-----------|
| OV-01 | Shape correctness | 200, all required sections present: summary, topPages, hostnameInventory, deviceSummary |
| OV-02 | Summary totals correct | Total sessions across deduped window matches expected sum (after replay dedup) |
| OV-03 | Date range correct | Earliest reportingDate = 20260301, latest = 20260302 |
| OV-04 | Top pages ordered | `/` first (highest sessions), then `/about`, then `/contact`. Sessions DESC, pagePath ASC |
| OV-05 | Page detail correct | `/` shows sessions = 220 (100+120 after dedup uses Set B's 110 for 20260301 → 110+120=230... wait, dedup applies per page-date; Set B replaces Set A for `/ 20260301`, so `/` total = 110+120=230) |
| OV-06 | pageLimit respected | `pageLimit=2` returns exactly 2 top pages |
| OV-07 | windowDays default | Without windowDays param, default 30-day window applies |

### Category 2: Overview — Hostname Inventory (OV-H-*)

| ID | Name | Assertion |
|----|------|-----------|
| OV-H-01 | Two hostnames present | hostnameInventory has 2 entries |
| OV-H-02 | Canonical flagged | `www.example-ga4.com` has `isCanonical: true` |
| OV-H-03 | Non-canonical flagged | `localhost` has `isCanonical: false` |
| OV-H-04 | Hostname ordering | `www.example-ga4.com` first (higher sessions), then `localhost` |
| OV-H-05 | Session totals per host | Production sessions match deduped sum; localhost sessions = 7 |

### Category 3: Overview — Device Summary (OV-D-*)

| ID | Name | Assertion |
|----|------|-----------|
| OV-D-01 | Device categories present | desktop, mobile, tablet all appear |
| OV-D-02 | Device ordering | desktop first (highest sessions), then mobile, then tablet |
| OV-D-03 | Device totals correct | desktop sessions = 85 (60+25), mobile = 50 (35+15), tablet = 5 |

### Category 4: Page Trend (PT-*)

| ID | Name | Assertion |
|----|------|-----------|
| PT-01 | Shape correctness | 200, target metadata, page identity, series array, summary |
| PT-02 | Series chronological | Series ordered by reportingDate ASC |
| PT-03 | Correct day count | dayCount = 2 for `/` on production host |
| PT-04 | Dedup applied | After Set B replay, 20260301 shows sessions=110 (Set B value), not 100 (Set A value) |
| PT-05 | isCanonicalHost correct | `www.example-ga4.com` → `isCanonicalHost: true` |
| PT-06 | Localhost page trend | hostName=localhost, pagePath=/ returns 1 day with sessions=5 |
| PT-07 | Empty page | Valid target, hostName=www.example-ga4.com, pagePath=/nonexistent → 200, empty series, zero totals |
| PT-08 | Missing hostName rejected | Request without hostName → 400 |
| PT-09 | Missing pagePath rejected | Request without pagePath → 400 |

### Category 5: Attribution Summary (AT-*)

| ID | Name | Assertion |
|----|------|-----------|
| AT-01 | Shape correctness | 200, target metadata, attributionEntries, totals, notSet fields |
| AT-02 | Attribution entries ordered | `google / organic` first (highest sessions), then `(not set) / (not set)` |
| AT-03 | notSetSessionFraction correct | (not set) sessions = 40 out of total 140 → fraction ≈ 0.286 |
| AT-04 | notSetCount correct | Exactly 1 distinct fully-`(not set)` entry |
| AT-05 | hostName filter works | With `hostName=localhost` → empty attribution (no attribution breakdowns for localhost fixtures) |
| AT-06 | observationsWithoutAttribution correct | Count of base observations that have no manual_session_attribution breakdowns |

### Category 6: Replay Lineage Dedup (RLD-*)

| ID | Name | Assertion |
|----|------|-----------|
| RLD-01 | Overview uses latest captureRef | After Set B ingested, overview total for `/ 20260301` uses 110 not 100 |
| RLD-02 | Page trend uses latest captureRef | Page trend for `/` on 20260301 shows sessions=110 |
| RLD-03 | Attribution uses latest captureRef | Attribution aggregation reflects breakdowns from the deduped base set |

### Category 7: Project Isolation (ISO-*)

| ID | Name | Assertion |
|----|------|-----------|
| ISO-01 | Cross-project overview | Valid UUID from another project → 404, no data leak |
| ISO-02 | Cross-project page trend | Valid UUID from another project → 404 |
| ISO-03 | Cross-project attribution | Valid UUID from another project → 404 |

### Category 8: Malformed Input (MI-*)

| ID | Name | Assertion |
|----|------|-----------|
| MI-01 | Invalid UUID | `id=not-a-uuid` → 400 |
| MI-02 | Nonexistent target | Random valid UUID → 404 |
| MI-03 | windowDays=0 | → 400 |
| MI-04 | windowDays=91 | → 400 |
| MI-05 | windowDays=abc | → 400 |
| MI-06 | pageLimit=0 (overview) | → 400 |
| MI-07 | pageLimit=51 (overview) | → 400 |

### Category 9: Deterministic Ordering (DO-*)

| ID | Name | Assertion |
|----|------|-----------|
| DO-01 | Repeated overview identical | Two identical requests return identical JSON bodies |
| DO-02 | Repeated page trend identical | Two identical requests return identical JSON bodies |
| DO-03 | Repeated attribution identical | Two identical requests return identical JSON bodies |

### Category 10: Read-Only Verification (RO-*)

| ID | Name | Assertion |
|----|------|-----------|
| RO-01 | All routes read-only | All 3 routes return 200, no state mutation, no EventLog entries created |

### Category 11: Empty Target (ET-*)

| ID | Name | Assertion |
|----|------|-----------|
| ET-01 | Empty overview | Valid target with zero observations → 200, zero totals, empty arrays |
| ET-02 | Empty page trend | Valid target with zero observations → 200, empty series |
| ET-03 | Empty attribution | Valid target with zero observations → 200, empty entries, zero totals |

---

## SKIP Policy

**Acceptable SKIPs:**
- Seed-dependent tests when ingest seeding fails (controlled by `$seedSkipped` gate)
- Cross-project tests when other-project bootstrap fails

**Unacceptable SKIPs:**
- Malformed input tests must never SKIP
- Deterministic ordering tests must never SKIP
- Read-only verification must never SKIP

---

## Total Test Count

45 test cases across 11 categories.

---

## Minimum v1 Hammer Floor

Before this package is considered done, the following minimum assertions must pass:

1. Overview returns correct shape with all four sections
2. Top pages ordered by sessions DESC with correct totals
3. Hostname inventory shows both production and localhost with correct isCanonical flags
4. Device summary aggregates correctly from breakdown rows
5. Page trend shows chronological daily series with correct dedup
6. Attribution summary correctly aggregates manual_session_attribution breakdowns
7. `(not set)` fraction is computed and exposed honestly
8. Replay lineage dedup produces correct numbers (latest captureRef wins)
9. Cross-project requests return 404 non-disclosure
10. Invalid parameters rejected with 400
11. All routes are read-only (no state mutation)
12. Deterministic: repeated requests return identical results
13. Empty target handled with 200 and zero totals
14. hostName and pagePath required for page-trend route
