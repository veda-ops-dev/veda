/**
 * Search Console ingest request schemas — Zod .strict()
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/search-console-schema-judgment.md
 * - docs/systems/veda/owned-performance/search-console-implementation-plan.md
 *
 * Two schemas:
 * 1. ScAnalyticsIngestSchema — POST /api/owned-performance/search-console/ingest
 * 2. ScInspectionIngestSchema — POST /api/owned-performance/search-console/inspect
 *
 * Strict validation. No extra fields allowed.
 * captureRef is required, non-empty, max 255 chars.
 * propertyType must be one of the governed ScPropertyType enum values.
 * reportingDate must be YYYY-MM-DD format for analytics rows.
 * clicks/impressions are validated as numbers at Zod level (whole-number check in normalizer).
 */
import { z } from "zod";

// -- Shared target schema ---------------------------------------------------

const ScTargetPayloadSchema = z
  .object({
    siteUrl: z.string().min(1, "siteUrl is required"),
    propertyType: z.enum(["domain", "url_prefix"], {
      message: 'propertyType must be one of: "domain", "url_prefix"',
    }),
    displayName: z.string().nullable().optional(),
  })
  .strict();

// -- Search Analytics ingest ------------------------------------------------

const ScAnalyticsRowSchema = z
  .object({
    page: z.string().min(1, "page is required"),
    reportingDate: z
      .string()
      .regex(
        /^\d{4}-\d{2}-\d{2}$/,
        "reportingDate must be YYYY-MM-DD format"
      ),
    clicks: z.number(),
    impressions: z.number(),
    ctr: z.number(),
    position: z.number(),
    rawPayload: z.unknown(),
  })
  .strict();

export const ScAnalyticsIngestSchema = z
  .object({
    captureRef: z
      .string()
      .min(1, "captureRef is required")
      .max(255, "captureRef must be at most 255 characters"),
    target: ScTargetPayloadSchema,
    rows: z
      .array(ScAnalyticsRowSchema)
      .min(1, "At least one analytics row is required"),
    dataState: z.string().optional(),
  })
  .strict();

export type ScAnalyticsIngestInput = z.infer<typeof ScAnalyticsIngestSchema>;

// -- URL Inspection ingest --------------------------------------------------

const ScInspectionRowSchema = z
  .object({
    inspectedUrl: z.string().min(1, "inspectedUrl is required"),
    verdict: z.string().min(1, "verdict is required"),
    coverageState: z.string().nullable().optional(),
    robotsTxtState: z.string().nullable().optional(),
    indexingState: z.string().nullable().optional(),
    pageFetchState: z.string().nullable().optional(),
    googleCanonical: z.string().nullable().optional(),
    userCanonical: z.string().nullable().optional(),
    lastCrawlTime: z.string().nullable().optional(),
    crawledAs: z.string().nullable().optional(),
    rawPayload: z.unknown(),
  })
  .strict();

export const ScInspectionIngestSchema = z
  .object({
    captureRef: z
      .string()
      .min(1, "captureRef is required")
      .max(255, "captureRef must be at most 255 characters"),
    target: ScTargetPayloadSchema,
    inspections: z
      .array(ScInspectionRowSchema)
      .min(1, "At least one inspection row is required"),
  })
  .strict();

export type ScInspectionIngestInput = z.infer<typeof ScInspectionIngestSchema>;
