# GA4 Schema Judgment

## Purpose

This document pins the minimum justified GA4 schema posture for the owned-performance lane.

It exists to answer:

```text
Given the current doctrine, proving-surface evidence, and first GA4 API slices,
what is the narrowest v1 schema shape that VEDA can justify without turning into analytics swamp?
```

This is a schema-decision artifact.
It is not a migration.
It is not route code.
It is not permission to add speculative fields.

If this document conflicts with higher-order truth, the higher-order truth wins and this doc must be updated.

---

## Authority and Inputs

Read this under:
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/architecture/veda/SCHEMA-REFERENCE.md`
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/overview.md`
- `docs/systems/veda/owned-performance/observatory-model.md`
- `docs/systems/veda/owned-performance/ingest-discipline.md`
- `docs/systems/veda/owned-performance/validation-doctrine.md`
- `docs/systems/veda/owned-performance/ga4-research-brief.md`
- `docs/systems/veda/owned-performance/ga4-proving-surface-findings.md`

This judgment is grounded by real property/API evidence from the bounded proving surface.

---

## Current Judgment Summary

The correct v1 GA4 model is a **three-table minimum shape**:

1. **`Ga4PropertyTarget`** - governance/config row for a project-scoped GA4 property surface
2. **`Ga4PageObservation`** - immutable page-level daily observation row
3. **`Ga4PageBreakdown`** - optional dimension-slice row linked to a base observation

The narrow justified v1 observation floor is:
- `propertyId`
- `hostName`
- `pagePath`
- `reportingDate`
- `sessions`
- `engagedSessions`
- `activeUsers`
- `capturedAt`
- `captureRef`
- `rawPayload`

The narrow justified v1 breakdowns are:
- `deviceCategory`
- manual session attribution (`sessionManualSource`, `sessionManualMedium`, `sessionManualCampaignName`)

The critical judgment is:

```text
page × host × reportingDate is the v1 floor
source/campaign is not the v1 floor
```

Manual attribution is real and queryable, but still mixed with `(not set)` heavily enough that it should not become the primary identity or uniqueness anchor.

---

## Why This Shape Wins

The current proving/API evidence established the following:

- `hostName` and `pagePath` are queryable and useful
- live production traffic appears under `www.vedaops.dev`
- local proving traffic appears under `localhost`
- route-level observations for `/`, `/about`, `/contact` are clean
- manual session attribution is recoverable through the API
- the same property still emits meaningful `(not set)` attribution rows
- `deviceCategory` works as a compatible breakdown dimension

That supports a model where:
- page/day observation is the stable core
- hostname is first-class, not an afterthought
- device and manual attribution live in a subordinate breakdown layer
- raw evidence is preserved so future interpretation does not hallucinate certainty

---

## Table 1 - `Ga4PropertyTarget`

### Role

Governance/config surface for a project-scoped GA4 property.

This row defines:
- which project owns the property relationship
- which GA4 property is being observed
- which hostname is the canonical production hostname for the target
- whether the target is active for ingest

### Minimum Fields

- `id`
- `projectId`
- `propertyId` - store as `String`, not numeric-only type
- `canonicalHostName`
- `displayName` - nullable
- `isActive` - default `true`
- `createdAt`
- `updatedAt`

### Uniqueness

```text
@@unique([projectId, propertyId, canonicalHostName])
```

### Why `propertyId` as `String`

GA4 property IDs are numeric in practice, but they are external identifiers.
Keeping them as strings avoids pointless type churn and keeps the schema boring.

### Why `canonicalHostName`

Hostname/environment separation is real.
The proving surface already demonstrated:
- `www.vedaops.dev` = production surface
- `localhost` = local proving-only surface

That means hostname must be governed, not inferred later by vibes.

### Why `isActive` defaults to `true`

A newly created target should be active by default.
An operator can deactivate it explicitly.
No need for a separate activation step on creation.

---

## Table 2 - `Ga4PageObservation`

### Role

Immutable base observation row for a single:
- project
- property target
- hostname
- page path
- reporting date
- capture execution

This is the v1 observation floor.

### Minimum Fields

- `id`
- `projectId` - denormalized for project-scoped reads
- `ga4PropertyTargetId`
- `captureRef`
- `hostName`
- `pagePath` - normalized at ingest boundary (see normalization posture below)
- `reportingDate` - stored as `String` in `YYYYMMDD` format (see reportingDate posture below)
- `capturedAt` - VEDA server time when the API slice was stored
- `sessions`
- `engagedSessions`
- `activeUsers`
- `rawPayload`
- `createdAt`

### Uniqueness

```text
@@unique([projectId, ga4PropertyTargetId, hostName, pagePath, reportingDate, captureRef])
```

### Indexes

At minimum:

```text
@@index([projectId, reportingDate])
@@index([projectId, hostName, pagePath, reportingDate])
@@index([ga4PropertyTargetId, capturedAt])
@@index([projectId, ga4PropertyTargetId, reportingDate])
```

### Why `captureRef`

VEDA needs a stable idempotency/replay handle for one ingest execution.

`captureRef` is the request-level replay boundary.
That means:
- replaying the same logical ingest under the same `captureRef` should not duplicate rows
- re-capturing the same page/date later under a new `captureRef` should append a new observation lineage row

This preserves:
- reporting-date history
- capture-time lineage
- deterministic replay behavior

### `captureRef` format

`captureRef` is a caller-provided opaque string.

Validation rule:
- required (non-empty)
- max 255 characters
- no format restrictions beyond non-empty string

The caller may use a UUID, a timestamp-based identifier, a descriptive label, or any other stable string.
VEDA does not generate it; VEDA validates it is present and stores it.

### Why `capturedAt` is still stored

`captureRef` is the replay identity.
`capturedAt` is the time truth.
They are not the same concern.

### `reportingDate` storage posture

`reportingDate` is stored as a `String` in `YYYYMMDD` format.

This matches the GA4 Data API `date` dimension value exactly.
No timezone conversion. No DateTime parsing. No time component.

Storing as a plain string avoids:
- timezone ambiguity at the storage boundary
- implicit time-of-day invention
- unnecessary conversion between the provider's native format and a DateTime type

Comparison and range filtering work correctly on `YYYYMMDD` strings with lexicographic ordering.

### Why `hostName` + `pagePath`

For GA4, `pagePath` alone is not enough.
The API already proved that the same page paths exist under different hostnames (`www.vedaops.dev` vs `localhost`).

So the page identity posture is:

```text
hostName + normalized pagePath
```

not:

```text
pagePath alone
```

---

## Page-Path Normalization Posture

The v1 normalizer applies the following rules at the ingest boundary before persistence:

1. **Strip trailing slash** — `/about/` becomes `/about`. The root path `/` remains `/`.
2. **Lowercase** — `/About` becomes `/about`.
3. **Strip query parameters** — `/about?ref=foo` becomes `/about`.

These rules are grounded in the proving surface data, where all observed paths are already clean lowercase paths without trailing slashes or query parameters.

The normalizer must not:
- collapse locale prefixes (e.g., `/en/about` and `/fr/about` remain distinct)
- strip path fragments beyond query parameters
- invent canonicalization rules not justified by observed data

If larger properties reveal `pagePath` shapes that require additional normalization, the rules should be extended explicitly at that time.

---

## Hostname Mismatch Posture

If a target's `canonicalHostName` is `www.vedaops.dev` and ingest receives rows with a different hostname (e.g., `localhost`, a staging hostname, or a preview hostname), the v1 implementation must **store the observation honestly with the actual received hostname**.

It must not:
- silently rewrite the hostname to match the target's canonical hostname
- silently discard the observation

This preserves data honesty. The operator can later filter or separate observations by hostname in read surfaces.

The `canonicalHostName` on `Ga4PropertyTarget` declares operator intent about which hostname represents production.
It does not act as a filter gate at ingest time in v1.

---

## Table 3 - `Ga4PageBreakdown`

### Role

Optional subordinate slice rows linked to a base page observation.

This table exists so VEDA can record justified breakdowns without polluting the base observation identity.

### Minimum Fields

- `id`
- `projectId` - denormalized
- `ga4PageObservationId`
- `breakdownKind`
- `breakdownSignature`
- `deviceCategory` - nullable
- `sessionManualSource` - nullable
- `sessionManualMedium` - nullable
- `sessionManualCampaignName` - nullable
- `sessions`
- `engagedSessions`
- `activeUsers`
- `rawPayload`
- `createdAt`

### Uniqueness

```text
@@unique([ga4PageObservationId, breakdownKind, breakdownSignature])
```

### Why `breakdownKind` as `String`

Use a plain string, not a Prisma enum.

Expected v1 values:
- `device_category`
- `manual_session_attribution`

But keeping the field as a string avoids migration churn if a later justified breakdown kind is added.

### Why `breakdownSignature`

It provides a stable uniqueness anchor for a breakdown row without turning the uniqueness key into a nullable-column swamp.

Examples:
- `device_category:desktop`
- `manual_session_attribution:test|manual|ga4_proving_clean`
- `manual_session_attribution:(not set)|(not set)|(not set)`

---

## Promoted Fields vs Raw Evidence

### Base observation promoted fields

Promote only:
- `hostName`
- `pagePath`
- `reportingDate`
- `sessions`
- `engagedSessions`
- `activeUsers`
- `capturedAt`
- `captureRef`

### Breakdown promoted fields

Promote only:
- `breakdownKind`
- `deviceCategory`
- `sessionManualSource`
- `sessionManualMedium`
- `sessionManualCampaignName`
- metric trio (`sessions`, `engagedSessions`, `activeUsers`)

### Raw evidence posture

Store raw row-level evidence on both:
- base observations
- breakdown rows

Do not depend only on promoted fields.
The raw evidence is the honesty layer.

---

## What Is In the v1 Floor

The v1 floor is:
- page/day observation
- hostname-aware identity
- metric trio: `sessions`, `engagedSessions`, `activeUsers`
- append-friendly capture lineage through `captureRef`
- optional breakdown support for device/manual attribution

---

## What Is Explicitly Not in the v1 Floor

Do not add the following to the v1 core observation identity:
- `deviceCategory`
- `sessionManualSource`
- `sessionManualMedium`
- `sessionManualCampaignName`
- geography
- page title
- referrer detail
- conversions / leads / revenue
- event counts as a primary truth metric
- Search Console fields

These are either:
- subordinate breakdowns
- later expansions
- or out of scope

---

## Canonical Hostname Posture

For the proving property, the current canonical production hostname is:

```text
www.vedaops.dev
```

`localhost` is real observed traffic, but it is local proving-only traffic.
It must not be merged into the production canonical host.

This does **not** mean every future project must use `www`.
It means every future target must declare its canonical production hostname explicitly.

---

## Manual Attribution Judgment

Manual session attribution is now proven enough to keep.
It is **not** proven enough to become the base observation identity.

So the judgment is:

```text
manual attribution belongs in Ga4PageBreakdown, not Ga4PageObservation uniqueness
```

That keeps the observation floor stable while preserving useful attribution evidence.

---

## Route Posture

The minimum route surface for v1 is:

- one operator-triggered ingest route
- no public read routes yet

Suggested shape:

```text
POST /api/owned-performance/ga4/ingest
```

Request posture:
- project-scoped
- property-target scoped
- operator-triggered
- explicit `captureRef`
- explicit date range or reporting-date slice

Do not design read routes until the observation floor is hammer-valid.

---

## EventLog Posture

At minimum, the implementation should emit events for:
- target creation (if target auto-create is allowed)
- observation capture recorded
- replay skip is handled as an idempotent 200 response with `replaySkipped: true` and no additional EventLog row

Write behavior should remain atomic with EventLog.

---

## Final Judgment

The correct v1 GA4 schema is:

```text
Ga4PropertyTarget
Ga4PageObservation
Ga4PageBreakdown
```

with this governing rule:

```text
page/day/host is the floor
breakdowns hang off the floor
```

That is small enough to stay honest, useful enough to implement, and boring enough not to become cursed lasagna.

