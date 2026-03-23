/**
 * sc-performance-read-surfaces.ts — Pure compute functions for SC performance read surfaces
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/search-console-read-surfaces-judgment.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Deterministic ordering in all outputs.
 * - All inputs are structured data from route handlers.
 * - All outputs are JSON-serializable.
 */

export interface ScPerformanceTargetMeta {
  id: string;
  siteUrl: string;
  propertyType: string;
  displayName: string | null;
  isActive: boolean;
}

export interface ScPageObservationRow {
  id: string;
  page: string;
  reportingDate: string; // YYYY-MM-DD
  capturedAt: string; // ISO string
  captureRef: string;
  clicks: number;
  impressions: number;
  ctr: number;
  position: number;
}

export interface OverviewTopPageEntry {
  page: string;
  clicks: number;
  impressions: number;
  ctr: number | null;
  position: number | null;
  dayCount: number;
}

export interface ScPerformanceOverviewOutput {
  target: ScPerformanceTargetMeta;
  summary: {
    earliestReportingDate: string | null;
    latestReportingDate: string | null;
    uniquePageDayCount: number;
    totalClicks: number;
    totalImpressions: number;
    weightedCtr: number | null;
    impressionWeightedAveragePosition: number | null;
  };
  topPages: OverviewTopPageEntry[];
  meta: {
    surface: string;
    windowApplied: boolean;
    windowDays: number;
    dedupApplied: boolean;
    scope: string;
  };
}

export interface HistorySeriesEntry {
  reportingDate: string;
  clicks: number;
  impressions: number;
  ctr: number;
  position: number;
}

export interface ScPagePerformanceHistoryOutput {
  target: ScPerformanceTargetMeta;
  page: string;
  summary: {
    earliestReportingDate: string | null;
    latestReportingDate: string | null;
    dayCount: number;
    totalClicks: number;
    totalImpressions: number;
    weightedCtr: number | null;
    impressionWeightedAveragePosition: number | null;
  };
  series: HistorySeriesEntry[];
  meta: {
    surface: string;
    windowApplied: boolean;
    windowDays: number;
    dedupApplied: boolean;
    scope: string;
  };
}

function round4(value: number): number {
  return Math.round(value * 10000) / 10000;
}

function deriveCtr(totalClicks: number, totalImpressions: number): number | null {
  if (totalImpressions <= 0) return null;
  return round4(totalClicks / totalImpressions);
}

function deriveWeightedPosition(
  rows: Array<{ impressions: number; position: number }>
): number | null {
  let weightedSum = 0;
  let totalImpressions = 0;
  for (const row of rows) {
    if (row.impressions > 0) {
      weightedSum += row.position * row.impressions;
      totalImpressions += row.impressions;
    }
  }
  if (totalImpressions <= 0) return null;
  return round4(weightedSum / totalImpressions);
}

/**
 * Dedup observations by (page, reportingDate).
 * Keeps the row with the most recent capturedAt; tie-break by id DESC.
 */
export function dedupPageObservationsByLatestCapture(
  observations: ScPageObservationRow[]
): ScPageObservationRow[] {
  const groups = new Map<string, ScPageObservationRow>();

  for (const obs of observations) {
    const key = `${obs.page}\0${obs.reportingDate}`;
    const existing = groups.get(key);
    if (!existing) {
      groups.set(key, obs);
      continue;
    }

    if (
      obs.capturedAt > existing.capturedAt ||
      (obs.capturedAt === existing.capturedAt && obs.id > existing.id) // UUID strings are fixed-width, so lexical DESC is a stable tie-break here
    ) {
      groups.set(key, obs);
    }
  }

  return [...groups.values()];
}

export function computePerformanceOverview(input: {
  target: ScPerformanceTargetMeta;
  observations: ScPageObservationRow[]; // already window-filtered and deduped
  pageLimit: number;
  windowDays: number;
}): ScPerformanceOverviewOutput {
  const { target, observations, pageLimit, windowDays } = input;

  if (observations.length === 0) {
    return {
      target,
      summary: {
        earliestReportingDate: null,
        latestReportingDate: null,
        uniquePageDayCount: 0,
        totalClicks: 0,
        totalImpressions: 0,
        weightedCtr: null,
        impressionWeightedAveragePosition: null,
      },
      topPages: [],
      meta: {
        surface: "sc-performance-overview",
        windowApplied: true,
        windowDays,
        dedupApplied: true,
        scope: "page_day_final_only",
      },
    };
  }

  let earliest = observations[0].reportingDate;
  let latest = observations[0].reportingDate;
  let totalClicks = 0;
  let totalImpressions = 0;

  for (const obs of observations) {
    if (obs.reportingDate < earliest) earliest = obs.reportingDate;
    if (obs.reportingDate > latest) latest = obs.reportingDate;
    totalClicks += obs.clicks;
    totalImpressions += obs.impressions;
  }

  const pageAgg = new Map<
    string,
    {
      page: string;
      clicks: number;
      impressions: number;
      positions: Array<{ impressions: number; position: number }>;
      dates: Set<string>;
    }
  >();

  for (const obs of observations) {
    const existing = pageAgg.get(obs.page);
    if (existing) {
      existing.clicks += obs.clicks;
      existing.impressions += obs.impressions;
      existing.positions.push({
        impressions: obs.impressions,
        position: obs.position,
      });
      existing.dates.add(obs.reportingDate);
    } else {
      pageAgg.set(obs.page, {
        page: obs.page,
        clicks: obs.clicks,
        impressions: obs.impressions,
        positions: [
          {
            impressions: obs.impressions,
            position: obs.position,
          },
        ],
        dates: new Set([obs.reportingDate]),
      });
    }
  }

  const topPages: OverviewTopPageEntry[] = [...pageAgg.values()]
    .map((entry) => ({
      page: entry.page,
      clicks: entry.clicks,
      impressions: entry.impressions,
      ctr: deriveCtr(entry.clicks, entry.impressions),
      position: deriveWeightedPosition(entry.positions),
      dayCount: entry.dates.size,
    }))
    .sort(
      (a, b) =>
        b.clicks - a.clicks ||
        b.impressions - a.impressions ||
        a.page.localeCompare(b.page)
    )
    .slice(0, pageLimit);

  return {
    target,
    summary: {
      earliestReportingDate: earliest,
      latestReportingDate: latest,
      uniquePageDayCount: observations.length,
      totalClicks,
      totalImpressions,
      weightedCtr: deriveCtr(totalClicks, totalImpressions),
      impressionWeightedAveragePosition: deriveWeightedPosition(
        observations.map((obs) => ({
          impressions: obs.impressions,
          position: obs.position,
        }))
      ),
    },
    topPages,
    meta: {
      surface: "sc-performance-overview",
      windowApplied: true,
      windowDays,
      dedupApplied: true,
      scope: "page_day_final_only",
    },
  };
}

export function computePagePerformanceHistory(input: {
  target: ScPerformanceTargetMeta;
  page: string;
  observations: ScPageObservationRow[]; // already page-filtered, window-filtered, deduped
  windowDays: number;
}): ScPagePerformanceHistoryOutput {
  const { target, page, observations, windowDays } = input;

  const sorted = [...observations].sort(
    (a, b) =>
      a.reportingDate.localeCompare(b.reportingDate) || a.id.localeCompare(b.id)
  );

  const series: HistorySeriesEntry[] = sorted.map((obs) => ({
    reportingDate: obs.reportingDate,
    clicks: obs.clicks,
    impressions: obs.impressions,
    ctr: obs.ctr,
    position: obs.position,
  }));

  if (series.length === 0) {
    return {
      target,
      page,
      summary: {
        earliestReportingDate: null,
        latestReportingDate: null,
        dayCount: 0,
        totalClicks: 0,
        totalImpressions: 0,
        weightedCtr: null,
        impressionWeightedAveragePosition: null,
      },
      series: [],
      meta: {
        surface: "sc-page-performance-history",
        windowApplied: true,
        windowDays,
        dedupApplied: true,
        scope: "page_day_final_only",
      },
    };
  }

  let totalClicks = 0;
  let totalImpressions = 0;
  for (const entry of series) {
    totalClicks += entry.clicks;
    totalImpressions += entry.impressions;
  }

  return {
    target,
    page,
    summary: {
      earliestReportingDate: series[0].reportingDate,
      latestReportingDate: series[series.length - 1].reportingDate,
      dayCount: series.length,
      totalClicks,
      totalImpressions,
      weightedCtr: deriveCtr(totalClicks, totalImpressions),
      impressionWeightedAveragePosition: deriveWeightedPosition(series),
    },
    series,
    meta: {
      surface: "sc-page-performance-history",
      windowApplied: true,
      windowDays,
      dedupApplied: true,
      scope: "page_day_final_only",
    },
  };
}

