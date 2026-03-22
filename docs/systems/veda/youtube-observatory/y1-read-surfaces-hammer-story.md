# Y1 Read Surfaces — Hammer Story

## Purpose

This document defines the hammer test cases for YouTube Search Observatory Y1 read surfaces.

It is subordinate to:
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/youtube-observatory/validation-doctrine.md`
- `docs/systems/veda/youtube-observatory/y1-read-surfaces-judgment.md`

---

## Hammer Module

**File:** `scripts/hammer/hammer-youtube-read-surfaces.ps1`

**Registration:** Added to both parse-check and run sections of `scripts/api-hammer.ps1`.

**Routes under test:**
- `GET /api/seo/youtube/targets/:id/overview`
- `GET /api/seo/youtube/targets/:id/result-type-composition`
- `GET /api/seo/youtube/targets/:id/freshness-distribution`
- `GET /api/seo/youtube/targets/:id/channel-footprint`

**Why a separate module:** The Y1 write-floor hammer (`hammer-youtube-y1.ps1`) tests the ingest route. The read-surface hammer tests four distinct read routes with different contracts. Separate module keeps concern boundaries clean per hammer doctrine.

**Fixture strategy:** Seeds data via the existing Y1 ingest route using a synthetic payload with known channel IDs, rank positions, timestamps, and result types. All assertions are against predictable fixture data.

---

## Fixture Design

The fixture payload contains 5 items:
- 3 `youtube_video` items (channels A×2, B×1; ranks 1-3; timestamps at 6h, 3d, 15d ago)
- 1 `youtube_channel` item (channel C; rank 4)
- 1 `youtube_playlist` item (null channelId — radio/mix style; rank 5)

This fixture enables testing:
- Result-type composition: 3 distinct types
- Freshness: 3 items in 3 different buckets, 2 items with null publishedAt
- Channel footprint: 3 channels + 1 null-channel element
- Ordering: channel A has 2 appearances (highest), B and C have 1 each

---

## Test Cases

### Category 1: Overview (RS-O-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-O-01 | Shape correctness | 200, all required fields present, elementCount=5, surface meta correct |
| RS-O-02 | Result type counts | youtube_video=3 first, 3 distinct types total |
| RS-O-03 | Top channels ordered | chA first (count=2, bestRank=1), then chB, then chC |
| RS-O-04 | Freshness summary | videoItemCount=3, withPublishedAt=3, withoutPublishedAt=0, both date bounds present |

### Category 2: Result-Type Composition (RS-C-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-C-01 | Counts correct | snapshotCount=1, totalElements=5, 3 composition entries |
| RS-C-02 | Proportions sum | Sum of proportions ≈ 1.0 |
| RS-C-03 | snapshotLimit=0 rejected | 400 on out-of-bounds param |
| RS-C-04 | Non-integer rejected | 400 on `snapshotLimit=abc` |

### Category 3: Freshness Distribution (RS-F-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-F-01 | Structure correct | totalElements=5, withPublishedAt=3, withoutPublishedAt=2, 5 buckets |
| RS-F-02 | Bucket sum | Sum of bucket counts = withPublishedAt |
| RS-F-03 | Bucket order | Fixed: last24h, last7d, last30d, last90d, older |
| RS-F-04 | Expected distribution | last24h=1, last7d=1, last30d=1, last90d=0, older=0 |

### Category 4: Channel Footprint (RS-CH-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-CH-01 | Channel count | 3 channels, elementsWithChannel=4, elementsWithoutChannel=1 |
| RS-CH-02 | Ordering | chA first (count=2, bestRank=1, averageRank=1.5) |
| RS-CH-03 | Type mix | chA has typeMix=[{youtube_video, 2}] |
| RS-CH-04 | snapshotLimit respected | snapshotLimit=1 returns snapshotCount=1 |

### Category 5: Project Isolation (RS-ISO-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-ISO-01 | Cross-project overview | 404 non-disclosure |
| RS-ISO-02 | Cross-project composition | 404 non-disclosure |
| RS-ISO-03 | Cross-project freshness | 404 non-disclosure |
| RS-ISO-04 | Cross-project footprint | 404 non-disclosure |

### Category 6: Malformed Input (RS-M-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-M-01 | Invalid UUID | 400 |
| RS-M-02 | Nonexistent target | 404 |
| RS-M-03 | snapshotLimit > 20 | 400 |

### Category 7: Deterministic Ordering (RS-D-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-D-01 | Repeated overview | Identical response body |
| RS-D-02 | Repeated composition | Identical response body |
| RS-D-03 | Repeated footprint | Identical response body |

### Category 8: Read-Only Verification (RS-RO-*)

| ID | Name | Assertion |
|----|------|-----------|
| RS-RO-01 | All routes read-only | All 4 routes return 200, no state mutation |

---

## SKIP Policy

**Acceptable SKIPs:**
- Seed-dependent tests when ingest seeding fails
- Cross-project tests when other-project bootstrap fails

**Unacceptable SKIPs:**
- Malformed input tests must never SKIP
- Bucket order tests must never SKIP

---

## Total Test Count

28 test cases across 8 categories.
