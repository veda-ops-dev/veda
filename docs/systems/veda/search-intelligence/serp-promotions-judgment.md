# SERP Promotions v1 — Judgment

## Purpose

This document pins the design decisions for the SERP Promotions v1 package.

It exists to answer:

```text
What additional signal can VEDA extract from existing SERP raw payloads
without schema expansion, new providers, or new ingestion lanes?
```

This is a judgment artifact. It is not route code. It is not a schema migration.

---

## Authority

Subordinate to, in order:

1. `docs/architecture/V_ECOSYSTEM.md`
2. `docs/SYSTEM-INVARIANTS.md`
3. `docs/VEDA_WAVE_2D_CLOSEOUT.md`
4. `docs/ROADMAP.md`
5. `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
6. `docs/architecture/architecture/veda/search-intelligence-layer.md`
7. `docs/architecture/architecture/api/api-contract-principles.md`
8. `docs/architecture/testing/hammer-doctrine.md`

If this document conflicts with any of the above, the higher-authority source wins and this doc must be updated.

---

## What This Package Is

Four bounded compute-on-read extraction surfaces over existing `SERPSnapshot.rawPayload` data.

Each surface derives structured ownership or presence information from the DataForSEO `items[]` array already stored in every snapshot. No new data is fetched. No new provider is called. No new tables are created.

---

## What This Package Is Not

- Not a new ingestion lane
- Not a schema expansion
- Not a provider expansion
- Not a SERP redesign
- Not a recommendation or scoring surface
- Not a dashboard or UI component
- Not a "feature domination center"
- Not cross-lane overlap work (YouTube, Search Console)
- Not a local SEO platform
- Not a generalized forum intelligence system

---

## Payload Truth Basis

All extraction in this package is grounded by the DataForSEO Google Organic Live Advanced response shape already stored in `SERPSnapshot.rawPayload`.

The relevant payload structure is:

```text
rawPayload (stored as Json)
  └── items[] (array of SERP result items)
       └── each item has:
           type:          string (e.g., "organic", "featured_snippet", "local_pack", "video", "people_also_ask")
           rank_absolute: number
           rank_group:    number
           url:           string (when applicable)
           domain:        string (when applicable)
           title:         string (when applicable)
           description:   string (when applicable)
           ... type-specific subfields
```

The existing codebase already extracts feature types from this structure via `extractFeatureSignals` in `src/lib/seo/serp-extraction.ts` and detects feature presence via `normalizeDataForSeoSerp` in `src/lib/integrations/dataforseo/normalize-serp.ts`.

This package extends extraction from "is this feature present?" to "who occupies this feature?" — using only fields already present in stored payloads.

---

## Surfaces

### 1. Featured Snippet Owner

**Question answered:** Does this snapshot contain a featured snippet, and if so, who owns it?

**Extraction logic:**

Find the first item in `items[]` where `type === "featured_snippet"`. If found:

- `owner.url` — the item's `url` field (string, nullable)
- `owner.domain` — the item's `domain` field (string, nullable); if absent, attempt `new URL(url).hostname` extraction
- `owner.title` — the item's `title` field (string, nullable)
- `owner.rank` — the item's `rank_absolute` field (number, nullable)

If no item with `type === "featured_snippet"` exists in `items[]`:

- `status: "absent"` — no featured snippet was observed

If a `featured_snippet` item exists but has no usable `url` or `domain`:

- `status: "present_unknown_owner"` — a featured snippet was observed but ownership could not be determined from the payload

**Owner identity:** Domain-level. The `domain` field is the primary owner identifier. URL provides additional specificity. No inference beyond what the payload provides.

**Honesty rules:**
- Do not invent an owner when the payload does not provide one
- Do not collapse multiple items with `type === "featured_snippet"` (unlikely, but if present, take the first by `rank_absolute` ASC, then array position)
- Do not infer entity or brand identity beyond the domain string
- A `null` domain with a valid URL triggers hostname extraction; a `null` domain with no URL triggers `present_unknown_owner`

**Scope:** Per-snapshot. Also suitable for bounded history via per-target multi-snapshot read.

---

### 2. Video Carousel Presence

**Question answered:** Does this snapshot contain video-type items, and if so, who occupies them?

**Extraction logic:**

Collect all items in `items[]` where `type` is `"video"` or `type` starts with `"video"` (e.g., `"video_box"`). For each:

- `url` — the item's `url` field
- `domain` — the item's `domain` field; if absent, attempt hostname extraction from `url`
- `title` — the item's `title` field
- `rank` — the item's `rank_absolute` field

The output is an array of occupants, preserving rank order.

**Why "presence" not "owner":** A video carousel typically contains multiple items. There is no single owner. The correct representation is a list of occupants.

**Owner identity:** Domain-level. The `domain` field is the primary occupant identifier. Note: DataForSEO does not expose YouTube channel IDs in Google Organic SERP results. The domain will typically be `www.youtube.com` for YouTube results. We can capture the URL, which for YouTube will contain the video ID — but we cannot promote this to channel-level ownership without inference beyond payload truth.

**Honesty rules:**
- Do not collapse multiple video occupants into one fake owner
- Do not infer YouTube channel identity from video URLs (that would be inference beyond payload truth)
- Do not claim a video surface is absent if no video items exist — report `status: "absent"` explicitly
- Report occupant count and domain distribution honestly
- If video items exist but all lack `url` and `domain`, report `status: "present_no_identifiable_occupants"`

**Scope:** Per-snapshot only at v1. Historical video carousel tracking is deferred.

---

### 3. Reddit / Forum Presence

**Question answered:** Is Reddit or another forum-style domain present in the organic results, and how much presence does it have?

**Extraction logic:**

Scan all items in `items[]` where `type === "organic"`. For each organic result, check whether the `domain` matches a bounded allowlist of known forum domains.

**v1 Forum Allowlist (explicit, not heuristic):**

```text
reddit.com
www.reddit.com
old.reddit.com
quora.com
www.quora.com
stackexchange.com   (and *.stackexchange.com subdomains)
stackoverflow.com
www.stackoverflow.com
```

The allowlist is intentionally small and exact at v1. It covers the forum domains that actually appear in Google organic SERPs with meaningful frequency. The allowlist does not attempt to classify all possible forum software or community sites.

**Matching rule:** Case-insensitive domain match. For `stackexchange.com`, match exact domain or any subdomain (domain ends with `.stackexchange.com`).

**Output per snapshot:**

- `forumResults[]` — array of matching organic results with `url`, `domain`, `rank`, `title`
- `forumCount` — count of matching organic results
- `totalOrganicCount` — count of all organic results in the snapshot
- `forumShare` — `forumCount / totalOrganicCount` as a decimal (0–1), null if totalOrganicCount is 0
- `domainBreakdown` — counts per matching domain, sorted by count desc then domain asc
- `status` — `"present"` if forumCount > 0, `"absent"` if forumCount === 0

**Honesty rules:**
- Do not broaden "forum" to mean everything with comments, reviews, or UGC
- Do not classify unknown domains as forums based on URL pattern heuristics
- Do not treat `.reddit.com` subdomains other than `www` and `old` as Reddit unless they match the `*.reddit.com` pattern (they are subreddit-routed, which is fine — `reddit.com` domain match covers them)
- Do not infer community engagement quality or sentiment
- A domain that looks forum-like but is not on the allowlist is not counted — report it as a regular organic result

**Allowlist expansion rule:** The allowlist may be expanded in future versions by adding domains to the static list. The expansion requires a doc update and hammer re-validation. No dynamic classification or heuristic promotion.

**Scope:** Per-snapshot. Also suitable for bounded history via per-target multi-snapshot read.

---

### 4. Local Pack Presence

**Question answered:** Does this snapshot contain a local pack?

**Extraction logic:**

Find any item in `items[]` where `type === "local_pack"`.

**Output per snapshot:**

- `status` — `"present"` or `"absent"`
- `rank` — the `rank_absolute` of the local pack item (number, nullable)

**Why presence-only:** Local pack items in DataForSEO Google Organic results contain limited structured data about individual business listings. The internal structure varies and often contains nested items with business names, ratings, and addresses. At v1, extracting and normalizing individual local business listings would require significant type-specific parsing with high variability risk. Presence-only is the honest bounded v1 surface.

**What "relevant" means:** Local pack presence is reported whenever the payload contains it. The read surface does not gate on query intent or geography. If the local pack is in the SERP, it is reported. If a consumer wants to filter by query intent, they can do so with existing keyword target metadata.

**Honesty rules:**
- Do not invent local pack content when the payload does not contain `type === "local_pack"` items
- Do not attempt to extract individual business listings at v1
- Do not infer whether the local pack is "relevant" to the query — just report its presence
- Do not create a local SEO analytics surface from this single presence flag

**Scope:** Per-snapshot. Also suitable for bounded history via per-target multi-snapshot read.

---

## Schema Posture

**No schema changes.**

All four surfaces are pure compute-on-read over `SERPSnapshot.rawPayload`.

- No new tables
- No new columns
- No new enums
- No new indexes
- No new migrations

**Justification for compute-on-read:**

The extraction logic for all four surfaces is:
1. Load snapshot row (already has `rawPayload`)
2. Parse `items[]` array from the JSON
3. Filter/map items by `type` field
4. Return structured result

This is cheap, deterministic, and stateless. The `items[]` array is already loaded for every existing read surface that touches `rawPayload`. There is no performance reason to promote extracted fields to columns at v1.

**When would promotion be justified?** If a future surface needs to query/filter snapshots by "has featured snippet owned by domain X" at the database level across thousands of snapshots, a promoted column might be justified. That is not the v1 use case. v1 is per-snapshot or bounded-recent-window extraction.

---

## Route / Read-Surface Posture

### Expected route family

The four surfaces should be exposed as keyword-target-scoped read routes, following the existing `GET /api/seo/keyword-targets/[id]/*` pattern.

### Expected route paths

```text
GET /api/seo/keyword-targets/:id/serp-promotions
```

A single composite route that returns all four surfaces in one response. This follows the precedent of `GET /api/seo/keyword-targets/:id/overview` which computes multiple diagnostic surfaces from the same snapshot data in a single request.

**Why one composite route, not four separate routes:**

1. All four surfaces extract from the same `rawPayload` — loading snapshots once is cheaper than four separate DB queries
2. The operator question is "what's happening on this SERP beyond organic ranks?" — not four separate questions
3. Follows the overview route pattern already established in the repo
4. Fewer routes to hammer, fewer routes to maintain

### Query parameters

- `snapshotLimit` — optional int, 1–20, default 1. Controls how many recent snapshots to extract from. When `snapshotLimit=1`, the response is latest-snapshot-only. When `snapshotLimit > 1`, the response includes bounded recent history per surface.
- `windowDays` — optional int, 1–365. If provided, only snapshots within the window are considered. Standard keyword-target route param.

### Response shape (expected, not final)

```text
{
  keywordTargetId: string,
  query: string,
  locale: string,
  device: string,
  snapshotCount: number,

  featuredSnippet: {
    latestStatus: "present" | "absent" | "present_unknown_owner",
    latestOwner: { url, domain, title, rank } | null,
    history: [{ snapshotId, capturedAt, status, owner }]  // when snapshotLimit > 1
  },

  videoCarousel: {
    latestStatus: "present" | "absent" | "present_no_identifiable_occupants",
    latestOccupants: [{ url, domain, title, rank }],
    latestOccupantCount: number
  },

  forumPresence: {
    latestStatus: "present" | "absent",
    latestForumCount: number,
    latestTotalOrganicCount: number,
    latestForumShare: number | null,
    latestDomainBreakdown: [{ domain, count }],
    history: [{ snapshotId, capturedAt, forumCount, totalOrganicCount, forumShare }]  // when snapshotLimit > 1
  },

  localPack: {
    latestStatus: "present" | "absent",
    latestRank: number | null,
    history: [{ snapshotId, capturedAt, status, rank }]  // when snapshotLimit > 1
  }
}
```

### Which surfaces support history

- **Featured snippet:** Yes. Owner can change over time. History shows ownership transitions.
- **Video carousel:** No at v1. Occupant list per snapshot is sufficient. Historical comparison of multi-item lists is complex and deferred.
- **Forum presence:** Yes. Forum share can change meaningfully over time.
- **Local pack:** Yes. Presence/absence and rank changes over time are meaningful.

### Deterministic ordering

- Video occupants: by `rank_absolute` ASC, then `url` ASC
- Forum results: by `rank` ASC, then `url` ASC
- Forum domain breakdown: by count DESC, then domain ASC
- History arrays: by `capturedAt` DESC, then `snapshotId` DESC (most recent first)
- Snapshots loaded from DB: `capturedAt` DESC, `id` DESC

---

## Boundedness

- Latest snapshot surfaces: exactly 1 snapshot
- History surfaces: bounded by `snapshotLimit` (max 20)
- No "return all snapshots" mode
- No cross-target aggregation
- No project-wide aggregation

---

## Source Honesty

- Do not invent an owner where the payload does not support one
- Do not collapse multiple carousel occupants into one fake owner
- Do not infer channel/entity/business identity beyond what payload fields provide
- Do not call a surface absent if it was simply not represented in the chosen bounded read — `absent` means the items array was searched and the type was not found
- Do not quietly broaden "forum" until it means everything with comments
- Report `parseWarning: true` when `rawPayload` does not have the expected `items[]` structure
- If the `items[]` array exists but is empty, that is a valid SERP observation (empty SERP), not a parse error

---

## Deferred

- Video carousel historical tracking
- Video carousel channel-level ownership (requires inference beyond payload truth)
- Local pack individual business listing extraction
- Forum allowlist expansion beyond v1 set
- Dynamic forum classification heuristics
- Cross-target aggregation ("which keywords have Reddit presence?")
- Project-wide SERP promotions dashboard
- MCP tool definitions
- VS Code extension integration
- SIL layer numbering (not assigned; will be assigned when implementation is validated)
- Cross-lane overlap (YouTube carousel items vs Google SERP video items)
- Scoring, recommendation, or opportunity surfaces

---

## Placement

All docs for this package belong under `docs/systems/veda/search-intelligence/`.

Implementation code will follow existing patterns:
- Pure library: `src/lib/seo/serp-promotions.ts`
- Route: `src/app/api/seo/keyword-targets/[id]/serp-promotions/route.ts`
- Hammer: `scripts/hammer/hammer-serp-promotions.ps1`
