/**
 * GET /api/seo/youtube/targets/:id/overview
 *
 * Target overview read surface for YouTube Search Observatory.
 * Returns target metadata, latest snapshot metadata, recent snapshot count,
 * top result types, top channels, and freshness summary.
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Ordering:   elements loaded by rankAbsolute ASC (deterministic).
 * No writes.  No EventLog. Read-only surface.
 */
import { NextRequest } from "next/server";
import { prisma } from "@/lib/prisma";
import { badRequest, notFound, serverError, successResponse } from "@/lib/api-response";
import { resolveProjectId } from "@/lib/project";
import { computeYtOverview } from "@/lib/seo/youtube/yt-read-surfaces";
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
      select: {
        id: true,
        projectId: true,
        query: true,
        locale: true,
        device: true,
        locationCode: true,
        createdAt: true,
      },
    });

    if (!target || target.projectId !== projectId) {
      return notFound("YtSearchTarget not found");
    }

    // Count recent snapshots for this target
    const recentSnapshotCount = await prisma.ytSearchSnapshot.count({
      where: { projectId, ytSearchTargetId: target.id },
    });

    // Load latest snapshot
    const latestSnapshot = await prisma.ytSearchSnapshot.findFirst({
      where: { projectId, ytSearchTargetId: target.id },
      orderBy: [{ capturedAt: "desc" }, { id: "desc" }],
      select: {
        id: true,
        capturedAt: true,
        validAt: true,
        itemsCount: true,
        source: true,
        itemTypes: true,
      },
    });

    // Load elements for latest snapshot
    let latestElements: Array<{
      elementType: string;
      rankAbsolute: number;
      channelId: string | null;
      videoId: string | null;
      observedPublishedAt: Date | null;
    }> = [];

    if (latestSnapshot) {
      latestElements = await prisma.ytSearchElement.findMany({
        where: { snapshotId: latestSnapshot.id, projectId },
        orderBy: [{ rankAbsolute: "asc" }],
        select: {
          elementType: true,
          rankAbsolute: true,
          channelId: true,
          videoId: true,
          observedPublishedAt: true,
        },
      });
    }

    // Delegate to pure library
    const overview = computeYtOverview({
      target: {
        id: target.id,
        query: target.query,
        locale: target.locale,
        device: target.device,
        locationCode: target.locationCode,
        createdAt: target.createdAt.toISOString(),
      },
      recentSnapshotCount,
      latestSnapshot: latestSnapshot
        ? {
            id: latestSnapshot.id,
            capturedAt: latestSnapshot.capturedAt.toISOString(),
            validAt: latestSnapshot.validAt?.toISOString() ?? null,
            itemsCount: latestSnapshot.itemsCount,
            source: latestSnapshot.source,
            itemTypes: latestSnapshot.itemTypes,
          }
        : null,
      latestElements: latestElements.map((el) => ({
        elementType: el.elementType,
        rankAbsolute: el.rankAbsolute,
        channelId: el.channelId,
        videoId: el.videoId,
        observedPublishedAt: el.observedPublishedAt?.toISOString() ?? null,
        snapshotId: latestSnapshot?.id ?? "",
      })),
    });

    return successResponse(overview);
  } catch (err) {
    console.error("GET /api/seo/youtube/targets/:id/overview error:", err);
    return serverError();
  }
}
