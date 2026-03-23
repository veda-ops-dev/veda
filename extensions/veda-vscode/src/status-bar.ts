/**
 * status-bar.ts — Status bar items for environment, project, reachability, and freshness.
 *
 * Per information-architecture.md: "the operator should always be able to
 * immediately answer: where am I? what project is active? is the surface live?
 * how stale is the visible state?"
 *
 * Items (left to right):
 * 1. Environment — click to switch
 * 2. Project — click to switch
 * 3. Reachability — shows last API contact status
 * 4. Freshness — shows relative time since last successful read
 */

import * as vscode from "vscode";
import {
  getActiveEnvironment,
  getActiveProject,
  getTransportMeta,
  onStateChanged,
} from "./state";

let envItem: vscode.StatusBarItem;
let projectItem: vscode.StatusBarItem;
let reachabilityItem: vscode.StatusBarItem;
let freshnessItem: vscode.StatusBarItem;
let freshnessInterval: ReturnType<typeof setInterval> | null = null;

export function createStatusBarItems(): vscode.Disposable[] {
  envItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 100);
  envItem.command = "veda.selectEnvironment";
  envItem.tooltip = "VEDA: Click to switch environment";

  projectItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 99);
  projectItem.command = "veda.selectProject";
  projectItem.tooltip = "VEDA: Click to switch project";

  reachabilityItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 98);
  reachabilityItem.tooltip = "VEDA: API reachability status";

  freshnessItem = vscode.window.createStatusBarItem(vscode.StatusBarAlignment.Left, 97);
  freshnessItem.tooltip = "VEDA: Time since last successful API read";

  updateStatusBar();

  const sub = onStateChanged(() => updateStatusBar());

  // Tick freshness display every 30s so relative time stays current
  freshnessInterval = setInterval(() => updateFreshness(), 30_000);

  envItem.show();
  projectItem.show();
  reachabilityItem.show();
  freshnessItem.show();

  const intervalDisposable = new vscode.Disposable(() => {
    if (freshnessInterval !== null) {
      clearInterval(freshnessInterval);
      freshnessInterval = null;
    }
  });

  return [envItem, projectItem, reachabilityItem, freshnessItem, sub, intervalDisposable];
}

function updateStatusBar(): void {
  const env = getActiveEnvironment();
  envItem.text = env ? `$(server) ${env.name}` : "$(server) VEDA: No Env";

  const project = getActiveProject();
  projectItem.text = project ? `$(project) ${project.name}` : "$(project) No Project";

  updateReachability();
  updateFreshness();
}

function updateReachability(): void {
  const meta = getTransportMeta();
  if (meta.reachable === null) {
    reachabilityItem.text = "$(circle-outline) No contact";
    reachabilityItem.tooltip = "VEDA: No API calls made yet";
  } else if (meta.reachable) {
    reachabilityItem.text = "$(check) Reachable";
    reachabilityItem.tooltip = "VEDA: Last API call succeeded";
  } else {
    reachabilityItem.text = "$(error) Unreachable";
    reachabilityItem.tooltip = `VEDA: ${meta.lastErrorMessage ?? "Last API call failed"}`;
  }
}

function updateFreshness(): void {
  const meta = getTransportMeta();
  if (!meta.lastSuccessAt) {
    freshnessItem.text = "$(history) No reads";
    freshnessItem.tooltip = "VEDA: No successful API reads yet";
    return;
  }

  const elapsed = Date.now() - new Date(meta.lastSuccessAt).getTime();
  const label = formatElapsed(elapsed);
  freshnessItem.text = `$(history) ${label}`;
  freshnessItem.tooltip = `VEDA: Last successful read at ${meta.lastSuccessAt}`;
}

function formatElapsed(ms: number): string {
  const seconds = Math.floor(ms / 1000);
  if (seconds < 60) return "just now";
  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return `${minutes}m ago`;
  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours}h ago`;
  const days = Math.floor(hours / 24);
  return `${days}d ago`;
}
