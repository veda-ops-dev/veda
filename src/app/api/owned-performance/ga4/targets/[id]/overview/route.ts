/**
 * GET /api/owned-performance/ga4/targets/:id/overview
 *
 * Target overview read surface for GA4 Owned-Performance.
 * Returns summary metadata, top pages, hostname inventory, device summary.
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/ga4-read-surfaces-judgment.md
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Dedup:      replay lineage dedup by latest capturedAt per (hostName, pagePath, reportingDate).
 * Ordering:   deterministic with explicit tie-breakers.
 * No writes.  No EventLog. Read-only surface.
 */
import { NextRequest } from "next/server";
import { prisma } from "@/lib/prisma";
import {
  badRequest,
  notFound,
  serverError,
  successResponse,
} from "@/lib/api-response";
import { resolveProjectId } from "@/lib/project";
import { UUID_RE } from "@/lib/constants";
import {
  dedupObservationsByLatestCapture,
  computeTargetOverview,
} from "@/lib/owned-performance/ga4/ga4-read-surfaces";
import type { Ga4ObservationRow } from "@/lib/owned-performance/ga4/ga4-read-surfaces";

type RouteParams = { id: string };

function isPromiseLike<T>(v: unknown): v is Promise<T> {
  return !!v && typeof (v as Record<string, unknown>).then === "function";
}

export async function GET(
  request: NextRequest,
  { params }: { params: RouteParams | Promise<RouteParams> }
) {
  try {
    const { projectId, error } = await resolveProjectId(request);
    if (error) return badRequest(error);

    const resolvedParams = isPromiseLike<RouteParams>(params)
      ? await params
      : params;
    const id = resolvedParams?.id;
    if (!id || !UUID_RE.test(id)) {
      return badRequest("id must be a valid UUID");
    }

    // Parse query params
    const searchParams = request.nextUrl.searchParams;

    const windowDaysRaw = searchParams.get("windowDays");
    let windowDays = 30;
    if (windowDaysRaw !== null) {
      windowDays = parseInt(windowDaysRaw, 10);
      if (isNaN(windowDays) || windowDays < 1 || windowDays > 90) {
        return badRequest("windowDays must be an integer between 1 and 90");
      }
    }

    const pageLimitRaw = searchParams.get("pageLimit");
    let pageLimit = 20;
    if (pageLimitRaw !== null) {
      pageLimit = parseInt(pageLimitRaw, 10);
      if (isNaN(pageLimit) || pageLimit < 1 || pageLimit > 50) {
        return badRequest("pageLimit must be an integer between 1 and 50");
      }
    }

    // Resolve target with project-scoped non-disclosure
    const target = await prisma.ga4PropertyTarget.findUnique({
      where: { id },
      select: {
        id: true,
        projectId: true,
        propertyId: true,
        canonicalHostName: true,
        displayName: true,
        isActive: true,
      },
    });

    if (!target || target.projectId !== projectId) {
      return notFound("Ga4PropertyTarget not found");
    }

    // Compute cutoff date in YYYYMMDD format
    const now = new Date();
    const cutoff = new Date(now.getTime() - windowDays * 86_400_000);
    const cutoffStr = cutoff.toISOString().slice(0, 10).replace(/-/g, "");

    // Fetch all observations in window
    const rawObservations = await prisma.ga4PageObservation.findMany({
      where: {
        projectId,
        ga4PropertyTargetId: target.id,
        reportingDate: { gte: cutoffStr },
      },
      select: {
        id: true,
        hostName: true,
        pagePath: true,
        reportingDate: true,
        capturedAt: true,
        captureRef: true,
        sessions: true,
        engagedSessions: true,
        activeUsers: true,
      },
      orderBy: [{ reportingDate: "asc" }, { id: "asc" }],
    });

    // Convert to library input type
    const observations: Ga4ObservationRow[] = rawObservations.map((o) => ({
      ...o,
      capturedAt: o.capturedAt.toISOString(),
    }));

    // Dedup by latest captureRef per (hostName, pagePath, reportingDate)
    const deduped = dedupObservationsByLatestCapture(observations);
    const dedupedIds = deduped.map((o) => o.id);

    // Fetch device breakdowns for deduped observations
    const deviceBreakdowns =
      dedupedIds.length > 0
        ? await prisma.ga4PageBreakdown.findMany({
            where: {
              ga4PageObservationId: { in: dedupedIds },
              breakdownKind: "device_category",
            },
            select: {
              id: true,
              ga4PageObservationId: true,
              breakdownKind: true,
              breakdownSignature: true,
              deviceCategory: true,
              sessionManualSource: true,
              sessionManualMedium: true,
              sessionManualCampaignName: true,
              sessions: true,
              engagedSessions: true,
              activeUsers: true,
            },
          })
        : [];

    // Delegate to pure library
    const result = computeTargetOverview({
      target: {
        id: target.id,
        propertyId: target.propertyId,
        canonicalHostName: target.canonicalHostName,
        displayName: target.displayName,
        isActive: target.isActive,
      },
      observations: deduped,
      deviceBreakdowns,
      pageLimit,
    });

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/owned-performance/ga4/targets/:id/overview error:",
      err
    );
    return serverError();
  }
}
