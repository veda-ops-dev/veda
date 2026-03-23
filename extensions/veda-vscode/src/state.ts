/**
 * state.ts — Lightweight session state for the VEDA operator surface.
 *
 * Holds only:
 * - active environment (name + base URL)
 * - active project (id + name)
 * - transport metadata (reachability + freshness)
 *
 * This is NOT a local database, offline mirror, or hidden mutation queue.
 * It is continuity infrastructure for the current editor session.
 */

import * as vscode from "vscode";

export interface VedaEnvironment {
  name: string;
  baseUrl: string;
}

export interface VedaProject {
  id: string;
  name: string;
  slug: string;
}

/**
 * Transport metadata: tracks API reachability and freshness of last successful read.
 * Updated by api-client after each request. Read by status-bar and panels.
 */
export interface TransportMeta {
  /** Whether the last API call succeeded (true) or failed (false). null = no calls yet. */
  reachable: boolean | null;
  /** ISO timestamp of last successful API response. null = never succeeded. */
  lastSuccessAt: string | null;
  /** ISO timestamp of last failed API attempt. null = never failed. */
  lastErrorAt: string | null;
  /** Human-readable last error message. null = no error. */
  lastErrorMessage: string | null;
}

let activeEnvironment: VedaEnvironment | null = null;
let activeProject: VedaProject | null = null;
let transportMeta: TransportMeta = {
  reachable: null,
  lastSuccessAt: null,
  lastErrorAt: null,
  lastErrorMessage: null,
};

const stateChangedEmitter = new vscode.EventEmitter<void>();
export const onStateChanged = stateChangedEmitter.event;

// ── Environment ──────────────────────────────────────────────────────────────

export function getEnvironments(): VedaEnvironment[] {
  const config = vscode.workspace.getConfiguration("veda");
  const envs = config.get<VedaEnvironment[]>("environments") ?? [];
  return envs.filter((e) => e.name && e.baseUrl);
}

export function getActiveEnvironment(): VedaEnvironment | null {
  if (activeEnvironment) return activeEnvironment;
  const envs = getEnvironments();
  const activeName = vscode.workspace
    .getConfiguration("veda")
    .get<string>("activeEnvironment");
  return envs.find((e) => e.name === activeName) ?? envs[0] ?? null;
}

export function setActiveEnvironment(env: VedaEnvironment): void {
  activeEnvironment = env;
  activeProject = null; // project context is environment-scoped
  // Reset transport meta on environment change — previous reachability is stale
  transportMeta = {
    reachable: null,
    lastSuccessAt: null,
    lastErrorAt: null,
    lastErrorMessage: null,
  };
  stateChangedEmitter.fire();
}

// ── Project ──────────────────────────────────────────────────────────────────

export function getActiveProject(): VedaProject | null {
  return activeProject;
}

export function setActiveProject(project: VedaProject): void {
  activeProject = project;
  stateChangedEmitter.fire();
}

export function clearProject(): void {
  activeProject = null;
  stateChangedEmitter.fire();
}

// ── Transport Metadata ───────────────────────────────────────────────────────

export function getTransportMeta(): TransportMeta {
  return { ...transportMeta };
}

export function recordTransportSuccess(): void {
  transportMeta = {
    ...transportMeta,
    reachable: true,
    lastSuccessAt: new Date().toISOString(),
  };
  stateChangedEmitter.fire();
}

export function recordTransportError(message: string): void {
  transportMeta = {
    ...transportMeta,
    reachable: false,
    lastErrorAt: new Date().toISOString(),
    lastErrorMessage: message,
  };
  stateChangedEmitter.fire();
}
