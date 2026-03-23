/**
 * GET /api/owned-performance/search-console/targets/:id/indexation-summary
 *
 * Property-level indexation eligibility summary over existing ScUrlInspection rows.
 * Returns bounded summary of latest-known inspection states per URL.
 *
 * Grounded by:
 * - docs/systems/veda/crawl-indexation/overview.md
 * - docs/systems/veda/crawl-indexation/crawl-indexation-implementation-plan.md
 *
 * Source honesty: this is NOT a site-wide crawl inventory.
 * It reflects only URLs that have been submitted through the URL Inspection API
 * and captured via the existing inspect ingest route.
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Dedup:      latest inspection per inspectedUrl by capturedAt/id.
 * Ordering:   deterministic with explicit tie-breakers throughout.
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
  dedupInspectionsByLatestCapture,
  computeIndexationSummary,
} from "@/lib/owned-performance/search-console/sc-indexation-surfaces";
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

    // Fetch all inspections for this target
    const rawInspections = await prisma.scUrlInspection.findMany({
      where: {
        projectId,
        scPropertyTargetId: target.id,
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

    // Dedup to latest inspection per URL
    const deduped = dedupInspectionsByLatestCapture(inspections);

    // Compute summary via pure library
    const result = computeIndexationSummary(
      {
        id: target.id,
        siteUrl: target.siteUrl,
        propertyType: target.propertyType,
        displayName: target.displayName,
        isActive: target.isActive,
      },
      deduped
    );

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/owned-performance/search-console/targets/:id/indexation-summary error:",
      err
    );
    return serverError();
  }
}
