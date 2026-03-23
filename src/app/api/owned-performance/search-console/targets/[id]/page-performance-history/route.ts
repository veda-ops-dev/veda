/**
 * GET /api/owned-performance/search-console/targets/:id/page-performance-history
 *
 * Bounded page-performance history over existing ScPageObservation rows.
 * Returns chronological daily series for one exact full page URL.
 *
 * Grounded by:
 * - docs/systems/veda/owned-performance/search-console-read-surfaces-judgment.md
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Dedup:      latest capturedAt per (page, reportingDate); tie-break id DESC.
 * Ordering:   reportingDate ASC.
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
  dedupPageObservationsByLatestCapture,
  computePagePerformanceHistory,
} from "@/lib/owned-performance/search-console/sc-performance-read-surfaces";
import type { ScPageObservationRow } from "@/lib/owned-performance/search-console/sc-performance-read-surfaces";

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

    const searchParams = request.nextUrl.searchParams;
    const page = searchParams.get("page");
    if (page === null || page === undefined || page.trim().length === 0) {
      return badRequest("page query parameter is required");
    }

    const windowDaysRaw = searchParams.get("windowDays");
    let windowDays = 30;
    if (windowDaysRaw !== null) {
      windowDays = parseInt(windowDaysRaw, 10);
      if (isNaN(windowDays) || windowDays < 1 || windowDays > 90) {
        return badRequest("windowDays must be an integer between 1 and 90");
      }
    }

    const target = await prisma.scPropertyTarget.findUnique({
      where: { id },
      select: {
        id: true,
        projectId: true,
        siteUrl: true,
        propertyType: true,
        displayName: true,
        isActive: true,
      },
    });

    if (!target || target.projectId !== projectId) {
      return notFound("ScPropertyTarget not found");
    }

    const now = new Date();
    const cutoff = new Date(now.getTime() - windowDays * 86_400_000);
    const cutoffStr = cutoff.toISOString().slice(0, 10);

    const rawObservations = await prisma.scPageObservation.findMany({
      where: {
        projectId,
        scPropertyTargetId: target.id,
        dataState: "final",
        page,
        reportingDate: { gte: cutoffStr },
      },
      select: {
        id: true,
        page: true,
        reportingDate: true,
        capturedAt: true,
        captureRef: true,
        clicks: true,
        impressions: true,
        ctr: true,
        position: true,
      },
      orderBy: [{ reportingDate: "asc" }, { id: "asc" }],
    });

    const observations: ScPageObservationRow[] = rawObservations.map((o) => ({
      ...o,
      capturedAt: o.capturedAt.toISOString(),
    }));

    const deduped = dedupPageObservationsByLatestCapture(observations);

    const result = computePagePerformanceHistory({
      target: {
        id: target.id,
        siteUrl: target.siteUrl,
        propertyType: target.propertyType,
        displayName: target.displayName,
        isActive: target.isActive,
      },
      page,
      observations: deduped,
      windowDays,
    });

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/owned-performance/search-console/targets/:id/page-performance-history error:",
      err
    );
    return serverError();
  }
}
