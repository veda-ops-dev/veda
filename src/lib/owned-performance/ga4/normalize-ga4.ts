/**
 * normalize-ga4.ts — Pure normalizer for GA4 owned-performance ingest payloads
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/ga4-schema-judgment.md
 * - docs/systems/veda/owned-performance/ingest-discipline.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Apply v1 page-path normalization: strip trailing slash, lowercase, strip query params
 * - Generate deterministic breakdownSignature
 * - Preserve rawPayload per row
 * - Reject base rows missing required fields (hostName, pagePath, reportingDate, metric trio)
 * - Allow zero breakdown rows — that is a valid observation state
 * - Do not invent values the source does not provide
 */

// -----------------------------------------------------------------------------
// Output types
// -----------------------------------------------------------------------------

export interface NormalizedGa4BaseObservation {
  hostName: string;
  pagePath: string;
  reportingDate: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
  rawPayload: unknown;
}

export interface NormalizedGa4Breakdown {
  breakdownKind: string;
  breakdownSignature: string;
  deviceCategory: string | null;
  sessionManualSource: string | null;
  sessionManualMedium: string | null;
  sessionManualCampaignName: string | null;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
  rawPayload: unknown;
}

export interface NormalizedGa4IngestResult {
  baseObservations: NormalizedGa4BaseObservation[];
  breakdowns: NormalizedGa4BreakdownGroup[];
}

/** Breakdowns grouped by their parent base observation index */
export interface NormalizedGa4BreakdownGroup {
  /** Index into baseObservations array */
  baseIndex: number;
  rows: NormalizedGa4Breakdown[];
}

// -----------------------------------------------------------------------------
// Breakdown kind vocabulary
// -----------------------------------------------------------------------------

const VALID_BREAKDOWN_KINDS = new Set([
  "device_category",
  "manual_session_attribution",
]);

// -----------------------------------------------------------------------------
// Page-path normalization — v1 rules per ga4-schema-judgment.md
// 1. Strip trailing slash (root "/" stays "/")
// 2. Lowercase
// 3. Strip query parameters
// -----------------------------------------------------------------------------

export function normalizePagePath(raw: string): string {
  // Strip query parameters
  const qIdx = raw.indexOf("?");
  let path = qIdx >= 0 ? raw.substring(0, qIdx) : raw;

  // Lowercase
  path = path.toLowerCase();

  // Strip trailing slash (but preserve root "/")
  if (path.length > 1 && path.endsWith("/")) {
    path = path.slice(0, -1);
  }

  return path;
}

// -----------------------------------------------------------------------------
// Breakdown signature generation — deterministic
// -----------------------------------------------------------------------------

export function buildBreakdownSignature(
  kind: string,
  row: Record<string, unknown>
): string {
  if (kind === "device_category") {
    const dc = typeof row.deviceCategory === "string" ? row.deviceCategory : "(unknown)";
    return `device_category:${dc}`;
  }
  if (kind === "manual_session_attribution") {
    const src = typeof row.sessionManualSource === "string" ? row.sessionManualSource : "(not set)";
    const med = typeof row.sessionManualMedium === "string" ? row.sessionManualMedium : "(not set)";
    const cmp = typeof row.sessionManualCampaignName === "string" ? row.sessionManualCampaignName : "(not set)";
    return `manual_session_attribution:${src}|${med}|${cmp}`;
  }
  throw new Error(`Unsupported breakdown kind: ${kind}`);
}

// -----------------------------------------------------------------------------
// Input row types — what the caller provides
// -----------------------------------------------------------------------------

export interface Ga4BaseRow {
  hostName: string;
  pagePath: string;
  reportingDate: string;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
  rawPayload: unknown;
}

export interface Ga4BreakdownRow {
  breakdownKind: string;
  deviceCategory?: string | null;
  sessionManualSource?: string | null;
  sessionManualMedium?: string | null;
  sessionManualCampaignName?: string | null;
  sessions: number;
  engagedSessions: number;
  activeUsers: number;
  rawPayload: unknown;
}

export interface Ga4IngestInput {
  baseRows: Ga4BaseRow[];
  breakdownRows?: {
    /** Index into baseRows that this breakdown belongs to */
    baseIndex: number;
    rows: Ga4BreakdownRow[];
  }[];
}

// -----------------------------------------------------------------------------
// Validation helpers
// -----------------------------------------------------------------------------

const REPORTING_DATE_RE = /^\d{8}$/;

function validateBaseRow(row: Ga4BaseRow, index: number): void {
  if (!row.hostName || typeof row.hostName !== "string") {
    throw new Error(`Base row ${index}: missing or invalid hostName`);
  }
  if (!row.pagePath || typeof row.pagePath !== "string") {
    throw new Error(`Base row ${index}: missing or invalid pagePath`);
  }
  if (!row.reportingDate || typeof row.reportingDate !== "string") {
    throw new Error(`Base row ${index}: missing or invalid reportingDate`);
  }
  if (!REPORTING_DATE_RE.test(row.reportingDate)) {
    throw new Error(`Base row ${index}: reportingDate must be YYYYMMDD format, got "${row.reportingDate}"`);
  }
  if (typeof row.sessions !== "number") {
    throw new Error(`Base row ${index}: missing or invalid sessions`);
  }
  if (typeof row.engagedSessions !== "number") {
    throw new Error(`Base row ${index}: missing or invalid engagedSessions`);
  }
  if (typeof row.activeUsers !== "number") {
    throw new Error(`Base row ${index}: missing or invalid activeUsers`);
  }
  if (row.rawPayload === undefined || row.rawPayload === null) {
    throw new Error(`Base row ${index}: missing rawPayload`);
  }
}

function validateBreakdownRow(row: Ga4BreakdownRow, baseIndex: number, rowIndex: number): void {
  if (!row.breakdownKind || typeof row.breakdownKind !== "string") {
    throw new Error(`Breakdown [base=${baseIndex}, row=${rowIndex}]: missing or invalid breakdownKind`);
  }
  if (!VALID_BREAKDOWN_KINDS.has(row.breakdownKind)) {
    throw new Error(`Breakdown [base=${baseIndex}, row=${rowIndex}]: unsupported breakdownKind "${row.breakdownKind}"`);
  }
  if (typeof row.sessions !== "number") {
    throw new Error(`Breakdown [base=${baseIndex}, row=${rowIndex}]: missing or invalid sessions`);
  }
  if (typeof row.engagedSessions !== "number") {
    throw new Error(`Breakdown [base=${baseIndex}, row=${rowIndex}]: missing or invalid engagedSessions`);
  }
  if (typeof row.activeUsers !== "number") {
    throw new Error(`Breakdown [base=${baseIndex}, row=${rowIndex}]: missing or invalid activeUsers`);
  }
  if (row.rawPayload === undefined || row.rawPayload === null) {
    throw new Error(`Breakdown [base=${baseIndex}, row=${rowIndex}]: missing rawPayload`);
  }
}

// -----------------------------------------------------------------------------
// Main normalizer — pure function
// -----------------------------------------------------------------------------

/**
 * Normalize a GA4 ingest input into base observations and grouped breakdowns.
 *
 * Applies page-path normalization.
 * Validates all required fields.
 * Generates deterministic breakdownSignature for each breakdown row.
 * Throws on any structurally invalid input (atomic rejection).
 */
export function normalizeGa4Ingest(input: Ga4IngestInput): NormalizedGa4IngestResult {
  if (!input.baseRows || !Array.isArray(input.baseRows) || input.baseRows.length === 0) {
    throw new Error("At least one base observation row is required");
  }

  // Validate and normalize base rows
  const baseObservations: NormalizedGa4BaseObservation[] = [];
  for (let i = 0; i < input.baseRows.length; i++) {
    const row = input.baseRows[i];
    validateBaseRow(row, i);

    baseObservations.push({
      hostName: row.hostName,
      pagePath: normalizePagePath(row.pagePath),
      reportingDate: row.reportingDate,
      sessions: row.sessions,
      engagedSessions: row.engagedSessions,
      activeUsers: row.activeUsers,
      rawPayload: row.rawPayload,
    });
  }

  // Validate and normalize breakdown rows
  const breakdowns: NormalizedGa4BreakdownGroup[] = [];
  if (input.breakdownRows && Array.isArray(input.breakdownRows)) {
    for (const group of input.breakdownRows) {
      if (group.baseIndex < 0 || group.baseIndex >= input.baseRows.length) {
        throw new Error(`Breakdown group references invalid baseIndex ${group.baseIndex}`);
      }

      const normalizedRows: NormalizedGa4Breakdown[] = [];
      const seenSignatures = new Set<string>();

      for (let j = 0; j < group.rows.length; j++) {
        const bRow = group.rows[j];
        validateBreakdownRow(bRow, group.baseIndex, j);

        const sig = buildBreakdownSignature(bRow.breakdownKind, bRow as unknown as Record<string, unknown>);

        if (seenSignatures.has(sig)) {
          throw new Error(
            `Breakdown [base=${group.baseIndex}, row=${j}]: duplicate signature "${sig}"`
          );
        }
        seenSignatures.add(sig);

        normalizedRows.push({
          breakdownKind: bRow.breakdownKind,
          breakdownSignature: sig,
          deviceCategory: bRow.deviceCategory ?? null,
          sessionManualSource: bRow.sessionManualSource ?? null,
          sessionManualMedium: bRow.sessionManualMedium ?? null,
          sessionManualCampaignName: bRow.sessionManualCampaignName ?? null,
          sessions: bRow.sessions,
          engagedSessions: bRow.engagedSessions,
          activeUsers: bRow.activeUsers,
          rawPayload: bRow.rawPayload,
        });
      }

      breakdowns.push({ baseIndex: group.baseIndex, rows: normalizedRows });
    }
  }

  return { baseObservations, breakdowns };
}
