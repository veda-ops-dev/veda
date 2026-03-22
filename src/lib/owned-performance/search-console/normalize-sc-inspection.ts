/**
 * normalize-sc-inspection.ts — Pure normalizer for Search Console URL Inspection ingest
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/search-console-schema-judgment.md
 * - docs/systems/veda/owned-performance/search-console-ingest-discipline.md
 *
 * Rules:
 * - No I/O. No Date.now(). No randomness. Pure transform.
 * - Preserve inspectedUrl exactly as provided
 * - Extract promoted fields from inspection result
 * - Store unrecognized enum values as-is (plain strings, no Prisma enum)
 * - Preserve full inspectionResult as rawPayload
 * - Nullable fields remain null when source is absent
 * - Reject malformed rows atomically
 * - Do not invent values the source does not provide
 */

// -----------------------------------------------------------------------------
// Output types
// -----------------------------------------------------------------------------

export interface NormalizedScUrlInspection {
  inspectedUrl: string;
  verdict: string;
  coverageState: string | null;
  robotsTxtState: string | null;
  indexingState: string | null;
  pageFetchState: string | null;
  googleCanonical: string | null;
  userCanonical: string | null;
  lastCrawlTime: string | null;
  crawledAs: string | null;
  rawPayload: unknown;
}

// -----------------------------------------------------------------------------
// Input types
// -----------------------------------------------------------------------------

export interface ScInspectionRow {
  inspectedUrl: string;
  verdict: string;
  coverageState?: string | null;
  robotsTxtState?: string | null;
  indexingState?: string | null;
  pageFetchState?: string | null;
  googleCanonical?: string | null;
  userCanonical?: string | null;
  lastCrawlTime?: string | null;
  crawledAs?: string | null;
  rawPayload: unknown;
}

// -----------------------------------------------------------------------------
// Validation
// -----------------------------------------------------------------------------

function validateInspectionRow(row: ScInspectionRow, index: number): void {
  if (!row.inspectedUrl || typeof row.inspectedUrl !== "string") {
    throw new Error(`Inspection ${index}: missing or invalid inspectedUrl`);
  }
  if (!row.verdict || typeof row.verdict !== "string") {
    throw new Error(`Inspection ${index}: missing or invalid verdict`);
  }
  if (row.rawPayload === undefined || row.rawPayload === null) {
    throw new Error(`Inspection ${index}: missing rawPayload`);
  }
}

// -----------------------------------------------------------------------------
// Nullable string helper — preserves null, converts undefined to null
// -----------------------------------------------------------------------------

function nullableStr(val: unknown): string | null {
  if (val === null || val === undefined) return null;
  if (typeof val === "string") return val;
  return null;
}

// -----------------------------------------------------------------------------
// Main normalizer — pure function
// -----------------------------------------------------------------------------

/**
 * Normalize URL Inspection rows for persistence.
 *
 * - Validates required fields (inspectedUrl, verdict, rawPayload)
 * - Extracts promoted fields, preserving nulls honestly
 * - Stores unrecognized enum values as-is (plain strings)
 * - Throws on any structurally invalid input (atomic rejection)
 */
export function normalizeScInspections(
  rows: ScInspectionRow[]
): NormalizedScUrlInspection[] {
  if (!rows || !Array.isArray(rows) || rows.length === 0) {
    throw new Error("At least one inspection row is required");
  }

  const results: NormalizedScUrlInspection[] = [];

  for (let i = 0; i < rows.length; i++) {
    const row = rows[i];
    validateInspectionRow(row, i);

    results.push({
      inspectedUrl: row.inspectedUrl,
      verdict: row.verdict,
      coverageState: nullableStr(row.coverageState),
      robotsTxtState: nullableStr(row.robotsTxtState),
      indexingState: nullableStr(row.indexingState),
      pageFetchState: nullableStr(row.pageFetchState),
      googleCanonical: nullableStr(row.googleCanonical),
      userCanonical: nullableStr(row.userCanonical),
      lastCrawlTime: nullableStr(row.lastCrawlTime),
      crawledAs: nullableStr(row.crawledAs),
      rawPayload: row.rawPayload,
    });
  }

  return results;
}
