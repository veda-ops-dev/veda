# VS Code VEDA Surface

## Purpose

This document defines what the **VEDA portion** of the VS Code successor surface is for.

It exists to answer:

```text
Inside the VS Code operator surface, what should VEDA show, what must it never become, and how does it stay inside the V Ecosystem boundary?
```

This is an active operator-surface boundary document.
It is not a command catalog, not a product roadmap, and not permission to let VEDA quietly impersonate Project V or V Forge inside editor clothing.

---

## Core Framing

Inside the VS Code successor surface:
- **Project V plans**
- **VEDA observes**
- **V Forge executes**

The VEDA portion of the extension is therefore an **observatory surface**.

Its job is to help the operator:
- understand observational truth for the active project
- notice what changed or what looks off
- inspect bounded observed objects
- carry that observatory context into repo-native work

Its job is **not** to:
- decide what should happen next as a planning authority
- own execution or publishing state
- hide mutation behind convenience
- become a command-center blob that flattens the ecosystem

---

## Sole-Operator Reality

There is currently one real operator using this surface.

That means the VEDA portion should optimize for:
- fast orientation
- honest observatory signal
- low-friction bounded inspection
- useful continuity into repo work

It should **not** optimize for fake multi-persona product theater.

At the same time, single-operator reality does **not** erase ecosystem boundaries.
The sole operator still needs the surface to stay truthful about what belongs to VEDA, what belongs to Project V, and what belongs to V Forge.

---

## What the VEDA Portion Is For

The VEDA portion should answer four practical questions:

### 1. Where am I observing?

The operator should always be able to tell:
- active environment
- active project
- whether the API is reachable
- how fresh the visible data is
- what bounded target, if any, is being inspected

### 2. What looks off right now?

The VEDA portion should provide a compact observatory view of:
- current project-level signals
- notable disturbances or anomalies
- bounded evidence that something deserves inspection
- calm/empty-state honesty when nothing notable is present

### 3. What bounded thing do I want to inspect?

The VEDA portion should support bounded inspection of things such as:
- keyword targets
- page URLs
- inspected URLs
- Search Console targets
- GA4 targets
- source items
- bounded event/diagnostic packets

### 4. What evidence explains it?

Every view should make the evidence chain explicit:
- active project
- active environment
- exact route or read surface used
- selected target or object
- window/limit parameters where relevant
- scope honesty when the surface is partial or bounded

---

## What the VEDA Portion Should Show

The VEDA portion of the extension should be organized around four layers.

### A. Context

Always-visible context should include:
- environment
- project
- reachability
- freshness / last successful read

This is continuity infrastructure, not decoration.

### B. Watch

A compact observatory watch layer may include:
- project-level investigation summary
- SERP weather / disturbance summary
- bounded alert-style signals when they remain observational and honest

This layer answers:

```text
What looks unusual enough that I should inspect it before or during repo work?
```

### C. Inspect

The inspect layer is where the operator drills into a bounded observed object.

In current posture, the highest-value inspect surfaces are:
- keyword overview
- later: page- and URL-level bounded observatory surfaces
- later: selected owned-performance surfaces that directly support repo-native inspection

### D. Evidence

Each visible surface should preserve evidence discipline:
- route/source visibility
- target visibility
- scope honesty
- no hidden recomputation of system truth in the extension

---

## What the VEDA Portion Must Not Show

The VEDA portion must not become:
- project planning authority
- next-valid-action authority
- orchestration authority
- execution or publishing control
- mutation/apply flows
- local business-logic engine
- fake omniscient dashboard product
- a place where repo work and canonical system state are treated as interchangeable

If a surface is fundamentally about:
- planning
- sequencing
- strategic control

it belongs in **Project V**.

If a surface is fundamentally about:
- drafts
- revisions
- publishing
- execution state
- production outputs

it belongs in **V Forge**.

---

## Relationship to Project V

Project V may later expose things such as:
- next-valid-action guidance
- sequencing/orchestration visibility
- strategic planning state
- workflow control surfaces

Those are useful, but they are **not VEDA**.

The VEDA portion may inform Project V.
It may not absorb Project V's role.

---

## Relationship to V Forge

V Forge may later expose things such as:
- draft state
- revision state
- publishing readiness
- production output state
- execution workflow visibility

Those are useful, but they are **not VEDA**.

The VEDA portion may help explain why execution work matters.
It may not become the execution surface.

---

## Evidence and Honesty Rules

Every VEDA view in the extension should follow these rules:

### 1. Source visibility is mandatory
The operator should be able to tell what route or bounded read surface produced the visible result.

### 2. Scope honesty is mandatory
If a surface is bounded or partial, say so explicitly.
Examples:
- inspected URLs only
- existing captured observations only
- current window only
- one selected target only

### 3. No local truth replacement
The extension may render and organize results.
It may not locally replace or recompute canonical VEDA truth.

### 4. No hidden mutation
The VEDA portion remains read-only unless explicitly reclassified under later governed work.

---

## Deferred but Preserved Considerations

The following may become useful later, but are intentionally **not** the current coding target:
- Search Console read-surface exposure in the extension
- GA4 read-surface exposure in the extension
- YouTube read-surface exposure in the extension
- SERP Promotions exposure in the extension
- proposal visibility surfaces
- page-aware continuity surfaces such as Page Command Center-like destinations
- stronger alert indicators and continuity hints

These ideas are preserved for future evaluation.
They are not activated merely by being listed here.

---

## The Extension Gate

Before adding any new VEDA surface to the VS Code extension, ask:

1. Is it **observational** rather than planning or execution?
2. Does it help **repo-native work** instead of just making the extension look busier?
3. Does it belong to **VEDA**, not Project V or V Forge?
4. Can it remain **read-only, evidence-first, and bounded**?
5. Does it preserve **explicit source visibility and scope honesty**?

If the answer to any of these is no, the surface is not ready for the VEDA portion of the extension.

---

## Related Docs

This document should be read with:
- `docs/systems/operator-surfaces/vscode/information-architecture.md`
- `docs/systems/operator-surfaces/vscode/phase-1-spec.md`
- `docs/systems/operator-surfaces/vscode/roadmap.md`
- `docs/systems/operator-surfaces/vscode/repo-native-workflow.md`
- `docs/systems/operator-surfaces/overview.md`
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/SYSTEM-INVARIANTS.md`

---

## Summary

The VEDA portion of the VS Code successor surface is an observatory surface for repo-native work.

It should:
- keep context explicit
- show bounded observational truth
- support useful inspection
- preserve evidence and scope honesty
- remain separate from planning and execution ownership

If it starts deciding, sequencing, or executing, it has already drifted out of VEDA.
