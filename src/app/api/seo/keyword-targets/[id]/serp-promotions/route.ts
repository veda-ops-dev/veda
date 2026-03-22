/**
 * GET /api/seo/keyword-targets/:id/serp-promotions — SERP Promotions v1
 *
 * Composite read-only endpoint. Extracts featured snippet owner, video carousel
 * occupants, Reddit/forum presence, and local pack presence from existing
 * SERPSnapshot rawPayload data. Compute-on-read only.
 *
 * Grounded by:
 * - docs/systems/veda/search-intelligence/serp-promotions-judgment.md
 *
 * Isolation:  resolveProjectId(request) — headers/cookie/default.
 * Ordering:   snapshots loaded capturedAt DESC, id DESC (most recent first).
 * No writes.  No EventLog. Read-only surface.
 */
import { NextRequest } from "next/server";
import { Prisma } from "@prisma/client";
import { prisma } from "@/lib/prisma";
import { badRequest, notFound, serverError, successResponse } from "@/lib/api-response";
import { resolveProjectId } from "@/lib/project";
import { buildSerpPromotions } from "@/lib/seo/serp-promotions";
import { UUID_RE } from "@/lib/constants";

// =============================================================================
// Constants
// =============================================================================

const SNAPSHOT_LIMIT_MIN = 1;
const SNAPSHOT_LIMIT_MAX = 20;
const SNAPSHOT_LIMIT_DEFAULT = 1;
const WINDOW_DAYS_MIN = 1;
const WINDOW_DAYS_MAX = 365;

// =============================================================================
// Params promise compat (Next.js 15+)
// =============================================================================

type RouteParams = { id: string };

function isPromiseLike<T>(v: unknown): v is Promise<T> {
  return !!v && typeof (v as Record<string, unknown>).then === "function";
}

// =============================================================================
// Query param parsers
// =============================================================================

function parseSnapshotLimit(
  sp: URLSearchParams
): { snapshotLimit: number } | { error: string } {
  const raw = sp.get("snapshotLimit");
  if (raw === null) return { snapshotLimit: SNAPSHOT_LIMIT_DEFAULT };
  if (!/^\d+$/.test(raw)) return { error: "snapshotLimit must be an integer" };
  const n = parseInt(raw, 10);
  if (n < SNAPSHOT_LIMIT_MIN) return { error: `snapshotLimit must be >= ${SNAPSHOT_LIMIT_MIN}` };
  if (n > SNAPSHOT_LIMIT_MAX) return { error: `snapshotLimit must be <= ${SNAPSHOT_LIMIT_MAX}` };
  return { snapshotLimit: n };
}

function parseWindowDays(
  sp: URLSearchParams
): { windowDays: number | null } | { error: string } {
  const raw = sp.get("windowDays");
  if (raw === null) return { windowDays: null };
  if (!/^\d+$/.test(raw)) return { error: "windowDays must be an integer" };
  const n = parseInt(raw, 10);
  if (n < WINDOW_DAYS_MIN) return { error: `windowDays must be >= ${WINDOW_DAYS_MIN}` };
  if (n > WINDOW_DAYS_MAX) return { error: `windowDays must be <= ${WINDOW_DAYS_MAX}` };
  return { windowDays: n };
}

// =============================================================================
// GET /api/seo/keyword-targets/:id/serp-promotions
// =============================================================================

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

    // ── Parse query params ────────────────────────────────────────────────────
    const sp = request.nextUrl.searchParams;

    const limitResult = parseSnapshotLimit(sp);
    if ("error" in limitResult) return badRequest(limitResult.error);
    const snapshotLimit = limitResult.snapshotLimit;

    const windowResult = parseWindowDays(sp);
    if ("error" in windowResult) return badRequest(windowResult.error);
    const windowDays = windowResult.windowDays;

    // ── Resolve KeywordTarget (project-scoped; 404 non-disclosure) ────────────
    const keywordTarget = await prisma.keywordTarget.findUnique({
      where: { id },
      select: { id: true, projectId: true, query: true, locale: true, device: true },
    });

    if (!keywordTarget || keywordTarget.projectId !== projectId) {
      return notFound("KeywordTarget not found");
    }

    const { query, locale, device } = keywordTarget;

    // ── Build where clause ────────────────────────────────────────────────────
    const requestTime = new Date();
    const where: Prisma.SERPSnapshotWhereInput = {
      projectId,
      query,
      locale,
      device,
      ...(windowDays !== null
        ? { capturedAt: { gte: new Date(requestTime.getTime() - windowDays * 86_400_000) } }
        : {}),
    };

    // ── Load bounded snapshots (capturedAt DESC, id DESC) ─────────────────────
    const rawSnapshots = await prisma.sERPSnapshot.findMany({
      where,
      orderBy: [{ capturedAt: "desc" }, { id: "desc" }],
      take: snapshotLimit,
      select: {
        id: true,
        capturedAt: true,
        rawPayload: true,
      },
    });

    // ── Delegate to pure library ──────────────────────────────────────────────
    const result = buildSerpPromotions({
      keywordTargetId: id,
      query,
      locale,
      device,
      snapshots: rawSnapshots.map((s) => ({
        id: s.id,
        capturedAt: s.capturedAt.toISOString(),
        rawPayload: s.rawPayload,
      })),
    });

    return successResponse(result);
  } catch (err) {
    console.error("GET /api/seo/keyword-targets/:id/serp-promotions error:", err);
    return serverError();
  }
}
