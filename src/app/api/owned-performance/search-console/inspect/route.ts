/**
 * POST /api/owned-performance/search-console/inspect — SC URL Inspection v1 ingest
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/search-console-schema-judgment.md
 * - docs/systems/veda/owned-performance/search-console-implementation-plan.md
 * - docs/systems/veda/owned-performance/search-console-ingest-discipline.md
 *
 * Behavior:
 * 1. Resolve projectId strictly (no fallback)
 * 2. Validate request body with Zod .strict()
 * 3. Run pure normalizer (field extraction, validation)
 * 4. Find-or-create ScPropertyTarget; emit SC_PROPERTY_TARGET_CREATED if created
 * 5. captureRef replay gate: if this captureRef already exists for this target, skip
 * 6. Single transaction: inspections + EventLog
 * 7. Return 201 with inspection count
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
import { ScInspectionIngestSchema } from "@/lib/schemas/sc-ingest";
import { formatZodErrors } from "@/lib/zod-helpers";
import { normalizeScInspections } from "@/lib/owned-performance/search-console/normalize-sc-inspection";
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

    const parsed = ScInspectionIngestSchema.safeParse(body);
    if (!parsed.success) {
      return badRequest("Validation failed", formatZodErrors(parsed.error));
    }

    const data = parsed.data;

    // 3. Normalize via pure library
    let normalized;
    try {
      normalized = normalizeScInspections(data.inspections);
    } catch (err) {
      const msg =
        err instanceof Error ? err.message : "Normalization failed";
      return badRequest(msg);
    }

    const capturedAt = new Date();

    // 4. Find-or-create target
    let target = await prisma.scPropertyTarget.findUnique({
      where: {
        projectId_siteUrl: {
          projectId,
          siteUrl: data.target.siteUrl,
        },
      },
    });

    let targetCreated = false;
    if (!target) {
      target = await prisma.$transaction(async (tx) => {
        const created = await tx.scPropertyTarget.create({
          data: {
            projectId,
            siteUrl: data.target.siteUrl,
            propertyType: data.target.propertyType,
            displayName: data.target.displayName ?? null,
          },
        });

        await tx.eventLog.create({
          data: {
            eventType: "SC_PROPERTY_TARGET_CREATED",
            entityType: "scPropertyTarget",
            entityId: created.id,
            actor: "system",
            projectId,
            details: {
              siteUrl: data.target.siteUrl,
              propertyType: data.target.propertyType,
            },
          },
        });

        return created;
      });
      targetCreated = true;
    }

    // 5. Replay gate: check if this captureRef already produced inspections for this target
    const existingCapture = await prisma.scUrlInspection.findFirst({
      where: {
        projectId,
        scPropertyTargetId: target.id,
        captureRef: data.captureRef,
      },
      select: { id: true },
    });

    if (existingCapture) {
      return successResponse({
        replaySkipped: true,
        captureRef: data.captureRef,
        targetId: target.id,
        targetCreated,
        message: "captureRef already processed for this target",
      });
    }

    // 6. Atomic write: inspections + EventLog
    const result = await prisma.$transaction(async (tx) => {
      const createdInspections: { id: string }[] = [];

      for (const insp of normalized) {
        const row = await tx.scUrlInspection.create({
          data: {
            projectId,
            scPropertyTargetId: target!.id,
            captureRef: data.captureRef,
            inspectedUrl: insp.inspectedUrl,
            capturedAt,
            verdict: insp.verdict,
            coverageState: insp.coverageState,
            robotsTxtState: insp.robotsTxtState,
            indexingState: insp.indexingState,
            pageFetchState: insp.pageFetchState,
            googleCanonical: insp.googleCanonical,
            userCanonical: insp.userCanonical,
            lastCrawlTime: insp.lastCrawlTime,
            crawledAs: insp.crawledAs,
            rawPayload: insp.rawPayload as Prisma.InputJsonValue,
          },
        });
        createdInspections.push({ id: row.id });
      }

      // EventLog
      await tx.eventLog.create({
        data: {
          eventType: "SC_URL_INSPECTION_RECORDED",
          entityType: "scUrlInspection",
          entityId: createdInspections[0].id,
          actor: "system",
          projectId,
          details: {
            targetId: target!.id,
            captureRef: data.captureRef,
            inspectionCount: createdInspections.length,
            targetCreated,
          },
        },
      });

      return createdInspections;
    });

    // 7. Return 201
    return createdResponse({
      inspectionCount: result.length,
      inspectionIds: result.map((o) => o.id),
      targetId: target.id,
      targetCreated,
      captureRef: data.captureRef,
      capturedAt: capturedAt.toISOString(),
    });
  } catch (err) {
    console.error(
      "POST /api/owned-performance/search-console/inspect error:",
      err
    );
    return serverError();
  }
}
