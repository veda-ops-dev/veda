/**
 * normalize-sc-analytics.ts — Pure normalizer for Search Console Search Analytics ingest
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/search-console-schema-judgment.md
 * - docs/systems/veda/owned-performance/search-console-ingest-discipline.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Preserve full page URL as-is (SC identity includes scheme + hostname)
 * - Validate reportingDate is YYYY-MM-DD format
 * - Validate clicks/impressions are whole numbers (42.0 accepted as 42; 3.7 rejected)
 * - Preserve ctr/position as Float
 * - Preserve rawPayload per row (original provider doubles preserved in evidence)
 * - Reject malformed rows atomically
 * - Do not invent values the source does not provide
 */

// -----------------------------------------------------------------------------
// Output types
// -----------------------------------------------------------------------------

export interface NormalizedScPageObservation {
  page: string;
  reportingDate: string;
  dataState: string;
  clicks: number;
  impressions: number;
  ctr: number;
  position: number;
  rawPayload: unknown;
}

// -----------------------------------------------------------------------------
// Input types
// -----------------------------------------------------------------------------

export interface ScAnalyticsRow {
  page: string;
  reportingDate: string;
  clicks: number;
  impressions: number;
  ctr: number;
  position: number;
  rawPayload: unknown;
}

export interface ScAnalyticsInput {
  rows: ScAnalyticsRow[];
  dataState?: string;
}

// -----------------------------------------------------------------------------
// Validation helpers
// -----------------------------------------------------------------------------

const REPORTING_DATE_RE = /^\d{4}-\d{2}-\d{2}$/;

/**
 * Check if a number value is a whole number.
 * Accepts 42, 42.0, 0.0 — rejects 3.7, 0.5, etc.
 */
function isWholeNumber(val: number): boolean {
  return Number.isFinite(val) && Math.floor(val) === val;
}

function validateRow(row: ScAnalyticsRow, index: number): void {
  if (!row.page || typeof row.page !== "string") {
    throw new Error(`Row ${index}: missing or invalid page`);
  }
  if (!row.reportingDate || typeof row.reportingDate !== "string") {
    throw new Error(`Row ${index}: missing or invalid reportingDate`);
  }
  if (!REPORTING_DATE_RE.test(row.reportingDate)) {
    throw new Error(
      `Row ${index}: reportingDate must be YYYY-MM-DD format, got "${row.reportingDate}"`
    );
  }

  // clicks: must be a number and a whole number
  if (typeof row.clicks !== "number" || !Number.isFinite(row.clicks)) {
    throw new Error(`Row ${index}: missing or invalid clicks`);
  }
  if (!isWholeNumber(row.clicks)) {
    throw new Error(
      `Row ${index}: clicks must be a whole number, got ${row.clicks}. ` +
        `Fractional count values are not accepted — no silent rounding.`
    );
  }

  // impressions: must be a number and a whole number
  if (typeof row.impressions !== "number" || !Number.isFinite(row.impressions)) {
    throw new Error(`Row ${index}: missing or invalid impressions`);
  }
  if (!isWholeNumber(row.impressions)) {
    throw new Error(
      `Row ${index}: impressions must be a whole number, got ${row.impressions}. ` +
        `Fractional count values are not accepted — no silent rounding.`
    );
  }

  // ctr: must be a finite number
  if (typeof row.ctr !== "number" || !Number.isFinite(row.ctr)) {
    throw new Error(`Row ${index}: missing or invalid ctr`);
  }

  // position: must be a finite number
  if (typeof row.position !== "number" || !Number.isFinite(row.position)) {
    throw new Error(`Row ${index}: missing or invalid position`);
  }

  if (row.rawPayload === undefined || row.rawPayload === null) {
    throw new Error(`Row ${index}: missing rawPayload`);
  }
}

// -----------------------------------------------------------------------------
// Main normalizer — pure function
// -----------------------------------------------------------------------------

/**
 * Normalize Search Analytics rows for persistence.
 *
 * - Validates all required fields
 * - Validates clicks/impressions are whole numbers (rejects fractional counts)
 * - Preserves ctr/position as Float
 * - Preserves page URL as-is (no rewriting)
 * - Throws on any structurally invalid input (atomic rejection)
 *
 * Note: clicks/impressions pass through as-is after whole-number validation.
 * In JS, 42.0 === 42 — they are the same IEEE 754 value. No rounding or
 * truncation function is applied because none is needed.
 */
export function normalizeScAnalytics(
  input: ScAnalyticsInput
): NormalizedScPageObservation[] {
  if (!input.rows || !Array.isArray(input.rows) || input.rows.length === 0) {
    // Zero rows is handled at the route level — normalizer requires at least one row
    // to produce output. Caller decides if zero rows is acceptable.
    throw new Error("At least one Search Analytics row is required");
  }

  const dataState = input.dataState ?? "final";

  // v1 only accepts "final"
  if (dataState !== "final") {
    throw new Error(
      `v1 only accepts dataState "final", got "${dataState}"`
    );
  }

  const results: NormalizedScPageObservation[] = [];

  for (let i = 0; i < input.rows.length; i++) {
    const row = input.rows[i];
    validateRow(row, i);

    results.push({
      page: row.page, // preserved as-is — full URL
      reportingDate: row.reportingDate,
      dataState,
      clicks: row.clicks,
      impressions: row.impressions,
      ctr: row.ctr,
      position: row.position,
      rawPayload: row.rawPayload,
    });
  }

  return results;
}
