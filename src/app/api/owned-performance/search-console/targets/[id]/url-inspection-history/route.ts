/**
 * GET /api/owned-performance/search-console/targets/:id/url-inspection-history
 *
 * Per-URL inspection history with state-change detection.
 * Returns point-in-time inspection timeline for a single URL.
 *
 * Required query param: url (URL-encoded inspected URL)
 * Optional query param: limit (1–100, default 50)
 *
 * Grounded by:
 * - docs/systems/veda/crawl-indexation/overview.md
 * - docs/systems/veda/crawl-indexation/crawl-indexation-implementation-plan.md
 *
 * Source honesty: this is NOT a crawl history.
 * It reflects only URL Inspection observations that have been captured.
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Ordering:   capturedAt DESC, id DESC (newest first). State changes chronological.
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
import { assembleInspectionHistory } from "@/lib/owned-performance/search-console/sc-indexation-surfaces";
import type { ScInspectionRow } from "@/lib/owned-performance/search-console/sc-indexation-surfaces";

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

    // Parse required query param: url
    const searchParams = request.nextUrl.searchParams;
    const url = searchParams.get("url");
    if (!url || url.trim() === "") {
      return badRequest("url query parameter is required");
    }

    // Parse optional limit
    const limitRaw = searchParams.get("limit");
    let limit = 50;
    if (limitRaw !== null) {
      limit = parseInt(limitRaw, 10);
      if (isNaN(limit) || limit < 1 || limit > 100) {
        return badRequest("limit must be an integer between 1 and 100");
      }
    }

    // Resolve target with project-scoped non-disclosure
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

    // Fetch all inspections for this URL within this target
    const rawInspections = await prisma.scUrlInspection.findMany({
      where: {
        projectId,
        scPropertyTargetId: target.id,
        inspectedUrl: url,
      },
      select: {
        id: true,
        inspectedUrl: true,
        capturedAt: true,
        captureRef: true,
        verdict: true,
        coverageState: true,
        robotsTxtState: true,
        indexingState: true,
        pageFetchState: true,
        googleCanonical: true,
        userCanonical: true,
        lastCrawlTime: true,
        crawledAs: true,
      },
      orderBy: [{ capturedAt: "asc" }, { id: "asc" }],
    });

    // Convert to library input type
    const inspections: ScInspectionRow[] = rawInspections.map((r) => ({
      ...r,
      capturedAt: r.capturedAt.toISOString(),
    }));

    // Assemble history via pure library
    const result = assembleInspectionHistory(
      {
        id: target.id,
        siteUrl: target.siteUrl,
        propertyType: target.propertyType,
        displayName: target.displayName,
        isActive: target.isActive,
      },
      url,
      inspections,
      limit
    );

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/owned-performance/search-console/targets/:id/url-inspection-history error:",
      err
    );
    return serverError();
  }
}
