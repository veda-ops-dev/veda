# VS Code Successor Surface Information Architecture

## Purpose

This document defines the information architecture for the VS Code successor surface.

It exists to answer:

```text
What should be always visible, what should be primary, what should be secondary, what is deferred, and what is explicitly out of scope for the current extension?
```

This is an active operator-surface structure document.
It is not a feature wishlist, not a command dump, and not a license to keep adding panels until the extension resembles a cursed airport terminal.

---

## Read This After

Read this document after:
- `docs/systems/operator-surfaces/vscode/veda-surface.md`
- `docs/systems/operator-surfaces/vscode/phase-1-spec.md`
- `docs/systems/operator-surfaces/vscode/repo-native-workflow.md`

The VEDA surface boundary comes first.
This document only defines how the current extension surface should be arranged within that boundary.

---

## Core Framing

The VS Code successor surface should remain:
- thin
- API-governed
- read-first
- explicit about project/environment context
- useful for real repo-native work

The surface should not expand by default just because more VEDA routes exist.
The extension is not a museum of all available endpoints.

A surface belongs in the current information architecture only if it improves actual operator continuity.

---

## Surface Layers

The current extension should be arranged into five layers.

### 1. Always Visible

These are the context elements the operator should not have to hunt for.

Current required set:
- environment
- project
- reachability
- freshness / last successful read

These should stay visible enough that the operator can immediately answer:
- where am I?
- what project is active?
- is the surface live?
- how stale is the visible state?

### 2. Watch

The watch layer is the compact project-level observatory view.
It should help the operator notice what deserves inspection.

Current primary watch surfaces:
- Project Investigation Summary
- SERP Weather

The watch layer should remain compact.
It is for triage visibility, not for full-screen dashboard theater.

### 3. Inspect

The inspect layer is where the operator drills into a bounded observed object.

Current primary inspect surface:
- Keyword Overview

This layer should privilege bounded, inspectable, evidence-bearing surfaces over broad summary sludge.

### 4. Secondary

Secondary surfaces are still useful, but they are not the main extension spine.
They may be:
- lower-friction fallbacks
- more technical/raw views
- useful but less central surfaces

Current secondary surface:
- Keyword Volatility (raw/focused fallback path)

### 5. Deferred but Preserved

These are ideas or surfaces worth preserving for later evaluation, but they are **not** the current coding target.
They should be documented so they are not lost, but they must not be smuggled into the current implementation by enthusiasm.

Deferred but preserved items currently include:
- Page Command Center-style page-aware inspect surface
- Search Console read-surface exposure
- GA4 read-surface exposure
- YouTube read-surface exposure
- SERP Promotions exposure
- proposal visibility surfaces
- alert indicators / stronger continuity hints
- route-aware or file-aware repo context enhancements

Preserved does not mean activated.

---

## Current Coding Target

The current coding target for the extension is intentionally narrow.

### Keep primary
- environment/project context
- Project Investigation Summary
- SERP Weather
- Keyword Overview

### Keep secondary
- Keyword Volatility

### Improve
- context visibility clarity
- evidence/source visibility
- README / doc truth-sync
- continuity inside the current bounded surface

### Do not add in the first coding pass
- new VEDA route families
- new owned-performance panels
- Project V-style next-step logic
- V Forge-style execution state
- proposal authority surfaces

---

## Rendering Rules

All rendered surfaces should follow the same information rules.

### 1. Context first
Every rendered panel should make environment and project context visible.

### 2. Source visibility
Every rendered panel should show the source route or bounded surface used.

### 3. Scope honesty
If a surface is partial, bounded, or current-window-only, say so explicitly.

### 4. Deterministic presentation
Prefer simple, repeatable rendering over UI drama.

### 5. No hidden controls
Do not hide mutation or orchestration behind a read surface.

---

## Command / Surface Naming Rules

Names should be:
- explicit
- boring
- operator-comprehensible
- aligned to the actual underlying bounded surface

Avoid:
- magical wording
- vague intelligence branding
- names that imply planning or execution ownership

If a name sounds like it is making decisions rather than showing observations, it is probably wrong for this extension.

---

## Evidence Footer Rules

Each inspectable surface should preserve an evidence footer or equivalent visible source note including:
- active project
- active environment
- exact route or bounded surface
- key selected object (keyword/page/url/target)
- relevant parameters such as window/limit

This keeps the operator oriented and makes the surface auditable.

---

## Explicit Non-Goals

This information architecture does not authorize:
- turning the extension into Project V
- turning the extension into V Forge
- generic command-center sprawl
- extension-side business logic
- hidden background orchestration
- mutation/apply flows
- unbounded admin-grid browsing
- every available VEDA surface becoming first-class UI

If the extension starts feeling like it is trying to own the whole ecosystem, the IA has already failed.

---

## Future Seam Notes

The extension should preserve clean seams for future work.

### Future seam: Project V
Possible later handoff areas include:
- next-valid-action guidance
- sequencing/orchestration state
- strategic planning context

Those are future Project V concerns, not current VEDA IA concerns.

### Future seam: V Forge
Possible later handoff areas include:
- draft state
- revision state
- execution/publishing state
- production output status

Those are future V Forge concerns, not current VEDA IA concerns.

### Future seam: richer VEDA inspection
Possible later VEDA follow-ons include:
- owned-performance inspect surfaces
- page-aware observatory continuity
- proposal visibility as read-only evidence surfaces

These remain subject to the VEDA surface boundary and the extension gate.

---

## The Extension Gate

Before promoting any surface into the extension information architecture, ask:

1. Is it observational rather than planning/execution?
2. Does it improve repo-native operator continuity?
3. Is it primary, secondary, or merely deferred?
4. Can it stay evidence-first and bounded?
5. Does promoting it now improve the extension, or just make it look busier?

If the answer to the fifth question is "just busier," do not promote it.

---

## Related Docs

This document should be read with:
- `docs/systems/operator-surfaces/vscode/veda-surface.md`
- `docs/systems/operator-surfaces/vscode/phase-1-spec.md`
- `docs/systems/operator-surfaces/vscode/roadmap.md`
- `docs/systems/operator-surfaces/vscode/repo-native-workflow.md`
- `docs/systems/operator-surfaces/vscode/operator-gap-map.md`

---

## Summary

The current extension IA is intentionally small.

It keeps:
- context always visible
- a compact watch layer
- one primary inspect surface
- one secondary fallback surface
- broader ideas preserved but deferred

That is how the extension stays useful without mutating into ecosystem sludge.
