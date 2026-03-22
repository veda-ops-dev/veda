/**
 * serp-promotions.ts — Pure compute functions for SERP Promotions v1
 *
 * Grounded by:
 * - docs/systems/veda/search-intelligence/serp-promotions-judgment.md
 * - docs/systems/veda/search-intelligence/serp-promotions-hammer-story.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Deterministic ordering in all outputs.
 * - All inputs are structured data from route handlers.
 * - All outputs are JSON-serializable.
 */

// =============================================================================
// Input types
// =============================================================================

export interface PromotionSnapshotInput {
  id: string;
  capturedAt: string;
  rawPayload: unknown;
}

export interface SerpPromotionsInput {
  keywordTargetId: string;
  query: string;
  locale: string;
  device: string;
  snapshots: PromotionSnapshotInput[]; // capturedAt DESC, id DESC order
}

// =============================================================================
// Output types — Featured Snippet
// =============================================================================

export type FeaturedSnippetStatus = "present" | "absent" | "present_unknown_owner";

export interface FeaturedSnippetOwner {
  url: string | null;
  domain: string | null;
  title: string | null;
  rank: number | null;
}

export interface FeaturedSnippetExtraction {
  status: FeaturedSnippetStatus;
  owner: FeaturedSnippetOwner | null;
  parseWarning: boolean;
}

// =============================================================================
// Output types — Video Carousel
// =============================================================================

export type VideoCarouselStatus = "present" | "absent" | "present_no_identifiable_occupants";

export interface VideoOccupant {
  url: string | null;
  domain: string | null;
  title: string | null;
  rank: number | null;
}

export interface VideoCarouselExtraction {
  status: VideoCarouselStatus;
  occupants: VideoOccupant[];
  occupantCount: number;
  parseWarning: boolean;
}

// =============================================================================
// Output types — Forum Presence
// =============================================================================

export interface ForumResult {
  url: string;
  domain: string;
  rank: number | null;
  title: string | null;
}

export interface DomainCount {
  domain: string;
  count: number;
}

export interface ForumPresenceExtraction {
  status: "present" | "absent";
  forumResults: ForumResult[];
  forumCount: number;
  totalOrganicCount: number;
  forumShare: number | null;
  domainBreakdown: DomainCount[];
  parseWarning: boolean;
}

// =============================================================================
// Output types — Local Pack
// =============================================================================

export interface LocalPackExtraction {
  status: "present" | "absent";
  rank: number | null;
  parseWarning: boolean;
}

// =============================================================================
// Output types — Composite response
// =============================================================================

export interface FeaturedSnippetHistoryEntry {
  snapshotId: string;
  capturedAt: string;
  status: FeaturedSnippetStatus;
  owner: FeaturedSnippetOwner | null;
}

export interface ForumPresenceHistoryEntry {
  snapshotId: string;
  capturedAt: string;
  forumCount: number;
  totalOrganicCount: number;
  forumShare: number | null;
}

export interface LocalPackHistoryEntry {
  snapshotId: string;
  capturedAt: string;
  status: "present" | "absent";
  rank: number | null;
}

export interface SerpPromotionsResponse {
  keywordTargetId: string;
  query: string;
  locale: string;
  device: string;
  snapshotCount: number;

  featuredSnippet: {
    latestStatus: FeaturedSnippetStatus;
    latestOwner: FeaturedSnippetOwner | null;
    history: FeaturedSnippetHistoryEntry[];
  };

  videoCarousel: {
    latestStatus: VideoCarouselStatus;
    latestOccupants: VideoOccupant[];
    latestOccupantCount: number;
  };

  forumPresence: {
    latestStatus: "present" | "absent";
    latestForumCount: number;
    latestTotalOrganicCount: number;
    latestForumShare: number | null;
    latestDomainBreakdown: DomainCount[];
    history: ForumPresenceHistoryEntry[];
  };

  localPack: {
    latestStatus: "present" | "absent";
    latestRank: number | null;
    history: LocalPackHistoryEntry[];
  };

  parseWarning: boolean;
  meta: { surface: string };
}

// =============================================================================
// Internal payload helpers
// =============================================================================

function getItems(rawPayload: unknown): Record<string, unknown>[] | null {
  if (!rawPayload || typeof rawPayload !== "object" || Array.isArray(rawPayload)) {
    return null;
  }
  const p = rawPayload as Record<string, unknown>;
  if (!Array.isArray(p.items)) return null;
  return p.items.filter(
    (item): item is Record<string, unknown> =>
      item !== null && typeof item === "object" && !Array.isArray(item)
  );
}

function getStr(item: Record<string, unknown>, key: string): string | null {
  const v = item[key];
  return typeof v === "string" && v.length > 0 ? v : null;
}

function getNum(item: Record<string, unknown>, key: string): number | null {
  const v = item[key];
  return typeof v === "number" && isFinite(v) ? v : null;
}

function extractHostname(url: string): string | null {
  try {
    return new URL(url).hostname;
  } catch {
    return null;
  }
}

function resolveDomain(item: Record<string, unknown>): string | null {
  const domain = getStr(item, "domain");
  if (domain) return domain;
  const url = getStr(item, "url");
  if (url) return extractHostname(url);
  return null;
}

// =============================================================================
// Forum allowlist — explicit, not heuristic
// =============================================================================

const FORUM_EXACT_DOMAINS = new Set([
  "reddit.com",
  "www.reddit.com",
  "old.reddit.com",
  "quora.com",
  "www.quora.com",
  "stackexchange.com",
  "stackoverflow.com",
  "www.stackoverflow.com",
]);

function isForumDomain(domain: string): boolean {
  const lower = domain.toLowerCase();
  if (FORUM_EXACT_DOMAINS.has(lower)) return true;
  if (lower.endsWith(".stackexchange.com")) return true;
  return false;
}

// =============================================================================
// Extraction: Featured Snippet Owner
// =============================================================================

export function extractFeaturedSnippetOwner(
  rawPayload: unknown
): FeaturedSnippetExtraction {
  const items = getItems(rawPayload);
  if (items === null) {
    return { status: "absent", owner: null, parseWarning: true };
  }

  const fsItems = items.filter(
    (item) => getStr(item, "type") === "featured_snippet"
  );

  if (fsItems.length === 0) {
    return { status: "absent", owner: null, parseWarning: false };
  }

  // Take first by rank_absolute ASC (null last), then array position
  const sorted = [...fsItems].sort((a, b) => {
    const ra = getNum(a, "rank_absolute");
    const rb = getNum(b, "rank_absolute");
    if (ra === null && rb === null) return 0;
    if (ra === null) return 1;
    if (rb === null) return -1;
    return ra - rb;
  });

  const first = sorted[0];
  const url = getStr(first, "url");
  const domain = resolveDomain(first);
  const title = getStr(first, "title");
  const rank = getNum(first, "rank_absolute");

  // No url and no domain → present_unknown_owner
  if (!url && !domain) {
    return { status: "present_unknown_owner", owner: null, parseWarning: false };
  }

  return {
    status: "present",
    owner: { url, domain, title, rank },
    parseWarning: false,
  };
}

// =============================================================================
// Extraction: Video Carousel Occupants
// =============================================================================

export function extractVideoCarouselOccupants(
  rawPayload: unknown
): VideoCarouselExtraction {
  const items = getItems(rawPayload);
  if (items === null) {
    return { status: "absent", occupants: [], occupantCount: 0, parseWarning: true };
  }

  // Match items where type is "video" or starts with "video" (e.g. "video_box")
  const videoItems = items.filter((item) => {
    const type = getStr(item, "type");
    return type !== null && (type === "video" || type.startsWith("video"));
  });

  if (videoItems.length === 0) {
    return { status: "absent", occupants: [], occupantCount: 0, parseWarning: false };
  }

  const occupants: VideoOccupant[] = videoItems.map((item) => ({
    url: getStr(item, "url"),
    domain: resolveDomain(item),
    title: getStr(item, "title"),
    rank: getNum(item, "rank_absolute"),
  }));

  // Sort by rank_absolute ASC (null last), then url ASC
  occupants.sort((a, b) => {
    if (a.rank === null && b.rank === null) {
      return (a.url ?? "").localeCompare(b.url ?? "");
    }
    if (a.rank === null) return 1;
    if (b.rank === null) return -1;
    if (a.rank !== b.rank) return a.rank - b.rank;
    return (a.url ?? "").localeCompare(b.url ?? "");
  });

  // Check if any occupant has an identifiable url or domain
  const hasIdentifiable = occupants.some((o) => o.url !== null || o.domain !== null);

  if (!hasIdentifiable) {
    return {
      status: "present_no_identifiable_occupants",
      occupants,
      occupantCount: occupants.length,
      parseWarning: false,
    };
  }

  return {
    status: "present",
    occupants,
    occupantCount: occupants.length,
    parseWarning: false,
  };
}

// =============================================================================
// Extraction: Forum Presence
// =============================================================================

export function extractForumPresence(
  rawPayload: unknown
): ForumPresenceExtraction {
  const items = getItems(rawPayload);
  if (items === null) {
    return {
      status: "absent",
      forumResults: [],
      forumCount: 0,
      totalOrganicCount: 0,
      forumShare: null,
      domainBreakdown: [],
      parseWarning: true,
    };
  }

  // Get all organic items
  const organicItems = items.filter(
    (item) => getStr(item, "type") === "organic"
  );

  const totalOrganicCount = organicItems.length;

  // Filter for forum domains
  const forumResults: ForumResult[] = [];
  for (const item of organicItems) {
    const domain = resolveDomain(item);
    if (domain && isForumDomain(domain)) {
      forumResults.push({
        url: getStr(item, "url") ?? "",
        domain,
        rank: getNum(item, "rank_absolute"),
        title: getStr(item, "title"),
      });
    }
  }

  // Sort by rank ASC (null last), then url ASC
  forumResults.sort((a, b) => {
    if (a.rank === null && b.rank === null) return a.url.localeCompare(b.url);
    if (a.rank === null) return 1;
    if (b.rank === null) return -1;
    if (a.rank !== b.rank) return a.rank - b.rank;
    return a.url.localeCompare(b.url);
  });

  const forumCount = forumResults.length;
  const forumShare = totalOrganicCount > 0 ? forumCount / totalOrganicCount : null;

  // Domain breakdown: count per domain, sorted by count DESC then domain ASC
  const domainCounts = new Map<string, number>();
  for (const r of forumResults) {
    domainCounts.set(r.domain, (domainCounts.get(r.domain) ?? 0) + 1);
  }
  const domainBreakdown: DomainCount[] = Array.from(domainCounts.entries())
    .map(([domain, count]) => ({ domain, count }))
    .sort((a, b) => {
      if (a.count !== b.count) return b.count - a.count;
      return a.domain.localeCompare(b.domain);
    });

  return {
    status: forumCount > 0 ? "present" : "absent",
    forumResults,
    forumCount,
    totalOrganicCount,
    forumShare,
    domainBreakdown,
    parseWarning: false,
  };
}

// =============================================================================
// Extraction: Local Pack Presence
// =============================================================================

export function extractLocalPackPresence(
  rawPayload: unknown
): LocalPackExtraction {
  const items = getItems(rawPayload);
  if (items === null) {
    return { status: "absent", rank: null, parseWarning: true };
  }

  const lpItem = items.find(
    (item) => getStr(item, "type") === "local_pack"
  );

  if (!lpItem) {
    return { status: "absent", rank: null, parseWarning: false };
  }

  return {
    status: "present",
    rank: getNum(lpItem, "rank_absolute"),
    parseWarning: false,
  };
}

// =============================================================================
// Composite builder
// =============================================================================

export function buildSerpPromotions(
  input: SerpPromotionsInput
): SerpPromotionsResponse {
  const { keywordTargetId, query, locale, device, snapshots } = input;

  // Zero-snapshot case
  if (snapshots.length === 0) {
    return {
      keywordTargetId,
      query,
      locale,
      device,
      snapshotCount: 0,
      featuredSnippet: {
        latestStatus: "absent",
        latestOwner: null,
        history: [],
      },
      videoCarousel: {
        latestStatus: "absent",
        latestOccupants: [],
        latestOccupantCount: 0,
      },
      forumPresence: {
        latestStatus: "absent",
        latestForumCount: 0,
        latestTotalOrganicCount: 0,
        latestForumShare: null,
        latestDomainBreakdown: [],
        history: [],
      },
      localPack: {
        latestStatus: "absent",
        latestRank: null,
        history: [],
      },
      parseWarning: false,
      meta: { surface: "serp-promotions" },
    };
  }

  // Snapshots arrive in capturedAt DESC order (most recent first).
  // Latest snapshot is index 0.
  const latest = snapshots[0];

  // Extract per-snapshot for surfaces that support history
  const fsExtractions = snapshots.map((s) => ({
    snapshotId: s.id,
    capturedAt: s.capturedAt,
    ...extractFeaturedSnippetOwner(s.rawPayload),
  }));

  // Video carousel: latest only (history deferred at v1)
  const vcExtraction = extractVideoCarouselOccupants(latest.rawPayload);

  const fpExtractions = snapshots.map((s) => ({
    snapshotId: s.id,
    capturedAt: s.capturedAt,
    ...extractForumPresence(s.rawPayload),
  }));

  const lpExtractions = snapshots.map((s) => ({
    snapshotId: s.id,
    capturedAt: s.capturedAt,
    ...extractLocalPackPresence(s.rawPayload),
  }));

  // Aggregate parseWarning: true if the latest snapshot had any parse issue
  const anyParseWarning =
    fsExtractions[0].parseWarning ||
    vcExtraction.parseWarning ||
    fpExtractions[0].parseWarning ||
    lpExtractions[0].parseWarning;

  return {
    keywordTargetId,
    query,
    locale,
    device,
    snapshotCount: snapshots.length,

    featuredSnippet: {
      latestStatus: fsExtractions[0].status,
      latestOwner: fsExtractions[0].owner,
      history: fsExtractions.map((e) => ({
        snapshotId: e.snapshotId,
        capturedAt: e.capturedAt,
        status: e.status,
        owner: e.owner,
      })),
    },

    videoCarousel: {
      latestStatus: vcExtraction.status,
      latestOccupants: vcExtraction.occupants,
      latestOccupantCount: vcExtraction.occupantCount,
    },

    forumPresence: {
      latestStatus: fpExtractions[0].status,
      latestForumCount: fpExtractions[0].forumCount,
      latestTotalOrganicCount: fpExtractions[0].totalOrganicCount,
      latestForumShare: fpExtractions[0].forumShare,
      latestDomainBreakdown: fpExtractions[0].domainBreakdown,
      history: fpExtractions.map((e) => ({
        snapshotId: e.snapshotId,
        capturedAt: e.capturedAt,
        forumCount: e.forumCount,
        totalOrganicCount: e.totalOrganicCount,
        forumShare: e.forumShare,
      })),
    },

    localPack: {
      latestStatus: lpExtractions[0].status,
      latestRank: lpExtractions[0].rank,
      history: lpExtractions.map((e) => ({
        snapshotId: e.snapshotId,
        capturedAt: e.capturedAt,
        status: e.status,
        rank: e.rank,
      })),
    },

    parseWarning: anyParseWarning,
    meta: { surface: "serp-promotions" },
  };
}
