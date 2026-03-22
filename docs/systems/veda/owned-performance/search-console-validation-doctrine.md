# Search Console Validation Doctrine

## Purpose

This document defines how a future Search Console lane would be validated under current VEDA rules.

It exists to answer:

```text
What must be true for a Search Console observatory surface to count as real, bounded, and trustworthy inside VEDA?
```

This is a doctrine document.
It does not define schema or routes by itself.
It defines the validation posture that any future implementation must satisfy.

If this document conflicts with the active hammer doctrine or current higher-order truth, the authoritative sources win.

---

## Authority

Read this doc under:
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/systems/veda/owned-performance/overview.md`
- `docs/systems/veda/owned-performance/search-console-overview.md`
- `docs/systems/veda/owned-performance/search-console-observatory-model.md`
- `docs/systems/veda/owned-performance/search-console-ingest-discipline.md`

The current hammer doctrine remains the primary testing authority.
This doc narrows that doctrine to the Search Console lane.

---

## Core Validation Principles

A Search Console lane is only valid if it proves all of the following:
- project isolation
- deterministic behavior where claimed
- append-friendly observation history
- correct identity and dimension-shape handling at the ingest boundary
- explicit time semantics
- explicit freshness/finality handling where relevant
- raw evidence present, promoted fields consistent
- read/write boundary discipline
- no ownership drift into planning, remediation, or dashboard-product behavior

Validation is not optional decoration.
It is the proof that the lane still belongs in VEDA.

---

## What Must Be Tested

### 1. Project isolation

A Search Console observation created for one project must not leak into another.

Validation should prove:
- project-scoped writes stay inside the target project
- cross-project reads do not disclose existence
- property configuration rows, performance rows, and inspection rows cannot be accessed across project boundaries

### 2. Deterministic read behavior

List and detail surfaces must have explicit ordering and stable retrieval behavior.

Validation should prove:
- stable ordering rules for observations with explicit tie-breakers where needed
- repeated reads do not produce ambiguous order churn
- deterministic pagination behavior where applicable

### 3. Observation history preservation

Observation rows should be historical and append-friendly.

Validation should prove:
- new observations do not silently overwrite earlier history unless the declared idempotency rule says so
- replay/idempotency rules behave exactly as declared
- event behavior matches true state change, not request attempts
- idempotent replay does not emit a spurious fresh mutation event

### 4. Identity and dimension-shape consistency

The ingest boundary must validate dimension posture explicitly.

Validation should prove:
- page values are preserved honestly where page-level records are expected
- query values are preserved honestly where query-level records are expected
- the exact dimension shape used to create a Search Analytics observation is explicit and queryable
- malformed or missing required dimension values are handled predictably and rejected at the boundary when needed
- the system does not silently treat two different dimension shapes as the same observation family

### 5. Time semantics correctness

Validation should prove:
- provider-reported date or hour anchors are stored separately from `capturedAt`
- malformed or absent provider time anchors cause explicit rejection when required
- fresh/non-final and final states remain distinguishable if both are supported
- stored time values are in the declared format

### 6. Raw evidence and promoted fields consistency

If raw payload evidence is stored, promoted fields derived from it must remain consistent.

Validation should prove:
- promoted hot fields match the evidence they claim to represent
- malformed or unusable evidence fails cleanly at the boundary
- read surfaces do not depend on fragile hidden parsing assumptions

### 7. Search Analytics boundedness honesty

Validation should prove:
- the implementation preserves the declared dimension shape actually queried
- the implementation does not pretend omitted rows were observed and found absent
- row-limit or truncation-aware ingest behavior remains honest about scope
- partial/fresh observations are not silently labeled as finalized truth

### 8. URL Inspection source honesty

Validation should prove:
- inspection observations are stored as point-in-time Google inspection results
- the implementation does not translate one inspection response into general site-state truth
- inspection identity remains scoped to declared property + inspected URL + capture time or lineage

### 9. Read/write boundary discipline

Read surfaces must remain read-only.
Mutation surfaces must remain explicit.

Validation should prove:
- read routes do not mutate state
- mutation routes require explicit project context
- no hidden automation or background mutation behavior exists

### 10. Ownership discipline

The lane must remain observability-only.

Validation should prove the implementation does not drift into:
- keyword-planning state
- remediation workflow
- SEO task orchestration
- dashboard-product behavior that executes actions based on observed signals

This is a real test concern, not just a philosophical note.

---

## Fixture-Based vs Live-Source Validation Posture

**Search Console is an external dependency. Hammer tests must be fixture-based.**

Live Search Console API calls are not acceptable as the primary test path.

They require credentials, depend on real property data, and may involve freshness windows, truncation behavior, and quotas that are not suitable as the main correctness layer for local validation.

### Correct posture

The hammer must operate on locally seeded fixture data that represents realistic Search Analytics and URL Inspection observations.

This means:
- seed observation rows directly into the test database using fixture scripts or ingest-path helpers
- test the route and library behavior against that seeded state
- assert on exact promoted field values, ordering, isolation, time semantics, and freshness-state behavior

Fixture design must be carefully engineered to test the conditions that matter.
This is the same discipline as the current SERP hammer posture.

### When live-source SKIPs are acceptable

A SKIP for live Search Console API behavior is acceptable where:
- the test genuinely requires a real Search Console credential or property that is not provisioned in the test environment
- the test covers provider-side behavior that cannot be simulated locally in a meaningful way

A SKIP is not acceptable when:
- the test could assert on already-seeded local fixture data
- the SKIP is used to avoid writing a real invariant check

---

## Hammer Expectations

If the Search Console lane is implemented, it should receive hammer coverage consistent with current doctrine.

Likely hammer categories include:
- property configuration contract checks
- Search Analytics ingest contract checks
- URL Inspection ingest contract checks
- malformed input handling (bad property, bad URL, bad date/hour state, missing dimensions)
- idempotent replay behavior
- cross-project non-disclosure
- deterministic read ordering
- dimension-shape preservation
- time semantics correctness
- freshness/finality-state correctness
- raw evidence presence
- promoted field consistency
- event logging where mutation events are required
- read/write boundary enforcement

The hammer should protect invariants, not perform UI theater.

---

## PASS / FAIL / SKIP Guidance

### PASS

A PASS means:
- the invariant actually held
- the route/library behavior matched declared contract
- the result is strong enough to rely on

### FAIL

A FAIL means:
- the implementation violated the declared invariant
- the route/library contract is broken or ambiguous
- cross-project isolation, determinism, time semantics, or source-honesty behavior failed

### SKIP

A SKIP is acceptable only when:
- a live Search Console API credential or property is genuinely not provisioned
- a provider-specific behavior is explicitly required and honestly absent from the local environment

A SKIP is not acceptable when:
- the test could have made a real local fixture-based assertion
- the SKIP is hiding a missing invariant check
- the SKIP is covering for a test that was not written yet

---

## Minimum Credible v1 Validation Floor

A minimum credible v1 implementation should prove at least:
- project-scoped property configuration creation or equivalent governance behavior
- project-scoped Search Analytics observation ingest
- project-scoped URL Inspection observation ingest
- explicit dimension-shape preservation for Search Analytics rows
- explicit date/hour vs `capturedAt` separation
- explicit fresh/non-final vs final distinction if both are supported
- raw payload presence on stored observations
- promoted field consistency
- deterministic read ordering
- project isolation on read and write
- atomic write + EventLog behavior where mutation events are required

---

## Final Validation Judgment

The validation rule for Search Console v1 is:

```text
property truth must remain project-scoped
search-performance shape must remain explicit
inspection truth must remain point-in-time and source-honest
time and freshness state must stay explicit
comparison power must not be bought by collapsing boundaries
```

If the implementation cannot prove those things locally from fixtures, it is not ready.
