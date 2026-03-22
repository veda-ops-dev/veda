/**
 * yt-read-surfaces.ts — Pure compute functions for YouTube read surfaces
 *
 * Grounded by:
 * - docs/systems/veda/youtube-observatory/y1-read-surfaces-judgment.md
 * - docs/systems/veda/youtube-observatory/y1-schema-judgment.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Deterministic ordering in all outputs.
 * - All inputs are structured data from route handlers.
 * - All outputs are JSON-serializable.
 */

// =============================================================================
// Shared input types
// =============================================================================

export interface YtTargetMeta {
  id: string;
  query: string;
  locale: string;
  device: string;
  locationCode: string;
  createdAt: string;
}

export interface YtSnapshotMeta {
  id: string;
  capturedAt: string;
  validAt: string | null;
  itemsCount: number;
  source: string;
  itemTypes: string[];
}

export interface YtElementRow {
  elementType: string;
  rankAbsolute: number;
  channelId: string | null;
  videoId: string | null;
  observedPublishedAt: string | null;
  snapshotId: string;
}

// =============================================================================
// Constants
// =============================================================================

const VIDEO_TYPES = new Set(["youtube_video", "youtube_video_paid"]);
const DAY_MS = 86_400_000;

// =============================================================================
// 1. Target Overview
// =============================================================================

export interface YtOverviewInput {
  target: YtTargetMeta;
  recentSnapshotCount: number;
  latestSnapshot: YtSnapshotMeta | null;
  latestElements: YtElementRow[];
}

interface ResultTypeCount {
  elementType: string;
  count: number;
}

interface TopChannel {
  channelId: string;
  count: number;
  bestRank: number;
}

interface OverviewFreshnessSummary {
  videoItemCount: number;
  withPublishedAt: number;
  withoutPublishedAt: number;
  newestObservedPublishedAt: string | null;
  oldestObservedPublishedAt: string | null;
}

export interface YtOverviewOutput {
  target: YtTargetMeta;
  latestSnapshot: YtSnapshotMeta | null;
  recentSnapshotCount: number;
  latestElementCount: number;
  resultTypeCounts: ResultTypeCount[];
  topChannels: TopChannel[];
  freshnessSummary: OverviewFreshnessSummary | null;
  meta: { surface: string; basedOnLatestSnapshot: boolean };
}

export function computeYtOverview(input: YtOverviewInput): YtOverviewOutput {
  const { target, recentSnapshotCount, latestSnapshot, latestElements } = input;

  if (!latestSnapshot) {
    return {
      target,
      latestSnapshot: null,
      recentSnapshotCount: 0,
      latestElementCount: 0,
      resultTypeCounts: [],
      topChannels: [],
      freshnessSummary: null,
      meta: { surface: "yt-target-overview", basedOnLatestSnapshot: true },
    };
  }

  // Result type counts — ordered by count desc, elementType asc
  const typeCounts = new Map<string, number>();
  for (const el of latestElements) {
    typeCounts.set(el.elementType, (typeCounts.get(el.elementType) ?? 0) + 1);
  }
  const resultTypeCounts: ResultTypeCount[] = [...typeCounts.entries()]
    .map(([elementType, count]) => ({ elementType, count }))
    .sort((a, b) => b.count - a.count || a.elementType.localeCompare(b.elementType));

  // Top channels — ordered by count desc, bestRank asc, channelId asc
  const channelAgg = new Map<string, { count: number; bestRank: number }>();
  for (const el of latestElements) {
    if (!el.channelId) continue;
    const existing = channelAgg.get(el.channelId);
    if (existing) {
      existing.count++;
      if (el.rankAbsolute < existing.bestRank) existing.bestRank = el.rankAbsolute;
    } else {
      channelAgg.set(el.channelId, { count: 1, bestRank: el.rankAbsolute });
    }
  }
  const topChannels: TopChannel[] = [...channelAgg.entries()]
    .map(([channelId, { count, bestRank }]) => ({ channelId, count, bestRank }))
    .sort(
      (a, b) =>
        b.count - a.count || a.bestRank - b.bestRank || a.channelId.localeCompare(b.channelId)
    )
    .slice(0, 10);

  // Freshness summary — video-like items only
  const videoElements = latestElements.filter((el) => VIDEO_TYPES.has(el.elementType));
  let freshnessSummary: OverviewFreshnessSummary | null = null;
  if (videoElements.length > 0) {
    const withPub = videoElements.filter((el) => el.observedPublishedAt !== null);
    let newest: string | null = null;
    let oldest: string | null = null;
    for (const el of withPub) {
      const pub = el.observedPublishedAt!;
      if (!newest || pub > newest) newest = pub;
      if (!oldest || pub < oldest) oldest = pub;
    }
    freshnessSummary = {
      videoItemCount: videoElements.length,
      withPublishedAt: withPub.length,
      withoutPublishedAt: videoElements.length - withPub.length,
      newestObservedPublishedAt: newest,
      oldestObservedPublishedAt: oldest,
    };
  }

  return {
    target,
    latestSnapshot,
    recentSnapshotCount,
    latestElementCount: latestElements.length,
    resultTypeCounts,
    topChannels,
    freshnessSummary,
    meta: { surface: "yt-target-overview", basedOnLatestSnapshot: true },
  };
}

// =============================================================================
// 2. Result-Type Composition
// =============================================================================

export interface YtResultTypeInput {
  snapshotCount: number;
  snapshotLimit: number;
  elements: YtElementRow[];
}

interface ResultTypeCompositionEntry {
  elementType: string;
  count: number;
  proportion: number;
  percentage: number;
}

export interface YtResultTypeOutput {
  snapshotCount: number;
  snapshotLimit: number;
  totalElements: number;
  composition: ResultTypeCompositionEntry[];
  meta: { surface: string };
}

export function computeResultTypeComposition(
  input: YtResultTypeInput
): YtResultTypeOutput {
  const { snapshotCount, snapshotLimit, elements } = input;
  const total = elements.length;

  if (total === 0) {
    return {
      snapshotCount,
      snapshotLimit,
      totalElements: 0,
      composition: [],
      meta: { surface: "yt-result-type-composition" },
    };
  }

  const counts = new Map<string, number>();
  for (const el of elements) {
    counts.set(el.elementType, (counts.get(el.elementType) ?? 0) + 1);
  }

  // Ordered by count desc, elementType asc
  const composition: ResultTypeCompositionEntry[] = [...counts.entries()]
    .map(([elementType, count]) => ({
      elementType,
      count,
      proportion: Math.round((count / total) * 10000) / 10000,
      percentage: Math.round((count / total) * 10000) / 100,
    }))
    .sort((a, b) => b.count - a.count || a.elementType.localeCompare(b.elementType));

  return {
    snapshotCount,
    snapshotLimit,
    totalElements: total,
    composition,
    meta: { surface: "yt-result-type-composition" },
  };
}

// =============================================================================
// 3. Freshness Distribution
// =============================================================================

export type FreshnessBucket = "last24h" | "last7d" | "last30d" | "last90d" | "older";

const BUCKET_ORDER: FreshnessBucket[] = [
  "last24h",
  "last7d",
  "last30d",
  "last90d",
  "older",
];

export interface YtFreshnessInput {
  snapshotId: string;
  snapshotCapturedAt: string;
  elements: Array<{
    elementType: string;
    observedPublishedAt: string | null;
  }>;
}

interface FreshnessBucketEntry {
  bucket: FreshnessBucket;
  count: number;
  proportion: number;
}

export interface YtFreshnessOutput {
  snapshotId: string;
  snapshotCapturedAt: string;
  totalElements: number;
  withPublishedAt: number;
  withoutPublishedAt: number;
  buckets: FreshnessBucketEntry[];
  meta: { surface: string; basedOnLatestSnapshot: boolean; bucketBasis: string };
}

function classifyFreshnessBucket(
  capturedAtMs: number,
  observedPublishedAtMs: number
): FreshnessBucket {
  const ageMs = capturedAtMs - observedPublishedAtMs;
  if (ageMs < DAY_MS) return "last24h";
  if (ageMs < 7 * DAY_MS) return "last7d";
  if (ageMs < 30 * DAY_MS) return "last30d";
  if (ageMs < 90 * DAY_MS) return "last90d";
  return "older";
}

export function computeFreshnessDistribution(
  input: YtFreshnessInput
): YtFreshnessOutput {
  const { snapshotId, snapshotCapturedAt, elements } = input;
  const capturedAtMs = new Date(snapshotCapturedAt).getTime();
  const total = elements.length;

  const withPub = elements.filter((el) => el.observedPublishedAt !== null);
  const withoutPub = total - withPub.length;

  if (withPub.length === 0) {
    return {
      snapshotId,
      snapshotCapturedAt,
      totalElements: total,
      withPublishedAt: 0,
      withoutPublishedAt: withoutPub,
      buckets: BUCKET_ORDER.map((bucket) => ({ bucket, count: 0, proportion: 0 })),
      meta: {
        surface: "yt-freshness-distribution",
        basedOnLatestSnapshot: true,
        bucketBasis: "age relative to snapshot capturedAt",
      },
    };
  }

  // Count per bucket
  const bucketCounts = new Map<FreshnessBucket, number>();
  for (const b of BUCKET_ORDER) bucketCounts.set(b, 0);

  for (const el of withPub) {
    const pubMs = new Date(el.observedPublishedAt!).getTime();
    const bucket = classifyFreshnessBucket(capturedAtMs, pubMs);
    bucketCounts.set(bucket, (bucketCounts.get(bucket) ?? 0) + 1);
  }

  // Fixed order, proportions relative to withPublishedAt count
  const buckets: FreshnessBucketEntry[] = BUCKET_ORDER.map((bucket) => {
    const count = bucketCounts.get(bucket) ?? 0;
    return {
      bucket,
      count,
      proportion: Math.round((count / withPub.length) * 10000) / 10000,
    };
  });

  return {
    snapshotId,
    snapshotCapturedAt,
    totalElements: total,
    withPublishedAt: withPub.length,
    withoutPublishedAt: withoutPub,
    buckets,
    meta: {
      surface: "yt-freshness-distribution",
      basedOnLatestSnapshot: true,
      bucketBasis: "age relative to snapshot capturedAt",
    },
  };
}

// =============================================================================
// 4. Channel Footprint
// =============================================================================

export interface YtChannelFootprintInput {
  snapshotCount: number;
  snapshotLimit: number;
  elements: YtElementRow[];
}

interface ChannelTypeMix {
  elementType: string;
  count: number;
}

interface ChannelFootprintEntry {
  channelId: string;
  appearanceCount: number;
  bestRank: number;
  averageRank: number;
  typeMix: ChannelTypeMix[];
}

export interface YtChannelFootprintOutput {
  snapshotCount: number;
  snapshotLimit: number;
  totalElements: number;
  elementsWithChannel: number;
  elementsWithoutChannel: number;
  channels: ChannelFootprintEntry[];
  meta: { surface: string };
}

export function computeChannelFootprint(
  input: YtChannelFootprintInput
): YtChannelFootprintOutput {
  const { snapshotCount, snapshotLimit, elements } = input;
  const total = elements.length;

  const withChannel = elements.filter((el) => el.channelId !== null);
  const withoutChannel = total - withChannel.length;

  if (withChannel.length === 0) {
    return {
      snapshotCount,
      snapshotLimit,
      totalElements: total,
      elementsWithChannel: 0,
      elementsWithoutChannel: withoutChannel,
      channels: [],
      meta: { surface: "yt-channel-footprint" },
    };
  }

  // Aggregate per channel
  const agg = new Map<
    string,
    { count: number; bestRank: number; rankSum: number; types: Map<string, number> }
  >();

  for (const el of withChannel) {
    const cid = el.channelId!;
    const existing = agg.get(cid);
    if (existing) {
      existing.count++;
      existing.rankSum += el.rankAbsolute;
      if (el.rankAbsolute < existing.bestRank) existing.bestRank = el.rankAbsolute;
      existing.types.set(el.elementType, (existing.types.get(el.elementType) ?? 0) + 1);
    } else {
      const types = new Map<string, number>();
      types.set(el.elementType, 1);
      agg.set(cid, { count: 1, bestRank: el.rankAbsolute, rankSum: el.rankAbsolute, types });
    }
  }

  // Build entries — ordered by appearanceCount desc, bestRank asc, channelId asc
  const channels: ChannelFootprintEntry[] = [...agg.entries()]
    .map(([channelId, { count, bestRank, rankSum, types }]) => ({
      channelId,
      appearanceCount: count,
      bestRank,
      averageRank: Math.round((rankSum / count) * 100) / 100,
      typeMix: [...types.entries()]
        .map(([elementType, c]) => ({ elementType, count: c }))
        .sort((a, b) => b.count - a.count || a.elementType.localeCompare(b.elementType)),
    }))
    .sort(
      (a, b) =>
        b.appearanceCount - a.appearanceCount ||
        a.bestRank - b.bestRank ||
        a.channelId.localeCompare(b.channelId)
    );

  return {
    snapshotCount,
    snapshotLimit,
    totalElements: total,
    elementsWithChannel: withChannel.length,
    elementsWithoutChannel: withoutChannel,
    channels,
    meta: { surface: "yt-channel-footprint" },
  };
}
