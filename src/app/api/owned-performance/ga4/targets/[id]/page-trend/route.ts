/**
 * GET /api/owned-performance/ga4/targets/:id/page-trend
 *
 * Daily series for a specific page on a GA4 property target.
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/ga4-read-surfaces-judgment.md
 *
 * Required query params: hostName, pagePath
 * Optional: windowDays (1–90, default 30)
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Dedup:      replay lineage dedup by latest capturedAt per reportingDate.
 * Ordering:   reportingDate ASC (chronological).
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
  computePageTrend,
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

    // Parse required query params
    const searchParams = request.nextUrl.searchParams;
    const hostName = searchParams.get("hostName");
    const pagePath = searchParams.get("pagePath");

    if (!hostName) {
      return badRequest("hostName query parameter is required");
    }
    if (pagePath === null || pagePath === undefined) {
      return badRequest("pagePath query parameter is required");
    }

    const windowDaysRaw = searchParams.get("windowDays");
    let windowDays = 30;
    if (windowDaysRaw !== null) {
      windowDays = parseInt(windowDaysRaw, 10);
      if (isNaN(windowDays) || windowDays < 1 || windowDays > 90) {
        return badRequest("windowDays must be an integer between 1 and 90");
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

    // Fetch observations filtered to specific page
    const rawObservations = await prisma.ga4PageObservation.findMany({
      where: {
        projectId,
        ga4PropertyTargetId: target.id,
        hostName,
        pagePath,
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

    const observations: Ga4ObservationRow[] = rawObservations.map((o) => ({
      ...o,
      capturedAt: o.capturedAt.toISOString(),
    }));

    // Dedup
    const deduped = dedupObservationsByLatestCapture(observations);

    // Delegate to pure library
    const result = computePageTrend({
      target: {
        id: target.id,
        propertyId: target.propertyId,
        canonicalHostName: target.canonicalHostName,
        displayName: target.displayName,
        isActive: target.isActive,
      },
      hostName,
      pagePath,
      observations: deduped,
    });

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/owned-performance/ga4/targets/:id/page-trend error:",
      err
    );
    return serverError();
  }
}
