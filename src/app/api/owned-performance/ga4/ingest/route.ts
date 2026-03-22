/**
 * POST /api/owned-performance/ga4/ingest — GA4 Owned-Performance v1 ingest
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/ga4-schema-judgment.md
 * - docs/systems/veda/owned-performance/ga4-implementation-plan.md
 * - docs/systems/veda/owned-performance/ingest-discipline.md
 *
 * Behavior:
 * 1. Resolve projectId strictly (no fallback)
 * 2. Validate request body with Zod .strict()
 * 3. Run pure normalizer (page-path normalization, validation)
 * 4. Find-or-create Ga4PropertyTarget; emit GA4_PROPERTY_TARGET_CREATED if created
 * 5. captureRef replay gate: if this captureRef already exists for this target, skip
 * 6. Single transaction: observations + breakdowns + EventLog
 * 7. Return 201 with observation count
 *
 * Error responses: 400 / 404 / 500
 * Replay response: 200 with replaySkipped: true
 */
import { NextRequest } from "next/server";
import { prisma } from "@/lib/prisma";
import {
  createdResponse,
  successResponse,
  badRequest,
  notFound,
  serverError,
} from "@/lib/api-response";
import { resolveProjectIdStrict } from "@/lib/project";
import { Ga4IngestSchema } from "@/lib/schemas/ga4-ingest";
import { formatZodErrors } from "@/lib/zod-helpers";
import { normalizeGa4Ingest } from "@/lib/owned-performance/ga4/normalize-ga4";
import { Prisma } from "@prisma/client";

export async function POST(request: NextRequest) {
  try {
    // 1. Resolve project strictly
    const { projectId, error: projectError } =
      await resolveProjectIdStrict(request);
    if (projectError) {
      if (projectError.includes("not found")) {
        return notFound("Not found");
      }
      return badRequest(projectError);
    }

    // 2. Parse and validate request body
    let body: unknown;
    try {
      body = await request.json();
    } catch {
      return badRequest("Invalid JSON body");
    }

    if (!body || typeof body !== "object" || Array.isArray(body)) {
      return badRequest("Request body must be an object");
    }

    const parsed = Ga4IngestSchema.safeParse(body);
    if (!parsed.success) {
      return badRequest("Validation failed", formatZodErrors(parsed.error));
    }

    const data = parsed.data;

    // 3. Normalize via pure library
    let normalized;
    try {
      normalized = normalizeGa4Ingest({
        baseRows: data.baseRows,
        breakdownRows: data.breakdownRows,
      });
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : "Normalization failed";
      return badRequest(msg);
    }

    const capturedAt = new Date();

    // 4. Find-or-create target
    let target = await prisma.ga4PropertyTarget.findUnique({
      where: {
        projectId_propertyId_canonicalHostName: {
          projectId,
          propertyId: data.target.propertyId,
          canonicalHostName: data.target.canonicalHostName,
        },
      },
    });

    let targetCreated = false;
    if (!target) {
      target = await prisma.$transaction(async (tx) => {
        const created = await tx.ga4PropertyTarget.create({
          data: {
            projectId,
            propertyId: data.target.propertyId,
            canonicalHostName: data.target.canonicalHostName,
            displayName: data.target.displayName ?? null,
          },
        });

        await tx.eventLog.create({
          data: {
            eventType: "GA4_PROPERTY_TARGET_CREATED",
            entityType: "ga4PropertyTarget",
            entityId: created.id,
            actor: "system",
            projectId,
            details: {
              propertyId: data.target.propertyId,
              canonicalHostName: data.target.canonicalHostName,
            },
          },
        });

        return created;
      });
      targetCreated = true;
    }

    // 5. Replay gate: check if this captureRef already produced observations for this target
    const existingCapture = await prisma.ga4PageObservation.findFirst({
      where: {
        projectId,
        ga4PropertyTargetId: target.id,
        captureRef: data.captureRef,
      },
      select: { id: true },
    });

    if (existingCapture) {
      // Replay detected — skip silently, no fake events
      return successResponse({
        replaySkipped: true,
        captureRef: data.captureRef,
        targetId: target.id,
        targetCreated,
        message: "captureRef already processed for this target",
      });
    }

    // 6. Atomic write: observations + breakdowns + EventLog
    const result = await prisma.$transaction(async (tx) => {
      const createdObservations: { id: string; baseIndex: number }[] = [];

      for (let i = 0; i < normalized.baseObservations.length; i++) {
        const obs = normalized.baseObservations[i];
        const row = await tx.ga4PageObservation.create({
          data: {
            projectId,
            ga4PropertyTargetId: target!.id,
            captureRef: data.captureRef,
            hostName: obs.hostName,
            pagePath: obs.pagePath,
            reportingDate: obs.reportingDate,
            capturedAt,
            sessions: obs.sessions,
            engagedSessions: obs.engagedSessions,
            activeUsers: obs.activeUsers,
            rawPayload: obs.rawPayload as Prisma.InputJsonValue,
          },
        });
        createdObservations.push({ id: row.id, baseIndex: i });
      }

      // Create breakdown rows linked to their parent observations
      for (const group of normalized.breakdowns) {
        const parent = createdObservations.find(
          (o) => o.baseIndex === group.baseIndex
        );
        if (!parent) {
          throw new Error(
            `No parent observation found for breakdown baseIndex ${group.baseIndex}`
          );
        }

        if (group.rows.length > 0) {
          await tx.ga4PageBreakdown.createMany({
            data: group.rows.map((bd) => ({
              projectId,
              ga4PageObservationId: parent.id,
              breakdownKind: bd.breakdownKind,
              breakdownSignature: bd.breakdownSignature,
              deviceCategory: bd.deviceCategory,
              sessionManualSource: bd.sessionManualSource,
              sessionManualMedium: bd.sessionManualMedium,
              sessionManualCampaignName: bd.sessionManualCampaignName,
              sessions: bd.sessions,
              engagedSessions: bd.engagedSessions,
              activeUsers: bd.activeUsers,
              rawPayload: bd.rawPayload as Prisma.InputJsonValue,
            })),
          });
        }
      }

      // EventLog
      await tx.eventLog.create({
        data: {
          eventType: "GA4_PAGE_CAPTURE_RECORDED",
          entityType: "ga4PageObservation",
          entityId: createdObservations[0].id,
          actor: "system",
          projectId,
          details: {
            targetId: target!.id,
            captureRef: data.captureRef,
            observationCount: createdObservations.length,
            breakdownGroupCount: normalized.breakdowns.length,
            targetCreated,
          },
        },
      });

      return createdObservations;
    });

    // 7. Return 201
    return createdResponse({
      observationCount: result.length,
      observationIds: result.map((o) => o.id),
      targetId: target.id,
      targetCreated,
      captureRef: data.captureRef,
      capturedAt: capturedAt.toISOString(),
    });
  } catch (err) {
    console.error("POST /api/owned-performance/ga4/ingest error:", err);
    return serverError();
  }
}
