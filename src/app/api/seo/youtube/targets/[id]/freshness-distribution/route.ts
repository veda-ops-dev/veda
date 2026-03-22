/**
 * GET /api/seo/youtube/targets/:id/freshness-distribution
 *
 * Shows how fresh or stale the observed results are for the latest snapshot.
 * Computes recency buckets from observedPublishedAt relative to snapshot capturedAt.
 * Only applies to elements where observedPublishedAt is not null.
 * Honestly reports unknown/null publication times separately.
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Ordering:   buckets in fixed chronological order (last24h → older).
 * No writes.  No EventLog. Read-only surface.
 */
import { NextRequest } from "next/server";
import { prisma } from "@/lib/prisma";
import { badRequest, notFound, serverError, successResponse } from "@/lib/api-response";
import { resolveProjectId } from "@/lib/project";
import { computeFreshnessDistribution } from "@/lib/seo/youtube/yt-read-surfaces";
import { UUID_RE } from "@/lib/constants";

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

    const resolvedParams = isPromiseLike<RouteParams>(params) ? await params : params;
    const id = resolvedParams?.id;

    if (!id || !UUID_RE.test(id)) {
      return badRequest("id must be a valid UUID");
    }

    // Resolve YtSearchTarget (project-scoped; 404 non-disclosure)
    const target = await prisma.ytSearchTarget.findUnique({
      where: { id },
      select: { id: true, projectId: true },
    });

    if (!target || target.projectId !== projectId) {
      return notFound("YtSearchTarget not found");
    }

    // Load latest snapshot
    const latestSnapshot = await prisma.ytSearchSnapshot.findFirst({
      where: { projectId, ytSearchTargetId: target.id },
      orderBy: [{ capturedAt: "desc" }, { id: "desc" }],
      select: { id: true, capturedAt: true },
    });

    if (!latestSnapshot) {
      return successResponse({
        snapshotId: null,
        snapshotCapturedAt: null,
        totalElements: 0,
        withPublishedAt: 0,
        withoutPublishedAt: 0,
        buckets: [],
        meta: {
          surface: "yt-freshness-distribution",
          basedOnLatestSnapshot: true,
          bucketBasis: "age relative to snapshot capturedAt",
        },
      });
    }

    // Load elements for latest snapshot
    const elements = await prisma.ytSearchElement.findMany({
      where: { snapshotId: latestSnapshot.id, projectId },
      orderBy: [{ rankAbsolute: "asc" }],
      select: {
        elementType: true,
        observedPublishedAt: true,
      },
    });

    const result = computeFreshnessDistribution({
      snapshotId: latestSnapshot.id,
      snapshotCapturedAt: latestSnapshot.capturedAt.toISOString(),
      elements: elements.map((el) => ({
        elementType: el.elementType,
        observedPublishedAt: el.observedPublishedAt?.toISOString() ?? null,
      })),
    });

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/seo/youtube/targets/:id/freshness-distribution error:",
      err
    );
    return serverError();
  }
}
