/**
 * POST /api/owned-performance/ga4/ingest — GA4 ingest request schema
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/ga4-schema-judgment.md
 * - docs/systems/veda/owned-performance/ga4-implementation-plan.md
 *
 * Strict validation. No extra fields allowed.
 * captureRef is required, non-empty, max 255 chars.
 * reportingDate must be YYYYMMDD string.
 */
import { z } from "zod";

const Ga4BaseRowSchema = z
  .object({
    hostName: z.string().min(1, "hostName is required"),
    pagePath: z.string().min(1, "pagePath is required"),
    reportingDate: z
      .string()
      .regex(/^\d{8}$/, "reportingDate must be YYYYMMDD format"),
    sessions: z.number().int().min(0),
    engagedSessions: z.number().int().min(0),
    activeUsers: z.number().int().min(0),
    rawPayload: z.unknown(),
  })
  .strict();

const Ga4BreakdownRowSchema = z
  .object({
    breakdownKind: z.string().min(1, "breakdownKind is required"),
    deviceCategory: z.string().nullable().optional(),
    sessionManualSource: z.string().nullable().optional(),
    sessionManualMedium: z.string().nullable().optional(),
    sessionManualCampaignName: z.string().nullable().optional(),
    sessions: z.number().int().min(0),
    engagedSessions: z.number().int().min(0),
    activeUsers: z.number().int().min(0),
    rawPayload: z.unknown(),
  })
  .strict();

const Ga4BreakdownGroupSchema = z
  .object({
    baseIndex: z.number().int().min(0),
    rows: z.array(Ga4BreakdownRowSchema).min(1),
  })
  .strict();

const Ga4TargetPayloadSchema = z
  .object({
    propertyId: z.string().min(1, "propertyId is required"),
    canonicalHostName: z.string().min(1, "canonicalHostName is required"),
    displayName: z.string().nullable().optional(),
  })
  .strict();

export const Ga4IngestSchema = z
  .object({
    captureRef: z
      .string()
      .min(1, "captureRef is required")
      .max(255, "captureRef must be at most 255 characters"),
    target: Ga4TargetPayloadSchema,
    baseRows: z.array(Ga4BaseRowSchema).min(1, "At least one base row is required"),
    breakdownRows: z.array(Ga4BreakdownGroupSchema).optional(),
  })
  .strict();

export type Ga4IngestInput = z.infer<typeof Ga4IngestSchema>;
