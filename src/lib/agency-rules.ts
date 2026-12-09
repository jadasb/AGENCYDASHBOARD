// Owner-confirmed lists for Phase 3 (2026-12-09). The database enforces the
// same values with check constraints; this file only labels them for the UI.

export const CLIENT_STATUSES = ["pipeline", "onboard", "active", "paused", "offboard", "ended"] as const;
export const PROJECT_STATUSES = ["briefing", "active", "on_hold", "completed"] as const;
export const TASK_STATUSES = ["todo", "in_progress", "review", "done"] as const;
export const PRIORITIES = ["urgent", "high", "normal", "low"] as const;
export const ENGAGEMENT_TYPES = ["retainer", "project"] as const;

export type ClientStatus = (typeof CLIENT_STATUSES)[number];
export type ProjectStatus = (typeof PROJECT_STATUSES)[number];
export type TaskStatus = (typeof TASK_STATUSES)[number];
export type Priority = (typeof PRIORITIES)[number];

export const LABELS: Record<string, string> = {
  pipeline: "Pipeline",
  onboard: "Onboard",
  active: "Active",
  paused: "Paused",
  offboard: "Offboard",
  ended: "Ended",
  briefing: "Briefing",
  on_hold: "On hold",
  completed: "Completed",
  todo: "To do",
  in_progress: "In progress",
  review: "Review",
  done: "Done",
  urgent: "Urgent",
  high: "High",
  normal: "Normal",
  low: "Low",
  retainer: "Retainer",
  project: "One-off project",
};

export const label = (v: string | null | undefined) => (v ? LABELS[v] ?? v : "—");

// Urgent first, then by deadline (no deadline last).
export const PRIORITY_RANK: Record<string, number> = { urgent: 0, high: 1, normal: 2, low: 3 };
