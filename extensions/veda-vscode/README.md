# VEDA VS Code Operator Surface

Successor repo-native operator surface for the V Ecosystem.

## What This Is

A thin, read-only VS Code extension that connects to governed VEDA API surfaces.
It is a delivery surface.
It does not own data, compute observatory truth locally, or mutate system state.

Inside the extension:
- **Project V plans**
- **VEDA observes**
- **V Forge executes**

The current extension work is about the **VEDA portion** only, and that portion remains observatory-only.

## Current Surface Shape

### Always visible (status bar)
- Active environment — click to switch
- Active project — click to switch
- API reachability — shows whether last API call succeeded or failed
- Data freshness — shows relative time since last successful API read

### Primary watch surfaces
- **Project Investigation Summary** — project-level volatility investigation
- **SERP Weather** — project-level SERP disturbance and weather summary

### Primary inspect surface
- **Keyword Overview** — keyword picker → bounded keyword overview panel

### Secondary surface
- **Keyword Volatility (by ID)** — manual UUID entry fallback for raw volatility data

## Evidence Discipline

Every rendered panel shows:
- Active environment and project
- API reachability and freshness at time of render
- Source route used to produce the data
- Target identity (KeywordTarget ID) where applicable
- Scope disclosure (window, limit, bounded) where relevant

## What This Extension Does Not Do

- No direct DB access
- No Prisma
- No local business logic
- No hidden mutation
- No planning/orchestration authority
- No execution/publishing authority
- No background polling

If a concern is about planning or sequencing, it belongs to **Project V**.
If a concern is about drafts, revision, publishing, or execution state, it belongs to **V Forge**.

## Architecture

```text
extension.ts          — activation + command registration
commands.ts           — command implementations + evidence rendering
api-client.ts         — thin HTTP transport (fetch-based, project headers, transport meta updates)
state.ts              — session state (environment + project + transport metadata)
status-bar.ts         — context indicators (env, project, reachability, freshness)
```

## Development

```bash
cd extensions/veda-vscode
npm install
npm run compile
```

Then press F5 in VS Code to launch the Extension Development Host.

## Source of Truth

- `docs/systems/operator-surfaces/vscode/veda-surface.md`
- `docs/systems/operator-surfaces/vscode/information-architecture.md`
- `docs/systems/operator-surfaces/vscode/phase-1-spec.md`
- `docs/systems/operator-surfaces/vscode/roadmap.md`
- `docs/architecture/V_ECOSYSTEM.md`
- `docs/ROADMAP.md`
