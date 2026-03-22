/**
 * GET /api/seo/youtube/targets/:id/result-type-composition
 *
 * Shows the mix of result types for a target over a bounded recent snapshot window.
 *
 * Query params:
 *   snapshotLimit — integer 1-20, default 5. Bounds how many recent snapshots are included.
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Ordering:   composition by count desc, elementType asc (deterministic).
 * No writes.  No EventLog. Read-only surface.
 */
import { NextRequest } from "next/server";
import { prisma } from "@/lib/prisma";
import { badRequest, notFound, serverError, successResponse } from "@/lib/api-response";
import { resolveProjectId } from "@/lib/project";
import { computeResultTypeComposition } from "@/lib/seo/youtube/yt-read-surfaces";
import { UUID_RE } from "@/lib/constants";

const SNAPSHOT_LIMIT_DEFAULT = 5;
const SNAPSHOT_LIMIT_MIN = 1;
const SNAPSHOT_LIMIT_MAX = 20;

type RouteParams = { id: string };

function isPromiseLike<T>(v: unknown): v is Promise<T> {
  return !!v && typeof (v as Record<string, unknown>).then === "function";
}

function parseSnapshotLimit(
  sp: URLSearchParams
): { snapshotLimit: number } | { error: string } {
  const raw = sp.get("snapshotLimit");
  if (raw === null) return { snapshotLimit: SNAPSHOT_LIMIT_DEFAULT };
  if (!/^\d+$/.test(raw)) return { error: "snapshotLimit must be a positive integer" };
  const n = parseInt(raw, 10);
  if (n < SNAPSHOT_LIMIT_MIN) return { error: `snapshotLimit must be >= ${SNAPSHOT_LIMIT_MIN}` };
  if (n > SNAPSHOT_LIMIT_MAX) return { error: `snapshotLimit must be <= ${SNAPSHOT_LIMIT_MAX}` };
  return { snapshotLimit: n };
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

    const sp = new URL(request.url).searchParams;
    const limitResult = parseSnapshotLimit(sp);
    if ("error" in limitResult) return badRequest(limitResult.error);
    const snapshotLimit = limitResult.snapshotLimit;

    // Resolve YtSearchTarget (project-scoped; 404 non-disclosure)
    const target = await prisma.ytSearchTarget.findUnique({
      where: { id },
      select: { id: true, projectId: true },
    });

    if (!target || target.projectId !== projectId) {
      return notFound("YtSearchTarget not found");
    }

    // Load recent N snapshots (most recent first, take snapshotLimit)
    const snapshots = await prisma.ytSearchSnapshot.findMany({
      where: { projectId, ytSearchTargetId: target.id },
      orderBy: [{ capturedAt: "desc" }, { id: "desc" }],
      take: snapshotLimit,
      select: { id: true },
    });

    const snapshotIds = snapshots.map((s) => s.id);

    // Load all elements for those snapshots
    const elements = snapshotIds.length > 0
      ? await prisma.ytSearchElement.findMany({
          where: { snapshotId: { in: snapshotIds }, projectId },
          select: {
            elementType: true,
            rankAbsolute: true,
            channelId: true,
            videoId: true,
            observedPublishedAt: true,
            snapshotId: true,
          },
        })
      : [];

    const result = computeResultTypeComposition({
      snapshotCount: snapshots.length,
      snapshotLimit,
      elements: elements.map((el) => ({
        elementType: el.elementType,
        rankAbsolute: el.rankAbsolute,
        channelId: el.channelId,
        videoId: el.videoId,
        observedPublishedAt: el.observedPublishedAt?.toISOString() ?? null,
        snapshotId: el.snapshotId,
      })),
    });

    return successResponse(result);
  } catch (err) {
    console.error(
      "GET /api/seo/youtube/targets/:id/result-type-composition error:",
      err
    );
    return serverError();
  }
}
