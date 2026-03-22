# GA4 Hammer Story

## Purpose

This document defines the hammer expectations for the GA4 owned-performance v1 observation floor before implementation begins.

It exists to answer:

```text
What must be proven by deterministic local validation before the GA4 owned-performance lane is considered real?
```

This is a test-decision artifact.
It is not code.
It is not a route spec.
It is not permission to skip fixture-based validation.

If this document conflicts with the higher-order hammer doctrine, the higher-order doctrine wins.

---

## Authority and Inputs

Read this under:
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/systems/veda/owned-performance/validation-doctrine.md`
- `docs/systems/veda/owned-performance/ga4-schema-judgment.md`
- `docs/systems/veda/owned-performance/ga4-proving-surface-findings.md`

This hammer story assumes the current v1 schema judgment:
- `Ga4PropertyTarget`
- `Ga4PageObservation`
- `Ga4PageBreakdown`

---

## Core Hammer Posture

The correct hammer model for this lane is:

- **fixture-based** for GA4 provider payloads
- **operator-independent** after fixtures exist
- **deterministic** for local behavior
- **atomic** for writes + EventLog behavior
- **project-isolated** by default

The external GA4 API is not the hammer truth surface.
Captured fixture payloads are.

Live API checks are useful during proving.
They are not acceptable as the main correctness layer for the implementation.

---

## What Must Be Proven

The GA4 lane is not real until hammer proves all of the following:

1. project isolation
2. property-target integrity
3. page observation identity integrity
4. page-path normalization correctness
5. breakdown-row integrity
6. replay/idempotency behavior
7. raw evidence preservation
8. promoted field consistency
9. read/write boundary discipline
10. deterministic ordering and query behavior
11. malformed payload rejection / safe handling
12. hostname/environment honesty

---

## Test Categories

## T1. Property target governance

### T1-01 - target create succeeds
Given a valid project and property target payload,
when the target is created,
then one `Ga4PropertyTarget` row exists with the declared `propertyId` and `canonicalHostName`.
`isActive` defaults to `true`.

### T1-02 - duplicate target rejected
Given an existing target with the same:
- `projectId`
- `propertyId`
- `canonicalHostName`

when the same target is created again,
then the write is rejected or deduped consistently with the route contract.
No duplicate governance row is allowed.

### T1-03 - cross-project reuse is allowed only by explicit separate row
If the same external GA4 property were ever attached to another project,
it must still create a separate project-scoped governance row.
No cross-project target merge is allowed.

---

## T2. Base page observation ingest

### T2-01 - page observation write succeeds
Given a valid fixture with:
- `hostName`
- `pagePath`
- `reportingDate`
- metric trio
- `captureRef`

when ingest runs,
then one `Ga4PageObservation` row is created with the expected promoted fields and raw payload.

### T2-02 - base uniqueness is enforced
Given the same fixture replayed under the same:
- project
- target
- host
- page
- reporting date
- `captureRef`

then no duplicate base observation row is created.

### T2-03 - new captureRef appends history
Given the same page/date values replayed under a **new** `captureRef`,
then a new observation row is created.
This proves append-friendly history instead of silent overwrite.

### T2-04 - reportingDate and capturedAt remain distinct
Given a valid ingest,
then `reportingDate` must be a `YYYYMMDD` string matching the provider date value,
and `capturedAt` must be a server-assigned DateTime.
These must not be collapsed into one field.

### T2-05 - required metric trio present
If `sessions`, `engagedSessions`, or `activeUsers` are missing in the normalized base observation,
then ingest must reject the base row.
No partial base observation is allowed.

### T2-06 - captureRef validation
`captureRef` must be a non-empty string, max 255 characters.
An empty string or missing `captureRef` must be rejected at the request boundary.

---

## T2B. Page-path normalization

### T2B-01 - trailing slash stripped
Given a fixture with `pagePath = /about/`,
when ingest runs,
then the stored `pagePath` must be `/about`.

### T2B-02 - root path preserved
Given a fixture with `pagePath = /`,
when ingest runs,
then the stored `pagePath` must remain `/`.

### T2B-03 - case normalized to lowercase
Given a fixture with `pagePath = /About`,
when ingest runs,
then the stored `pagePath` must be `/about`.

### T2B-04 - query parameters stripped
Given a fixture with `pagePath = /contact?ref=foo`,
when ingest runs,
then the stored `pagePath` must be `/contact`.

---

## T3. Breakdown-row integrity

### T3-01 - device breakdown row writes correctly
Given a valid device-category fixture row,
when ingest runs,
then one `Ga4PageBreakdown` row is created with:
- `breakdownKind = device_category`
- expected `breakdownSignature`
- expected metric trio

### T3-02 - manual attribution breakdown row writes correctly
Given a valid manual attribution fixture row,
when ingest runs,
then one `Ga4PageBreakdown` row is created with:
- `breakdownKind = manual_session_attribution`
- expected manual source / medium / campaign fields
- expected `breakdownSignature`

### T3-03 - `(not set)` manual attribution is preserved honestly
Given a fixture row with manual attribution values as `(not set)`,
then ingest must preserve that truth exactly.
Do not coerce `(not set)` into null, empty string, or fake defaults.

### T3-04 - duplicate breakdown signature rejected
Given two rows under the same base observation with the same:
- `breakdownKind`
- `breakdownSignature`

then one must be rejected or deduped.
No duplicate breakdown row is allowed.

### T3-05 - breakdown without parent observation is impossible
A breakdown row must never exist without a valid parent `Ga4PageObservation` row.

### T3-06 - base observation with zero breakdowns succeeds
Given a valid base observation fixture with no accompanying breakdown rows,
when ingest runs,
then the base observation row is created successfully with zero breakdown rows.
An empty breakdown set is a valid observation state.

---

## T4. Hostname and environment honesty

### T4-01 - production hostname preserved
Given a production fixture using `www.vedaops.dev`,
ingest must preserve `hostName = www.vedaops.dev` exactly.

### T4-02 - localhost preserved as localhost
Given a local proving fixture using `localhost`,
ingest must preserve `hostName = localhost` exactly.

### T4-03 - hostname merge fantasy forbidden
A localhost fixture and a production fixture with the same page path and date must not collapse into the same observation row.
Hostname is part of identity.

### T4-04 - non-canonical hostname stored honestly
If a target's `canonicalHostName` is `www.vedaops.dev` and ingest receives a row with `hostName = localhost`,
the implementation must store the observation with `hostName = localhost`.
It must not silently rewrite the hostname to match the target's canonical hostname.
It must not silently discard the observation.

The `canonicalHostName` on `Ga4PropertyTarget` declares operator intent about production.
It does not act as a filter gate at ingest time in v1.

---

## T5. Project isolation

### T5-01 - reads scoped by project
A read for project A must not return observations from project B.

### T5-02 - writes scoped by project
An ingest attempt under project A must not mutate target or observation rows for project B.

### T5-03 - cross-project probe returns non-disclosing failure
When a caller tries to reference a target outside the current project scope,
the route must fail consistently with current VEDA non-disclosure posture.

---

## T6. Raw payload and promoted field consistency

### T6-01 - raw payload present on base row
Every stored base observation must preserve raw provider evidence.

### T6-02 - raw payload present on breakdown row
Every stored breakdown row must preserve raw provider evidence.

### T6-03 - promoted fields match raw evidence
If the raw payload shows:
- `hostName = www.vedaops.dev`
- `pagePath = /about`
- `sessions = 5`

then promoted fields must reflect that same truth exactly.

### T6-04 - no invented values
If the source does not provide a value, the implementation must not invent one.
This especially matters for manual attribution and optional breakdown fields.

---

## T7. Replay and idempotency behavior

### T7-01 - same captureRef replay does not duplicate
Replaying the same normalized rows under the same `captureRef` must not create duplicate base or breakdown rows.

### T7-02 - new captureRef creates new lineage row
Replaying the same provider truth under a new `captureRef` must append a new observation lineage row.

### T7-03 - replay skip must not emit any additional EventLog row
If replay is deduped/skipped, EventLog behavior must reflect replay truth honestly.
Do not emit fake fresh-write events for a skipped replay.

---

## T8. Malformed input handling

### T8-01 - missing hostName rejected
If the normalized base observation lacks `hostName`, reject ingest.

### T8-02 - missing pagePath rejected
If the normalized base observation lacks `pagePath`, reject ingest.

### T8-03 - missing reportingDate rejected
If the normalized base observation lacks `reportingDate`, reject ingest.

### T8-04 - invalid breakdownKind rejected
If a breakdown row arrives with an unsupported or malformed breakdown kind, reject the row or the whole ingest consistently with the route contract.

### T8-05 - malformed raw payload does not write partial state
If normalization or validation fails mid-ingest, no partial rows or half-written EventLog state are allowed.

---

## T9. Atomicity and EventLog discipline

### T9-01 - observation write + EventLog are atomic
If EventLog write fails, the observation write must not persist by itself.
If observation write fails, EventLog must not pretend it succeeded.

### T9-02 - target create + EventLog are atomic
The same atomicity rule applies to governance/target creation.

---

## T10. Deterministic ordering and read behavior

### T10-01 - deterministic sort for page observations
Given the same stored fixture data,
reads must return a deterministic order.
Recommended order:
- `reportingDate DESC`
- `hostName ASC`
- `pagePath ASC`
- `capturedAt DESC`

### T10-02 - deterministic sort for breakdown rows
Given the same stored fixture data,
breakdown reads must return deterministic ordering.
Recommended order:
- `breakdownKind ASC`
- `breakdownSignature ASC`

---

## PASS / FAIL / SKIP posture

### PASS
Use PASS when:
- the implementation matches the declared schema judgment and invariants exactly

### FAIL
Use FAIL when:
- duplicate rows appear where uniqueness was promised
- hostname collapses across environments
- raw payload is missing
- promoted fields diverge from raw evidence
- replay behavior is dishonest
- cross-project leakage occurs
- malformed input writes partial state
- page-path normalization does not match declared rules

### SKIP
SKIP is acceptable only when a test depends on a provider behavior that cannot be recreated locally from fixtures.

For this lane, most tests should **not** SKIP.
The fixture model should make the majority of v1 hammer cases fully local.

---

## Minimum v1 Hammer Floor

Before implementation is considered real, the following minimum assertions must pass:

- target governance uniqueness
- base observation uniqueness
- append-friendly new-`captureRef` history
- hostname separation (`www.vedaops.dev` vs `localhost`)
- non-canonical hostname stored honestly (T4-04)
- page-path normalization (trailing slash, case, query params)
- device breakdown row correctness
- manual attribution breakdown row correctness
- `(not set)` preservation honesty
- base observation with zero breakdowns succeeds
- raw payload presence on base + breakdown rows
- project isolation on read + write
- atomic write + EventLog behavior
- deterministic read ordering

---

## Final Hammer Judgment

The hammer rule for GA4 v1 is:

```text
base page/day/host truth must be deterministic
page paths must be normalized at the boundary
breakdowns must remain subordinate
replay must be honest
hostname separation must never be hand-waved away
```

If the implementation cannot prove those things locally from fixtures, it is not ready.

