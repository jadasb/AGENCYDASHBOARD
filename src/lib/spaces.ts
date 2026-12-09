// The two internal environments and what each one contains. Names, modules and
// widgets come from the confirmed config (NAMETBC_OS_HANDOVER/config/MASTER_CONFIG.json).
// Nothing here is data: it only describes the shell.

export type SpaceKey = "personal" | "agency";

export type ModuleDef = {
  slug: string;
  label: string;
  icon: IconName;
  summary: string;
  phase: string;
  foundersOnly?: boolean;
};

export type WidgetDef = {
  key: string;
  title: string;
  empty: string;
  foundersOnly?: boolean;
};

export type IconName =
  | "home" | "calendar" | "check" | "wallet" | "heart" | "target" | "book"
  | "plane" | "users" | "folder" | "film" | "layers" | "coins" | "team" | "bot" | "funnel";

export type SpaceDef = {
  key: SpaceKey;
  name: string;
  kind: string;
  homeLabel: string;
  modules: ModuleDef[];
  widgets: WidgetDef[];
};

export const SPACES: Record<SpaceKey, SpaceDef> = {
  personal: {
    key: "personal",
    name: "JA WAR ROOM HQ",
    kind: "Personal",
    homeLabel: "Home",
    modules: [
      { slug: "agenda", label: "Agenda", icon: "calendar", phase: "Phase 5", summary: "Calendar and daily agenda, including agency meetings you choose to share here." },
      { slug: "tasks", label: "Tasks", icon: "check", phase: "Phase 5", summary: "Personal tasks and reminders, plus agency deadlines assigned to you if sharing is on." },
      { slug: "money", label: "Money", icon: "wallet", phase: "Phase 5", summary: "Accounts, transactions, investments and net worth. Manual entry and CSV import first." },
      { slug: "health", label: "Health", icon: "heart", phase: "Phase 5–6", summary: "Health and fitness logs. Apple Health, MyFitnessPal and Everfit are still being checked for feasibility." },
      { slug: "goals", label: "Goals", icon: "target", phase: "Phase 5", summary: "Goals and long-term plans with progress." },
      { slug: "notes", label: "Second Brain", icon: "book", phase: "Phase 5", summary: "Your personal knowledge: notes, captures, decisions and links. Never mixed with business knowledge." },
      { slug: "travel", label: "Travel", icon: "plane", phase: "Phase 5", summary: "Trips and bookings." },
    ],
    widgets: [
      { key: "today", title: "Today", empty: "Your agenda, tasks and any shared agency deadlines will appear here once Agenda and Tasks are built." },
      { key: "money", title: "Money snapshot", empty: "Balances and net worth appear here after you add accounts or import a CSV." },
      { key: "health", title: "Health & fitness", empty: "Activity and nutrition appear here once a health source is connected or you log manually." },
      { key: "goals", title: "Goals progress", empty: "Progress on your goals appears here once you add them." },
    ],
  },
  agency: {
    key: "agency",
    name: "NAMETBC HQ",
    kind: "Agency",
    homeLabel: "Command centre",
    modules: [
      { slug: "crm", label: "CRM", icon: "funnel", phase: "Phase 3", foundersOnly: true, summary: "Contacts and deal pipeline. Founders only." },
      { slug: "clients", label: "Clients", icon: "users", phase: "Phase 3", summary: "Client organisations, contacts and the services you run for them." },
      { slug: "projects", label: "Projects", icon: "folder", phase: "Phase 3", summary: "Projects and tasks. Deadlines and assignments are set by people, never automatically." },
      { slug: "production", label: "Production", icon: "film", phase: "Phase 3", summary: "Shoots, edits and review loops." },
      { slug: "content", label: "Content", icon: "layers", phase: "Phase 3", summary: "The content pipeline from brief to published, with internal and client approvals." },
      { slug: "finance", label: "Finance", icon: "coins", phase: "Phase 3", foundersOnly: true, summary: "Invoices, revenue and costs. Founders only; leads see invoice status without amounts." },
      { slug: "team", label: "Team", icon: "team", phase: "Phase 3", summary: "People, departments and workload." },
      { slug: "knowledge", label: "Knowledge", icon: "book", phase: "Phase 3", summary: "The Business Brain: SOPs, decisions and client knowledge, filtered by what you may see." },
      { slug: "agents", label: "AI agents", icon: "bot", phase: "Phase 3", summary: "The orchestrator and department agents, their tools and the approval queue." },
    ],
    widgets: [
      { key: "deadlines", title: "Deadlines & workload", empty: "Upcoming deadlines and who is carrying what appear here once Projects is built." },
      { key: "pipeline", title: "Content pipeline & approvals", empty: "Items waiting at each content stage, and approvals owed, appear here." },
      { key: "clients", title: "Client overview", empty: "A line per active client: status, next deliverable and open feedback." },
      { key: "finance", title: "Finance snapshot", empty: "Revenue, costs and unpaid invoices for the month. Founders only.", foundersOnly: true },
    ],
  },
};

export function isSpaceKey(v: string): v is SpaceKey {
  return v === "personal" || v === "agency";
}
