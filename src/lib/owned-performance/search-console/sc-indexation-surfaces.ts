/**
 * sc-indexation-surfaces.ts — Pure compute functions for SC indexation eligibility read surfaces
 *
 * Grounded by:
 * - docs/systems/veda/crawl-indexation/overview.md
 * - docs/systems/veda/crawl-indexation/crawl-indexation-hammer-story.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Deterministic ordering in all outputs.
 * - All inputs are structured data from route handlers.
 * - All outputs are JSON-serializable.
 * - Source honesty: these are point-in-time URL Inspection observations,
 *   NOT crawler results or site-wide indexation truth.
 */

// =============================================================================
// Shared input types
// =============================================================================

export interface ScInspectionRow {
  id: string;
  inspectedUrl: string;
  capturedAt: string; // ISO string
  captureRef: string;
  verdict: string;
  coverageState: string | null;
  robotsTxtState: string | null;
  indexingState: string | null;
  pageFetchState: string | null;
  googleCanonical: string | null;
  userCanonical: string | null;
  lastCrawlTime: string | null;
  crawledAs: string | null;
}

export interface ScTargetMeta {
  id: string;
  siteUrl: string;
  propertyType: string;
  displayName: string | null;
  isActive: boolean;
}

// =============================================================================
// Dedup: latest inspection per URL
// =============================================================================

/**
 * Dedup inspections by inspectedUrl.
 * Keeps the row with the most recent capturedAt; tie-break by id DESC.
 * Used for summary surfaces that need "latest known state per URL."
 */
export function dedupInspectionsByLatestCapture(
  inspections: ScInspectionRow[]
): ScInspectionRow[] {
  const groups = new Map<string, ScInspectionRow>();
  for (const insp of inspections) {
    const existing = groups.get(insp.inspectedUrl);
    if (!existing) {
      groups.set(insp.inspectedUrl, insp);
    } else {
      if (
        insp.capturedAt > existing.capturedAt ||
        (insp.capturedAt === existing.capturedAt && insp.id > existing.id)
      ) {
        groups.set(insp.inspectedUrl, insp);
      }
    }
  }
  return [...groups.values()];
}

// =============================================================================
// 1. Indexation Summary
// =============================================================================

interface DistributionEntry {
  value: string;
  count: number;
  proportion: number;
}

interface CanonicalMismatchEntry {
  inspectedUrl: string;
  googleCanonical: string | null;
  userCanonical: string | null;
}

interface CrawlRecencyEntry {
  bucket: string;
  count: number;
}

export interface IndexationSummaryOutput {
  target: ScTargetMeta;
  totalInspectedUrls: number;
  verdictDistribution: DistributionEntry[];
  coverageStateDistribution: DistributionEntry[];
  canonicalAlignmentRate: number | null;
  canonicalMismatches: CanonicalMismatchEntry[];
  robotsBlockCount: number;
  indexingBlockCount: number;
  fetchFailureDistribution: DistributionEntry[];
  crawlRecency: CrawlRecencyEntry[];
  meta: {
    surface: string;
    scope: string;
  };
}

function buildDistribution(
  values: string[],
  total: number
): DistributionEntry[] {
  const counts = new Map<string, number>();
  for (const v of values) {
    counts.set(v, (counts.get(v) ?? 0) + 1);
  }
  return [...counts.entries()]
    .map(([value, count]) => ({
      value,
      count,
      proportion:
        total > 0 ? Math.round((count / total) * 10000) / 10000 : 0,
    }))
    .sort((a, b) => b.count - a.count || a.value.localeCompare(b.value));
}

/**
 * Compute indexation summary from already-deduped inspections (latest per URL).
 */
export function computeIndexationSummary(
  target: ScTargetMeta,
  inspections: ScInspectionRow[]
): IndexationSummaryOutput {
  const total = inspections.length;

  if (total === 0) {
    return {
      target,
      totalInspectedUrls: 0,
      verdictDistribution: [],
      coverageStateDistribution: [],
      canonicalAlignmentRate: null,
      canonicalMismatches: [],
      robotsBlockCount: 0,
      indexingBlockCount: 0,
      fetchFailureDistribution: [],
      crawlRecency: [],
      meta: {
        surface: "sc-indexation-summary",
        scope: "inspected_urls_only",
      },
    };
  }

  // Verdict distribution
  const verdicts = inspections.map((i) => i.verdict);
  const verdictDistribution = buildDistribution(verdicts, total);

  // Coverage state distribution (skip nulls)
  const coverageValues = inspections
    .filter((i) => i.coverageState !== null)
    .map((i) => i.coverageState as string);
  const coverageStateDistribution = buildDistribution(
    coverageValues,
    coverageValues.length
  );

  // Canonical alignment
  // Only consider rows where both googleCanonical and userCanonical are present
  const canonicalComparable = inspections.filter(
    (i) => i.googleCanonical !== null && i.userCanonical !== null
  );
  const canonicalAligned = canonicalComparable.filter(
    (i) => i.googleCanonical === i.userCanonical
  );
  const canonicalAlignmentRate =
    canonicalComparable.length > 0
      ? Math.round(
          (canonicalAligned.length / canonicalComparable.length) * 10000
        ) / 10000
      : null;

  // Canonical mismatches — ordered by inspectedUrl ASC
  const canonicalMismatches: CanonicalMismatchEntry[] = canonicalComparable
    .filter((i) => i.googleCanonical !== i.userCanonical)
    .map((i) => ({
      inspectedUrl: i.inspectedUrl,
      googleCanonical: i.googleCanonical,
      userCanonical: i.userCanonical,
    }))
    .sort((a, b) => a.inspectedUrl.localeCompare(b.inspectedUrl));

  // Robots blocks
  const robotsBlockCount = inspections.filter(
    (i) => i.robotsTxtState === "DISALLOWED"
  ).length;

  // Indexing blocks — anything other than INDEXING_ALLOWED and not null
  const indexingBlockCount = inspections.filter(
    (i) =>
      i.indexingState !== null && i.indexingState !== "INDEXING_ALLOWED"
  ).length;

  // Fetch failure distribution — exclude SUCCESSFUL and nulls
  const fetchFailureValues = inspections
    .filter(
      (i) => i.pageFetchState !== null && i.pageFetchState !== "SUCCESSFUL"
    )
    .map((i) => i.pageFetchState as string);
  const fetchFailureDistribution = buildDistribution(
    fetchFailureValues,
    fetchFailureValues.length
  );

  // Crawl recency — buckets based on lastCrawlTime relative to latest capturedAt
  // Find the latest capturedAt among all inspections as reference point
  let latestCapturedAt = inspections[0].capturedAt;
  for (const insp of inspections) {
    if (insp.capturedAt > latestCapturedAt) {
      latestCapturedAt = insp.capturedAt;
    }
  }
  const refTime = new Date(latestCapturedAt).getTime();

  const bucketNames = [
    "last24h",
    "last7d",
    "last30d",
    "last90d",
    "older",
    "unknown",
  ] as const;
  const bucketCounts: Record<string, number> = {};
  for (const b of bucketNames) bucketCounts[b] = 0;

  for (const insp of inspections) {
    if (!insp.lastCrawlTime) {
      bucketCounts["unknown"]++;
      continue;
    }
    const crawlTime = new Date(insp.lastCrawlTime).getTime();
    if (isNaN(crawlTime)) {
      bucketCounts["unknown"]++;
      continue;
    }
    const ageMs = refTime - crawlTime;
    const ageHours = ageMs / (1000 * 60 * 60);
    if (ageHours <= 24) bucketCounts["last24h"]++;
    else if (ageHours <= 7 * 24) bucketCounts["last7d"]++;
    else if (ageHours <= 30 * 24) bucketCounts["last30d"]++;
    else if (ageHours <= 90 * 24) bucketCounts["last90d"]++;
    else bucketCounts["older"]++;
  }

  const crawlRecency: CrawlRecencyEntry[] = bucketNames.map((b) => ({
    bucket: b,
    count: bucketCounts[b],
  }));

  return {
    target,
    totalInspectedUrls: total,
    verdictDistribution,
    coverageStateDistribution,
    canonicalAlignmentRate,
    canonicalMismatches,
    robotsBlockCount,
    indexingBlockCount,
    fetchFailureDistribution,
    crawlRecency,
    meta: {
      surface: "sc-indexation-summary",
      scope: "inspected_urls_only",
    },
  };
}

// =============================================================================
// 2. URL Inspection History
// =============================================================================

interface InspectionHistoryEntry {
  id: string;
  capturedAt: string;
  captureRef: string;
  verdict: string;
  coverageState: string | null;
  robotsTxtState: string | null;
  indexingState: string | null;
  pageFetchState: string | null;
  googleCanonical: string | null;
  userCanonical: string | null;
  lastCrawlTime: string | null;
  crawledAs: string | null;
  canonicalAligned: boolean | null;
}

interface StateChangeEntry {
  field: string;
  from: string | null;
  to: string | null;
  fromCapturedAt: string;
  toCapturedAt: string;
}

export interface InspectionHistoryOutput {
  target: ScTargetMeta;
  inspectedUrl: string;
  inspections: InspectionHistoryEntry[];
  stateChanges: StateChangeEntry[];
  inspectionCount: number;
  meta: {
    surface: string;
    scope: string;
  };
}

const STATE_CHANGE_FIELDS = [
  "verdict",
  "coverageState",
  "indexingState",
  "pageFetchState",
  "robotsTxtState",
  "googleCanonical",
  "userCanonical",
  "crawledAs",
] as const;

/**
 * Assemble inspection history for a single URL.
 * Input inspections must already be filtered to the target URL.
 * Ordered by capturedAt DESC, tie-break by id DESC.
 * State changes detected between chronologically adjacent inspections (oldest to newest).
 */
export function assembleInspectionHistory(
  target: ScTargetMeta,
  inspectedUrl: string,
  inspections: ScInspectionRow[],
  limit: number
): InspectionHistoryOutput {
  if (inspections.length === 0) {
    return {
      target,
      inspectedUrl,
      inspections: [],
      stateChanges: [],
      inspectionCount: 0,
      meta: {
        surface: "sc-url-inspection-history",
        scope: "inspected_urls_only",
      },
    };
  }

  // Sort by capturedAt DESC, id DESC for response ordering
  const sorted = [...inspections].sort(
    (a, b) =>
      b.capturedAt.localeCompare(a.capturedAt) || b.id.localeCompare(a.id)
  );

  // Apply limit
  const limited = sorted.slice(0, limit);

  // Build history entries
  const entries: InspectionHistoryEntry[] = limited.map((insp) => {
    let canonicalAligned: boolean | null = null;
    if (insp.googleCanonical !== null && insp.userCanonical !== null) {
      canonicalAligned = insp.googleCanonical === insp.userCanonical;
    }

    return {
      id: insp.id,
      capturedAt: insp.capturedAt,
      captureRef: insp.captureRef,
      verdict: insp.verdict,
      coverageState: insp.coverageState,
      robotsTxtState: insp.robotsTxtState,
      indexingState: insp.indexingState,
      pageFetchState: insp.pageFetchState,
      googleCanonical: insp.googleCanonical,
      userCanonical: insp.userCanonical,
      lastCrawlTime: insp.lastCrawlTime,
      crawledAs: insp.crawledAs,
      canonicalAligned,
    };
  });

  // State changes: compare chronologically (oldest→newest) across ALL inspections
  // (not just the limited set, so we detect all transitions within the data)
  const chronological = [...inspections].sort(
    (a, b) =>
      a.capturedAt.localeCompare(b.capturedAt) || a.id.localeCompare(b.id)
  );

  const stateChanges: StateChangeEntry[] = [];
  for (let i = 1; i < chronological.length; i++) {
    const prev = chronological[i - 1];
    const curr = chronological[i];

    for (const field of STATE_CHANGE_FIELDS) {
      const fromVal = prev[field];
      const toVal = curr[field];
      if (fromVal !== toVal) {
        stateChanges.push({
          field,
          from: fromVal,
          to: toVal,
          fromCapturedAt: prev.capturedAt,
          toCapturedAt: curr.capturedAt,
        });
      }
    }
  }

  return {
    target,
    inspectedUrl,
    inspections: entries,
    stateChanges,
    inspectionCount: entries.length,
    meta: {
      surface: "sc-url-inspection-history",
      scope: "inspected_urls_only",
    },
  };
}
