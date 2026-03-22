# Search Console Ingest Discipline

## Purpose

This document defines the ingest rules for a future Search Console lane inside current VEDA.

It explains how Search Console performance and inspection observations may enter VEDA without breaking current bounded ownership, project isolation, determinism, or post-Wave-2D observability-only truth.

This document defines ingest behavior.
It does not define planning behavior, remediation workflow, dashboard products, or execution automation.

If this document conflicts with current invariants, schema reality, or enforced API behavior, those authoritative sources win and this document must be updated.

---

## Ownership

This doc belongs to VEDA.

VEDA owns this discipline only because it governs observatory-state creation and observation recording.

This remains part of the current VEDA pattern:

```text
entity + observation + time + interpretation
```

If a proposed ingest path starts managing planning or execution state, it does not belong here.

---

## What This Doc Governs

This document governs future Search Console ingest only where the ingest path creates:
- project-scoped Search Analytics observations
- project-scoped URL Inspection observations
- append-friendly observation records
- evented observatory mutations where required

It does not govern:
- dashboard-side aggregations
- keyword-planning systems
- remediation workflow queues
- generic crawl tooling
- GA4 data ingestion
- content publishing or editorial workflows
- any execution workflow of any kind

---

## Core Ingest Rules

### 1. Operator-triggered by default

The safe default for this lane is operator-triggered ingest.

That means:
- no hidden background polling as canonical behavior
- no silent recurring fetch assumptions
- no autonomous "pull everything always" posture sneaking in through convenience design

If automation is ever added later, it must still preserve the same invariants and auditability.

### 2. Governance rows and observation rows must stay distinct

The ingest boundary must preserve the distinction between:
- property configuration state (which Search Console property a VEDA project observes)
- Search Analytics observation state (what Google reported for a bounded performance slice)
- URL Inspection observation state (what Google reported for a specific inspected URL)

A property configuration row says:
- this project observes this Search Console property at this declared scope

A Search Analytics observation row says:
- this is what Google reported for this bounded slice in this reporting window

An inspection observation row says:
- this is what Google reported for this inspected URL at capture time

Those meanings must not blur.

### 3. Observations are append-friendly

Search-performance observations and inspection observations should create new historical records rather than mutate prior observations silently.

Safe replay handling may be idempotent where the uniqueness boundary is explicit.
But historical state must remain durable and boring.

---

## Project Scoping and Non-Disclosure

All Search Console ingest must obey current VEDA isolation rules.

### Project scoping

Every write must resolve project context explicitly before mutation.

A write must never:
- infer project scope from unsafe fallback
- write across projects
- create detached observatory rows

`resolveProjectIdStrict()` or equivalent applies.
Fallback to a default project is not acceptable for mutation paths.

### Non-disclosure

Cross-project references must not leak existence.

If a row belongs to another project, the system must behave as if it does not exist.

This is structural, not cosmetic.

---

## Identity and Scope at the Ingest Boundary

Normalization should stay minimal at the Search Console ingest boundary.

### Search Analytics identity direction

At planning posture, Search Console page identity should likely preserve the `page` dimension exactly as reported by the provider.

That means:
- full URL identity is likely the source truth for page-level Search Analytics observations
- scheme and hostname are part of the identity surface
- query values should be preserved honestly
- dimension values should not be rewritten into planning vocabulary

### Inspection identity direction

Inspection observations should preserve:
- declared property target
- inspected URL exactly as requested
- captured-at time

### Rule

Normalize only where a clearly justified provider-shape issue requires it.
Do not aggressively rewrite Search Console values into a fake canonical surface before research proves that such rewriting is necessary and safe.

---

## Raw Evidence and Promoted Fields

Search Console API response payloads may be stored as evidence.

But common hot fields must be promoted explicitly where they are required for:
- property identity
- page/query/inspection identity
- reporting date or hour
- captured-at auditability
- click/impression/CTR/position comparison
- inspection-state diagnostics
- deterministic diagnostics
- hammer assertions

This follows the existing VEDA rule:
- raw evidence is allowed
- important query fields should not live only inside opaque blobs

Which fields are promoted is a schema judgment deferred until after the research brief.

---

## Time Discipline

Ingest must preserve clear time semantics.

### Reporting date

For Search Analytics date-grain rows, the provider-reported date dimension value.

This is the primary time anchor for daily performance observations.

### Reporting hour

For hourly rows where supported, the provider-reported hour value.

This is the primary sub-day time anchor for those observations.

### Captured-at time

When VEDA fetched this observation from the provider API.

Server-assigned at ingest time.

### Freshness/finality posture

If the provider distinguishes between fresh/partial and final states, ingest must preserve that distinction explicitly.

### Fallback rule

If provider-reported date/hour state is absent or malformed for a row shape that requires it, the ingest boundary should reject the row rather than silently substituting `capturedAt` as the reporting time.
The values mean different things. Silent substitution creates false history.

---

## Search Analytics Boundedness Rules

The Search Analytics API must be treated as a bounded observatory source, not a promise of exhaustive site export.

That means:
- row limits are a design constraint
- top-row truncation behavior is a design constraint
- expensive dimension combinations are a design constraint
- quota pressure is a design constraint

The ingest boundary should therefore:
- fetch only bounded, declared observation shapes
- record the dimension shape actually used
- preserve freshness/finality posture where relevant
- avoid pretending that every omitted row was observed and found absent

The system should store what it actually asked for and what it actually received.
Not a fantasy of complete site truth.

---

## URL Inspection Discipline

The URL Inspection API must be treated as a point-in-time Google inspection source.

That means:
- inspection observations are point-in-time records
- they are not equivalent to live crawl results
- they are not equivalent to a full site indexation export
- they should be requested for specific bounded URLs only

The ingest boundary must preserve source honesty.
Do not translate a single inspection result into broad site-state claims.

---

## Validation at the Ingest Boundary

The ingest boundary must validate inputs explicitly and deterministically.

Validation expectations include:
- malformed or missing property target rejection
- malformed or missing inspected URL rejection for inspection paths
- malformed or missing required dimension/time fields rejection for Search Analytics paths
- project context validation
- explicit handling of missing or partial dimension values
- deterministic error behavior

The goal is boring reproducibility, not permissive vibes-based acceptance.

---

## Event Logging and Atomicity

Meaningful ingest mutations must align with canonical VEDA event logging where required.

The exact event vocabulary can be defined later if the lane is implemented.
But the structural rule is already clear:
- state change and required event write must be atomic
- idempotent replay must not emit a fake fresh mutation event

Events represent durable observatory state changes, not request attempts.

---

## Idempotency

The ingest layer should support idempotent replay.

The likely uniqueness boundary for Search Analytics observations will involve some combination of:
- project identity
- property identity
- declared dimension shape
- the dimension values present for the row
- reporting date or hour where applicable
- capture lineage identifier if used

The likely uniqueness boundary for inspection observations will involve some combination of:
- project identity
- property identity
- inspected URL
- capture lineage identifier or captured-at bucket, depending on the final model

**The exact uniqueness keys are not pre-approved here.**
They must be defined as part of the schema design that follows the research brief.

The rule is: same bounded input should not create duplicate observation rows unless the model explicitly says a new capture lineage is intended.

---

## Out of Scope

This document does not define:
- keyword clustering or topic logic
- SEO remediation workflow ingestion
- generic site crawl ingestion
- GA4 data ingestion
- BigQuery bulk-export ingestion at v1
- dashboard or BI integration
- content publishing workflows
- any execution automation

---

## Boundary Check

The following concerns are intentionally excluded because they belong elsewhere:

### Belongs to Project V
- deciding what content or fixes should be prioritized based on Search Console findings
- sequencing remediation or publishing actions based on search visibility observations

### Belongs to V Forge or other execution systems
- producing content in response to visibility findings
- executing technical changes on sites in response to inspection findings

### Not VEDA concerns
- Search Console account permission administration
- SEO work management
- generic crawl fleet ownership

---

## Maintenance Note

If future work tries to make Search Console ingest do any of the following:
- manage planning intent as canonical state
- act as a remediation queue
- poll broad site state without governed target boundaries
- ingest cross-property or cross-project data without explicit isolation
- merge Search Console and GA4 observations into a single ingest path

that is an architectural warning sign.

The ingest boundary should remain narrow, operator-triggered, deterministic, and observatory-only.
