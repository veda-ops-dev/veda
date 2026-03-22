# GA4 Proving Surface Findings

## Purpose

This note records the real-property findings from the bounded GA4 proving surface at `https://www.vedaops.dev/`.

It exists to answer:

```text
What has been confirmed on a live GA4 property, and what still remains unproven?
```

This is a working findings note.
It is not schema authority.
It is not route authority.
It does not replace `ga4-research-brief.md`.

If this note conflicts with higher-order truth or later live-property evidence, the better evidence wins and this note must be updated.

---

## Authority and Scope

Read this note under:
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/SYSTEM-INVARIANTS.md`
- `docs/architecture/testing/hammer-doctrine.md`
- `docs/systems/veda/owned-performance/overview.md`
- `docs/systems/veda/owned-performance/instrumentation-and-access.md`
- `docs/systems/veda/owned-performance/ga4-research-brief.md`

This note records proving-surface findings only.
It narrows uncertainty.
It does not authorize implementation by itself.

---

## Proving Surface

The current bounded proving surface is:
- site: `https://www.vedaops.dev/`
- local repo: `C:\dev\veda-ops-dev\veda-ops-site`
- deployment surface: Vercel production site
- analytics surface: GA4 web stream `Veda Ops Dev`
- measurement ID: `G-ZSS7DBCGLZ`

The site was converted from a static splash page into a small Next.js multi-route surface specifically to support owned-performance proving.

Current observed routes:
- `/`
- `/about`
- `/contact`

GA is installed through the current Next.js path using `@next/third-parties/google`, with the live measurement ID supplied through environment configuration.

---

## What Is Confirmed

### 1. Production GA4 collection is live

A successful live production deployment now exists for `vedaops.dev`, and the GA4 web stream is receiving traffic from the live site.

This was confirmed through GA4 Realtime screens after production deployment succeeded.

### 2. Route-level page tracking is working in production

GA4 Realtime Pages confirmed the following live page paths:
- `/`
- `/about`
- `/contact`

This matters because the proving surface is no longer limited to a single splash page.
The property is capturing distinct route-level observations on the live site.

### 3. `pagePath` is clean on the proving surface so far

The first live observations show clean path values using the expected route forms:
- `/`
- `/about`
- `/contact`

No trailing-slash variants, noisy query-string variants, or malformed path shapes have yet been observed on this small proving surface.

This is encouraging, but still limited to the current tiny route set.

### 4. The proving surface is now valid for deeper GA4 research

Before live deployment, the owned-performance lane had doctrine but no confirmed real-property floor.
That is no longer true.

The proving surface is now sufficient to support:
- bounded hostname checks
- bounded source/medium checks
- initial API/metadata confirmation once credentials are provisioned
- later schema judgment grounded in at least one real property

### 5. Hostname reality is API-confirmed

The GA4 Data API pass confirmed that the property is receiving both:
- `www.vedaops.dev` for live production traffic
- `localhost` for prior local proving traffic

For the last 7 days, the first API slice returned:
- `www.vedaops.dev` with `/`, `/about`, `/contact` on `20260322`
- `localhost` with `/`, `/about`, `/contact` on `20260321`

This resolves the hostname question honestly:
- production observations land under `www.vedaops.dev`
- local proving observations land under `localhost`
- no Vercel preview hostname appeared in the first API slice

Hostname/environment separation is real and must be treated explicitly in the GA4 observation model. Production and local proving traffic are different hostname surfaces and must not be hand-waved together.

### 6. Manual session attribution is API-confirmed (with caveats)

A controlled UTM pass was run against the live site using explicit `utm_source`, `utm_medium`, and `utm_campaign` parameters. In the GA4 UI, Traffic Acquisition still showed `(not set)` for the observed session slice. However, the GA4 Data API pass using the manual session dimensions returned both of the expected manual attribution rows:
- `test / manual / ga4_proving_clean` with `2` sessions and `1` active user
- `test / manual / ga4_proving` with `1` session and `1` active user

The same API slice also returned a `(not set)` row with `5` sessions and `4` active users.

The correct conclusion:
- manual UTM attribution can be recovered through the GA4 Data API on this property
- the GA4 UI acquisition views on this tiny fresh property are not trustworthy enough to settle the question by themselves
- **API truth outranks flaky UI interpretation on this tiny proving property**
- source/campaign is no longer fully unproven, but it is still mixed with `(not set)` heavily enough that it should not become the base observation identity

At this stage the property is still tiny and self-generated traffic dominates.
That is acceptable for proving, but it is not enough to settle final schema posture alone.

### 7. API metadata and first compatibility slice are confirmed

A first GA4 Data API / Metadata API pass has been executed successfully against this property.

Confirmed from the metadata surface:
- dimensions available: `hostName`, `pagePath`, `date`, `sessionManualSource`, `sessionManualMedium`, `sessionManualCampaignName`
- metrics available: `sessions`, `engagedSessions`, `activeUsers`

Confirmed from the first `runReport` slices:
- `hostName` + `pagePath` + `date` + `sessions` + `engagedSessions` + `activeUsers` can be queried successfully
- the manual session attribution dimensions can also be queried successfully on this property

This moves the lane past pure API uncertainty.

---

## What Remains Open

### 1. Observation history and latency reality

The proving surface is newly active.
It does not yet provide a meaningful time-series history window.

Latency is currently understood only at a practical UI level, not through deliberate reporting/API verification.

### 2. Broader property applicability

The proving surface is a tiny controlled property.
Future project properties may have different `pagePath` shapes, hostname complexity, or attribution patterns.
Do not over-read a tiny property as evidence that every future property will behave identically.

---

## Immediate Implications

The lane has progressed past abstract doctrine-only posture.
API access, hostname reality, page identity, manual attribution, and metadata compatibility are all confirmed by real API evidence.

The lane is now at implementation-decision posture:
- `ga4-schema-judgment.md` exists
- `ga4-hammer-story.md` exists
- `ga4-implementation-plan.md` exists

---

## Things This Note Does Not Authorize

This note does not authorize:
- any merge of GA4 and Search Console concepts
- any dashboard or strategy surface
- hostname normalization rules beyond what is explicitly confirmed
- source/medium promotion to base observation identity

Those constraints are governed by the schema judgment and lane doctrine.

---

## Maintenance Note

The value of this proving surface is not that it is large.
The value is that it is controlled.

Use it to reduce uncertainty about:
- route tracking reality
- page identity shape
- hostname cleanliness
- early source/medium usefulness
- API compatibility

Do not over-read a tiny property.
Use it as a bounded proving surface, not as fake evidence that every future project property will behave identically.
