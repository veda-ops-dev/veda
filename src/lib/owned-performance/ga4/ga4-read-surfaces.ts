/**
 * ga4-read-surfaces.ts — Pure compute functions for GA4 read surfaces
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/ga4-read-surfaces-judgment.md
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

export interface Ga4TargetMeta {
  id: string;
  propertyId: string;
  canonicalHostName: string;
  displayName: string | null;
  isActive: boolean;
}

export interface Ga4ObservationRow {
  id: string;
  hostName: string;
  pagePath: string;
  reportingDate: string;
  capturedAt: string; // ISO string
  captureRef: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
}

export interface Ga4BreakdownRow {
  id: string;
  ga4PageObservationId: string;
  breakdownKind: string;
  breakdownSignature: string;
  deviceCategory: string | null;
  sessionManualSource: string | null;
  sessionManualMedium: string | null;
  sessionManualCampaignName: string | null;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
}

// =============================================================================
// Replay lineage dedup
// =============================================================================

/**
 * Dedup observations by (hostName, pagePath, reportingDate).
 * Keeps the row with the most recent capturedAt; tie-break by id DESC.
 * This prevents replay lineage from inflating aggregate numbers.
 */
export function dedupObservationsByLatestCapture(
  observations: Ga4ObservationRow[]
): Ga4ObservationRow[] {
  const groups = new Map<string, Ga4ObservationRow>();
  for (const obs of observations) {
    const key = `${obs.hostName}\0${obs.pagePath}\0${obs.reportingDate}`;
    const existing = groups.get(key);
    if (!existing) {
      groups.set(key, obs);
    } else {
      if (
        obs.capturedAt > existing.capturedAt ||
        (obs.capturedAt === existing.capturedAt && obs.id > existing.id)
      ) {
        groups.set(key, obs);
      }
    }
  }
  return [...groups.values()];
}

// =============================================================================
// 1. Target Overview
// =============================================================================

export interface OverviewInput {
  target: Ga4TargetMeta;
  observations: Ga4ObservationRow[]; // already deduped
  deviceBreakdowns: Ga4BreakdownRow[]; // filtered to deduped obs IDs, breakdownKind='device_category'
  pageLimit: number;
}

interface TopPageEntry {
  hostName: string;
  pagePath: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
  dayCount: number;
}

interface HostnameEntry {
  hostName: string;
  sessions: number;
  isCanonical: boolean;
}

interface DeviceEntry {
  deviceCategory: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
}

export interface OverviewOutput {
  target: Ga4TargetMeta;
  summary: {
    earliestReportingDate: string | null;
    latestReportingDate: string | null;
    uniquePageDateCount: number;
    totalSessions: number;
    totalEngagedSessions: number;
    totalActiveUsers: number;
  };
  topPages: TopPageEntry[];
  hostnameInventory: HostnameEntry[];
  deviceSummary: DeviceEntry[];
  meta: { surface: string; windowApplied: boolean };
}

export function computeTargetOverview(input: OverviewInput): OverviewOutput {
  const { target, observations, deviceBreakdowns, pageLimit } = input;

  if (observations.length === 0) {
    return {
      target,
      summary: {
        earliestReportingDate: null,
        latestReportingDate: null,
        uniquePageDateCount: 0,
        totalSessions: 0,
        totalEngagedSessions: 0,
        totalActiveUsers: 0,
      },
      topPages: [],
      hostnameInventory: [],
      deviceSummary: [],
      meta: { surface: "ga4-target-overview", windowApplied: true },
    };
  }

  // Summary
  let earliest = observations[0].reportingDate;
  let latest = observations[0].reportingDate;
  let totalSessions = 0;
  let totalEngagedSessions = 0;
  let totalActiveUsers = 0;

  for (const obs of observations) {
    if (obs.reportingDate < earliest) earliest = obs.reportingDate;
    if (obs.reportingDate > latest) latest = obs.reportingDate;
    totalSessions += obs.sessions;
    totalEngagedSessions += obs.engagedSessions;
    totalActiveUsers += obs.activeUsers;
  }

  // Top pages: group by (hostName, pagePath)
  const pageAgg = new Map<
    string,
    {
      hostName: string;
      pagePath: string;
      sessions: number;
      engagedSessions: number;
      activeUsers: number;
      dates: Set<string>;
    }
  >();
  for (const obs of observations) {
    const key = `${obs.hostName}\0${obs.pagePath}`;
    const existing = pageAgg.get(key);
    if (existing) {
      existing.sessions += obs.sessions;
      existing.engagedSessions += obs.engagedSessions;
      existing.activeUsers += obs.activeUsers;
      existing.dates.add(obs.reportingDate);
    } else {
      pageAgg.set(key, {
        hostName: obs.hostName,
        pagePath: obs.pagePath,
        sessions: obs.sessions,
        engagedSessions: obs.engagedSessions,
        activeUsers: obs.activeUsers,
        dates: new Set([obs.reportingDate]),
      });
    }
  }

  // Order: sessions DESC, pagePath ASC, hostName ASC
  const topPages: TopPageEntry[] = [...pageAgg.values()]
    .map((p) => ({
      hostName: p.hostName,
      pagePath: p.pagePath,
      sessions: p.sessions,
      engagedSessions: p.engagedSessions,
      activeUsers: p.activeUsers,
      dayCount: p.dates.size,
    }))
    .sort(
      (a, b) =>
        b.sessions - a.sessions ||
        a.pagePath.localeCompare(b.pagePath) ||
        a.hostName.localeCompare(b.hostName)
    )
    .slice(0, pageLimit);

  // Hostname inventory: sessions DESC, hostName ASC
  const hostAgg = new Map<string, number>();
  for (const obs of observations) {
    hostAgg.set(obs.hostName, (hostAgg.get(obs.hostName) ?? 0) + obs.sessions);
  }

  const hostnameInventory: HostnameEntry[] = [...hostAgg.entries()]
    .map(([hostName, sessions]) => ({
      hostName,
      sessions,
      isCanonical: hostName === target.canonicalHostName,
    }))
    .sort(
      (a, b) => b.sessions - a.sessions || a.hostName.localeCompare(b.hostName)
    );

  // Device summary from device_category breakdowns: sessions DESC, deviceCategory ASC
  const deviceAgg = new Map<
    string,
    { sessions: number; engagedSessions: number; activeUsers: number }
  >();
  for (const bd of deviceBreakdowns) {
    const cat = bd.deviceCategory ?? "(unknown)";
    const existing = deviceAgg.get(cat);
    if (existing) {
      existing.sessions += bd.sessions;
      existing.engagedSessions += bd.engagedSessions;
      existing.activeUsers += bd.activeUsers;
    } else {
      deviceAgg.set(cat, {
        sessions: bd.sessions,
        engagedSessions: bd.engagedSessions,
        activeUsers: bd.activeUsers,
      });
    }
  }

  const deviceSummary: DeviceEntry[] = [...deviceAgg.entries()]
    .map(([deviceCategory, metrics]) => ({ deviceCategory, ...metrics }))
    .sort(
      (a, b) =>
        b.sessions - a.sessions ||
        a.deviceCategory.localeCompare(b.deviceCategory)
    );

  return {
    target,
    summary: {
      earliestReportingDate: earliest,
      latestReportingDate: latest,
      uniquePageDateCount: observations.length,
      totalSessions,
      totalEngagedSessions,
      totalActiveUsers,
    },
    topPages,
    hostnameInventory,
    deviceSummary,
    meta: { surface: "ga4-target-overview", windowApplied: true },
  };
}

// =============================================================================
// 2. Page Trend
// =============================================================================

export interface PageTrendInput {
  target: Ga4TargetMeta;
  hostName: string;
  pagePath: string;
  observations: Ga4ObservationRow[]; // already deduped, already filtered to matching hostName+pagePath
}

interface DailyEntry {
  reportingDate: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
}

export interface PageTrendOutput {
  target: Ga4TargetMeta;
  hostName: string;
  pagePath: string;
  isCanonicalHost: boolean;
  series: DailyEntry[];
  summary: {
    totalSessions: number;
    totalEngagedSessions: number;
    totalActiveUsers: number;
  };
  dayCount: number;
  meta: { surface: string; windowApplied: boolean };
}

export function computePageTrend(input: PageTrendInput): PageTrendOutput {
  const { target, hostName, pagePath, observations } = input;

  // Series: ordered by reportingDate ASC, tie-break id ASC (already deduped so no ties)
  const series: DailyEntry[] = observations
    .map((obs) => ({
      reportingDate: obs.reportingDate,
      sessions: obs.sessions,
      engagedSessions: obs.engagedSessions,
      activeUsers: obs.activeUsers,
    }))
    .sort((a, b) => a.reportingDate.localeCompare(b.reportingDate));

  let totalSessions = 0;
  let totalEngagedSessions = 0;
  let totalActiveUsers = 0;
  for (const entry of series) {
    totalSessions += entry.sessions;
    totalEngagedSessions += entry.engagedSessions;
    totalActiveUsers += entry.activeUsers;
  }

  return {
    target,
    hostName,
    pagePath,
    isCanonicalHost: hostName === target.canonicalHostName,
    series,
    summary: { totalSessions, totalEngagedSessions, totalActiveUsers },
    dayCount: series.length,
    meta: { surface: "ga4-page-trend", windowApplied: true },
  };
}

// =============================================================================
// 3. Attribution Summary
// =============================================================================

export interface AttributionInput {
  target: Ga4TargetMeta;
  hostNameFilter: string | null;
  attributionBreakdowns: Ga4BreakdownRow[]; // filtered to deduped obs IDs, breakdownKind='manual_session_attribution'
  totalDedupedObservations: number;
}

interface AttributionEntry {
  source: string;
  medium: string;
  campaignName: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
}

export interface AttributionOutput {
  target: Ga4TargetMeta;
  hostNameFilter: string | null;
  attributionEntries: AttributionEntry[];
  totalAttributedSessions: number;
  notSetCount: number;
  notSetSessionFraction: number | null;
  observationCount: number;
  observationsWithoutAttribution: number;
  meta: { surface: string; windowApplied: boolean };
}

export function computeAttributionSummary(
  input: AttributionInput
): AttributionOutput {
  const {
    target,
    hostNameFilter,
    attributionBreakdowns,
    totalDedupedObservations,
  } = input;

  if (attributionBreakdowns.length === 0) {
    return {
      target,
      hostNameFilter,
      attributionEntries: [],
      totalAttributedSessions: 0,
      notSetCount: 0,
      notSetSessionFraction: null,
      observationCount: 0,
      observationsWithoutAttribution: totalDedupedObservations,
      meta: { surface: "ga4-attribution-summary", windowApplied: true },
    };
  }

  // Count distinct observations that have attribution breakdowns
  const obsWithAttribution = new Set<string>();
  for (const bd of attributionBreakdowns) {
    obsWithAttribution.add(bd.ga4PageObservationId);
  }

  // Aggregate by (source, medium, campaign)
  const agg = new Map<
    string,
    {
      source: string;
      medium: string;
      campaignName: string;
      sessions: number;
      engagedSessions: number;
      activeUsers: number;
    }
  >();

  for (const bd of attributionBreakdowns) {
    const src = bd.sessionManualSource ?? "(not set)";
    const med = bd.sessionManualMedium ?? "(not set)";
    const cmp = bd.sessionManualCampaignName ?? "(not set)";
    const key = `${src}\0${med}\0${cmp}`;
    const existing = agg.get(key);
    if (existing) {
      existing.sessions += bd.sessions;
      existing.engagedSessions += bd.engagedSessions;
      existing.activeUsers += bd.activeUsers;
    } else {
      agg.set(key, {
        source: src,
        medium: med,
        campaignName: cmp,
        sessions: bd.sessions,
        engagedSessions: bd.engagedSessions,
        activeUsers: bd.activeUsers,
      });
    }
  }

  // Order: sessions DESC, source ASC, medium ASC, campaignName ASC
  const entries: AttributionEntry[] = [...agg.values()].sort(
    (a, b) =>
      b.sessions - a.sessions ||
      a.source.localeCompare(b.source) ||
      a.medium.localeCompare(b.medium) ||
      a.campaignName.localeCompare(b.campaignName)
  );

  let totalAttributedSessions = 0;
  let notSetSessions = 0;
  let notSetCount = 0;

  for (const entry of entries) {
    totalAttributedSessions += entry.sessions;
    if (
      entry.source === "(not set)" &&
      entry.medium === "(not set)" &&
      entry.campaignName === "(not set)"
    ) {
      notSetSessions += entry.sessions;
      notSetCount++;
    }
  }

  const notSetSessionFraction =
    totalAttributedSessions > 0
      ? Math.round((notSetSessions / totalAttributedSessions) * 10000) / 10000
      : null;

  return {
    target,
    hostNameFilter,
    attributionEntries: entries,
    totalAttributedSessions,
    notSetCount,
    notSetSessionFraction,
    observationCount: obsWithAttribution.size,
    observationsWithoutAttribution:
      totalDedupedObservations - obsWithAttribution.size,
    meta: { surface: "ga4-attribution-summary", windowApplied: true },
  };
}
