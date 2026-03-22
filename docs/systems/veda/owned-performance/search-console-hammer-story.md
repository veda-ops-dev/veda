# Search Console Hammer Story

## Purpose

This document defines the hammer expectations for the Search Console v1 observation floor before implementation begins.

It exists to answer:

```text
What must be proven by deterministic local validation before the Search Console lane is considered real?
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
- `docs/systems/veda/owned-performance/search-console-validation-doctrine.md`
- `docs/systems/veda/owned-performance/search-console-schema-judgment.md`

This hammer story assumes the current v1 schema judgment:
- `ScPropertyTarget`
- `ScPageObservation`
- `ScUrlInspection`

---

## Core Hammer Posture

The correct hammer model for this lane is:

- **fixture-based** for Search Console provider payloads
- **operator-independent** after fixtures exist
- **deterministic** for local behavior
- **atomic** for writes + EventLog behavior
- **project-isolated** by default

The external Search Console API is not the hammer truth surface.
Locally constructed fixture payloads are.

Live API checks are useful during proving.
They are not acceptable as the main correctness layer for the implementation.

---

## What Must Be Proven

The SC lane is not real until hammer proves all of the following:

1. project isolation
2. property-target integrity
3. page observation identity integrity
4. URL inspection identity integrity
5. replay/idempotency behavior
6. raw evidence preservation
7. promoted field consistency
8. date/capturedAt separation
9. dataState correctness
10. deterministic ordering
11. malformed input rejection
12. atomicity and EventLog discipline
13. source honesty for URL Inspection
14. boundedness honesty for Search Analytics

---

## Test Categories

## T1. Property target governance

### T1-01 — target create succeeds
Given a valid project and property target payload with a declared `siteUrl` and `propertyType`,
when the target is created,
then one `ScPropertyTarget` row exists with the correct fields.
`isActive` defaults to `true`.
`propertyType` must be one of the governed `ScPropertyType` enum values (`domain` or `url_prefix`).

### T1-01b — invalid propertyType rejected
Given a target payload with `propertyType = "some_unknown_type"`,
the request must be rejected at the validation boundary.
Only governed `ScPropertyType` enum values are accepted.

### T1-02 — duplicate target rejected
Given an existing target with the same `projectId` and `siteUrl`,
when the same target is created again,
then the write is rejected or deduped consistently with the route contract.
No duplicate governance row is allowed.

### T1-03 — cross-project reuse requires separate row
If the same Search Console property were attached to another project,
it must create a separate project-scoped governance row.
No cross-project target merge is allowed.

---

## T2. Page observation ingest (Search Analytics)

### T2-01 — page observation write succeeds
Given a valid fixture with `page`, `reportingDate`, metric quartet, and `captureRef`,
when ingest runs,
then one `ScPageObservation` row is created with expected promoted fields and raw payload.

### T2-02 — base uniqueness enforced
Given the same fixture replayed under the same project + target + page + reportingDate + captureRef,
then no duplicate row is created.

### T2-03 — new captureRef appends history
Given the same page/date replayed under a **new** `captureRef`,
then a new observation row is created.
Append-friendly history, not silent overwrite.

### T2-04 — reportingDate and capturedAt remain distinct
`reportingDate` must be a `YYYY-MM-DD` string matching the provider date.
`capturedAt` must be a server-assigned DateTime.
These must not be collapsed.

### T2-05 — metric quartet present
If `clicks`, `impressions`, `ctr`, or `position` are missing, reject the row.
No partial observation is allowed.

### T2-05b — clicks and impressions are integers
`clicks` and `impressions` must be stored as integer values.
Whole-number provider doubles are accepted (e.g., `42.0` is stored as `42`).
Fractional count values (e.g., `3.7`) must cause explicit rejection — no silent rounding or truncation.
This is an observability lane; silent mutation of source values is not acceptable.

### T2-05c — ctr and position remain float
`ctr` and `position` must be stored as float values.
A fixture with `ctr = 0.025` and `position = 7.3` must preserve those values as floats.

### T2-06 — captureRef validation
`captureRef` must be non-empty, max 255 characters.
Empty or missing must be rejected at request boundary.

### T2-07 — page URL preserved honestly
Given a fixture with `page = https://www.vedaops.dev/about`,
the stored `page` must be exactly `https://www.vedaops.dev/about`.
No scheme stripping, no hostname removal, no aggressive rewriting.

### T2-08 — dataState stored correctly
Given a valid ingest with `dataState = "final"`,
the stored `dataState` must be `"final"`.
If `dataState` is missing or not `"final"` at v1, reject or default to `"final"` per route contract.

### T2-09 — zero-row ingest handled honestly
If the Search Analytics API returned zero rows for a date,
the route must handle this cleanly (either no rows written, or an explicit empty-capture event per contract).
It must not fabricate phantom observations.

---

## T3. URL Inspection ingest

### T3-01 — inspection write succeeds
Given a valid inspection fixture with `inspectedUrl`, inspection result fields, and `captureRef`,
when ingest runs,
then one `ScUrlInspection` row is created with expected promoted fields and raw payload.

### T3-02 — inspection uniqueness enforced
Given the same fixture replayed under the same project + target + inspectedUrl + captureRef,
then no duplicate row is created.

### T3-03 — new captureRef appends inspection history
Given the same inspectedUrl replayed under a **new** `captureRef`,
then a new inspection row is created.

### T3-04 — verdict and state fields preserved honestly
Given a fixture with `verdict = "FAIL"`, `indexingState = "BLOCKED_BY_META_TAG"`,
those exact string values must be stored.
No coercion to friendlier labels. No invented values.

### T3-05 — canonical fields preserved when present
Given a fixture with `googleCanonical = "https://www.vedaops.dev/"` and `userCanonical = "https://www.vedaops.dev/"`,
both must be stored exactly.
If absent in the fixture, store as null. Do not invent.

### T3-06 — inspection URL preserved exactly
Given a fixture with `inspectedUrl = "https://www.vedaops.dev/about"`,
the stored value must match exactly.

### T3-07 — inspection is not treated as general site truth
An inspection observation applies only to the specific inspected URL.
The hammer should verify that multiple different URLs produce separate inspection rows, not a merged site-state blob.

---

## T4. Project isolation

### T4-01 — reads scoped by project
A read for project A must not return observations or inspections from project B.

### T4-02 — writes scoped by project
An ingest attempt under project A must not mutate rows for project B.

### T4-03 — cross-project probe returns non-disclosing failure
When a caller tries to reference a target outside the current project scope,
the route must fail consistently with current VEDA non-disclosure posture (404, not 403).

---

## T5. Raw payload and promoted field consistency

### T5-01 — raw payload present on page observation
Every stored page observation must preserve raw provider evidence.

### T5-02 — raw payload present on inspection
Every stored inspection must preserve raw provider evidence.

### T5-03 — promoted fields match raw evidence
If raw payload contains `clicks: 42`, the promoted `clicks` field must be `42`.

### T5-04 — no invented values
If the source does not provide a value, the implementation must not invent one.
Nullable fields must remain null when the source is absent.

---

## T6. Replay and idempotency behavior

### T6-01 — same captureRef replay does not duplicate
Replaying under the same `captureRef` must not create duplicate page observation or inspection rows.

### T6-02 — new captureRef creates new lineage
Replaying under a new `captureRef` must append.

### T6-03 — replay skip must not emit any additional EventLog row
If replay is skipped, no fresh-write event must be emitted.

---

## T7. Malformed input handling

### T7-01 — missing siteUrl in target rejected
### T7-02 — missing page in page observation rejected
### T7-03 — invalid reportingDate format rejected
Given `reportingDate = "20260322"` (wrong format — should be `YYYY-MM-DD`), reject.
### T7-03b — non-integer clicks rejected
Given a page observation row with `clicks = 3.7` (non-integer), reject.
The normalizer must not silently truncate fractional counts.
### T7-04 — missing inspectedUrl in inspection rejected
### T7-05 — extra fields in request body rejected (Zod strict)
### T7-06 — malformed payload does not write partial state
If validation fails mid-ingest, no partial rows or half-written EventLog state are allowed.

---

## T8. Atomicity and EventLog discipline

### T8-01 — page observation write + EventLog are atomic
### T8-02 — inspection write + EventLog are atomic
### T8-03 — target create + EventLog are atomic

If either side of the atomic pair fails, both must roll back.

---

## T9. Deterministic ordering

### T9-01 — page observations ordered deterministically
Recommended order: `reportingDate DESC`, `page ASC`, `capturedAt DESC`, `id ASC`.

### T9-02 — inspections ordered deterministically
Recommended order: `inspectedUrl ASC`, `capturedAt DESC`, `id ASC`.

---

## T10. Source honesty

### T10-01 — Search Analytics observations are labeled as top-rows, not exhaustive
The system must not pretend that missing rows were observed and found absent.
If the API returns N rows, N rows are stored. Absent pages are not fabricated.

### T10-02 — URL Inspection is point-in-time, not general site truth
Each inspection row applies to exactly one URL at one capture time.
The hammer should verify that separate URLs produce separate rows.

---

## PASS / FAIL / SKIP Posture

### PASS
The invariant held. The route/library behavior matched declared contract.

### FAIL
Duplicate rows where uniqueness was promised. Cross-project leakage. Missing raw payload. Promoted fields diverge from evidence. Wrong date format stored. Malformed input writes partial state. Inspection treated as site-state.

### SKIP
Acceptable only when a test depends on live Search Console credentials not provisioned in the test environment.
Most tests must not SKIP — the fixture model should make them fully local.

---

## Minimum v1 Hammer Floor

Before implementation is considered real, the following minimum assertions must pass:

- target governance uniqueness
- page observation uniqueness
- inspection observation uniqueness
- append-friendly new-`captureRef` history (both observation types)
- `reportingDate` is `YYYY-MM-DD` string, distinct from `capturedAt`
- `dataState` field is stored correctly
- page URL preserved as full URL
- inspection URL preserved exactly
- inspection verdict and state fields preserved honestly
- metric quartet present on page observations
- clicks and impressions stored as integers
- ctr and position stored as floats
- propertyType must be a governed enum value
- invalid propertyType rejected at boundary
- raw payload present on both observation types
- project isolation on read + write
- atomic write + EventLog behavior
- deterministic read ordering
- malformed input rejection (bad dates, missing fields, extra fields)
- no partial state on validation failure

---

## Final Hammer Judgment

The hammer rule for Search Console v1 is:

```text
page/day truth must be deterministic and source-honest
inspection truth must be point-in-time and URL-specific
dates must be YYYY-MM-DD, not YYYYMMDD
replay must be honest
project isolation must never leak
the lane must not pretend to see more than it asked for
```

If the implementation cannot prove those things locally from fixtures, it is not ready.
