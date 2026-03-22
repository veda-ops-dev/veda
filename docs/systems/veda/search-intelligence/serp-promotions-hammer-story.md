# SERP Promotions v1 — Hammer Story

## Purpose

This document defines the hammer test cases for the SERP Promotions v1 package before route code exists.

It is subordinate to:
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/search-intelligence/serp-promotions-judgment.md`

---

## Hammer Module

**File:** `scripts/hammer/hammer-serp-promotions.ps1`

**Registration:** Added to both parse-check and run sections of `scripts/api-hammer.ps1`.

**Route under test:**
- `GET /api/seo/keyword-targets/:id/serp-promotions`

**Fixture strategy:** Seeds data via the existing `POST /api/seo/serp-snapshots` route using synthetic payloads with known item types, domains, ranks, and structures. All assertions are against predictable fixture data. No DataForSEO provider dependency for core correctness testing.

---

## Fixture Design

The hammer requires at least three fixture snapshots to test history behavior:

### Fixture Snapshot A (most recent)

Items array containing:
- 1 `featured_snippet` item: domain `example-fs.com`, url `https://example-fs.com/guide`, rank 1, title "Example Guide"
- 1 `local_pack` item: rank 3 (no individual business details at v1)
- 2 `video` items: domain `www.youtube.com`, ranks 4–5, distinct URLs
- 8 `organic` items: ranks 6–13, including:
  - 2 items with domain `www.reddit.com` (ranks 6, 9)
  - 1 item with domain `stackoverflow.com` (rank 8)
  - 5 items with non-forum domains

This gives:
- Featured snippet: present, owner `example-fs.com`
- Video carousel: present, 2 occupants
- Forum presence: 3 forum results out of 8 organic results (share = 0.375)
- Local pack: present at rank 3

### Fixture Snapshot B (older)

Items array containing:
- 1 `featured_snippet` item: domain `different-owner.com`, rank 1
- 0 `local_pack` items
- 0 `video` items
- 6 `organic` items, including 1 `www.reddit.com`

This gives:
- Featured snippet: present, different owner from Snapshot A (ownership transition)
- Video carousel: absent
- Forum presence: 1 forum result out of 6 organic results
- Local pack: absent

### Fixture Snapshot C (oldest)

Items array containing:
- 0 `featured_snippet` items
- 0 `local_pack` items
- 0 `video` items
- 5 `organic` items, 0 forum domains

This gives:
- Featured snippet: absent
- Video carousel: absent
- Forum presence: absent
- Local pack: absent

---

## Test Cases

### Category 1: Featured Snippet (SP-FS-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-FS-01 | Present with owner | 200, `featuredSnippet.latestStatus === "present"`, owner domain is `example-fs.com`, owner URL is `https://example-fs.com/guide` |
| SP-FS-02 | History shows transitions | With `snapshotLimit=3`, history length = 3, snapshot A owner `example-fs.com`, snapshot B owner `different-owner.com`, snapshot C status `absent` |
| SP-FS-03 | Absent snapshot | Latest snapshot without FS returns `latestStatus: "absent"`, `latestOwner: null` |
| SP-FS-04 | Unknown owner | Fixture with `featured_snippet` item but no url/domain → `latestStatus: "present_unknown_owner"` |

### Category 2: Video Carousel (SP-VC-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-VC-01 | Present with occupants | 200, `videoCarousel.latestStatus === "present"`, `latestOccupantCount === 2` |
| SP-VC-02 | Occupant ordering | Occupants sorted by rank_absolute ASC |
| SP-VC-03 | Absent | Snapshot B has `videoCarousel.latestStatus === "absent"`, `latestOccupantCount === 0` |
| SP-VC-04 | Domain extraction | Both occupants have domain `www.youtube.com` |

### Category 3: Forum Presence (SP-FP-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-FP-01 | Reddit + SO detected | 200, `forumPresence.latestForumCount === 3`, domains include `www.reddit.com` and `stackoverflow.com` |
| SP-FP-02 | Forum share computed | `latestForumShare === 0.375` (3/8) |
| SP-FP-03 | Domain breakdown ordered | `www.reddit.com` count=2 first, `stackoverflow.com` count=1 second |
| SP-FP-04 | No forums | Snapshot C has `forumPresence.latestStatus === "absent"`, `latestForumCount === 0` |
| SP-FP-05 | History tracks share | With `snapshotLimit=3`, history shows declining forum presence from A → B → C |
| SP-FP-06 | Non-allowlist domain excluded | Organic result with domain `discourse.example.com` is NOT counted as forum |
| SP-FP-07 | Stackexchange subdomain matched | Organic result with domain `gaming.stackexchange.com` IS counted as forum |

### Category 4: Local Pack (SP-LP-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-LP-01 | Present with rank | 200, `localPack.latestStatus === "present"`, `latestRank === 3` |
| SP-LP-02 | Absent | Snapshot B has `localPack.latestStatus === "absent"`, `latestRank === null` |
| SP-LP-03 | History tracks presence | With `snapshotLimit=3`, history shows present/absent/absent pattern |

### Category 5: Project Isolation (SP-ISO-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-ISO-01 | Cross-project non-disclosure | Request with valid UUID from another project → 404, no data leak |
| SP-ISO-02 | Nonexistent target | Request with random UUID → 404 |

### Category 6: Query Parameter Validation (SP-QP-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-QP-01 | Invalid UUID | `id=not-a-uuid` → 400 |
| SP-QP-02 | snapshotLimit=0 | → 400 |
| SP-QP-03 | snapshotLimit=21 | → 400 |
| SP-QP-04 | snapshotLimit=abc | → 400 |
| SP-QP-05 | windowDays=0 | → 400 |
| SP-QP-06 | windowDays=366 | → 400 |
| SP-QP-07 | Valid snapshotLimit=5 | → 200, processes correctly |

### Category 7: Deterministic Ordering (SP-DO-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-DO-01 | Repeated request identical | Two identical requests return identical JSON bodies |
| SP-DO-02 | History ordering stable | History arrays in capturedAt DESC order, consistent across calls |

### Category 8: Read-Only Verification (SP-RO-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-RO-01 | No state mutation | Route is read-only; no EventLog entries created; snapshot count unchanged after request |

### Category 9: Edge Cases (SP-EC-*)

| ID | Name | Assertion |
|----|------|-----------|
| SP-EC-01 | Empty items array | Snapshot with `items: []` → all surfaces report `absent`, `parseWarning: false` |
| SP-EC-02 | Missing items field | Snapshot with rawPayload `{}` → all surfaces report `absent`, `parseWarning: true` |
| SP-EC-03 | No snapshots exist | KeywordTarget with zero snapshots → 200, all surfaces empty/absent, `snapshotCount: 0` |
| SP-EC-04 | snapshotLimit=1 default | Without snapshotLimit param, history arrays omitted or length 1 |
| SP-EC-05 | Forum share zero denominator | Snapshot with no organic results → `forumShare: null` |

---

## SKIP Policy

**Acceptable SKIPs:**
- Seed-dependent tests when snapshot seeding fails (fixture A/B/C creation)
- Cross-project tests when other-project bootstrap fails

**Unacceptable SKIPs:**
- Query parameter validation tests must never SKIP
- Parse warning edge case tests must never SKIP
- Read-only verification must never SKIP

---

## Total Test Count

35 test cases across 9 categories.

---

## Minimum v1 Hammer Floor

The following assertions constitute the minimum validation floor before this package can be considered done:

1. Featured snippet owner correctly extracted from fixture data
2. Featured snippet absence correctly detected
3. Video carousel occupant list correctly extracted and ordered
4. Forum domain matching works for reddit.com, stackoverflow.com
5. Forum domain matching correctly excludes non-allowlist domains
6. Stackexchange subdomain matching works
7. Forum share correctly computed
8. Local pack presence and rank correctly extracted
9. Cross-project non-disclosure returns 404
10. Invalid query parameters rejected with 400
11. Route is read-only (no state mutation)
12. Deterministic: repeated requests return identical results
13. Empty/missing items handled without crash
14. Parse warning correctly set for malformed payloads
