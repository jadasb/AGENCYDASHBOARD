import "server-only";
import { io } from "next/cache";
import { isPreviewMode } from "./session";
import { PRIORITY_RANK } from "./agency-rules";

// Reads for the agency screens. Every query runs as the signed-in user, so the
// database's row-level security decides what comes back; nothing is filtered
// for permission here.

export type Ref = { id: string; name: string };
export type Person = { user_id: string; display_name: string; role: string };

export type ClientRow = {
  id: string;
  name: string;
  status: string;
  engagement_type: string | null;
  start_date: string | null;
  notes: string | null;
  department_id: string;
  departments: Ref | null;
  client_services: { id: string; service_id: string; services: Ref | null }[];
};

export type ContactRow = { id: string; name: string; email: string | null; title: string | null; phone: string | null };

export type ProjectRow = {
  id: string;
  name: string;
  status: string;
  description: string | null;
  start_date: string | null;
  due_date: string | null;
  client_id: string;
  service_id: string | null;
  clients: Ref | null;
  services: Ref | null;
};

export type TaskRow = {
  id: string;
  title: string;
  description: string | null;
  status: string;
  priority: string;
  blocked: boolean;
  due_at: string | null;
  client_id: string;
  project_id: string | null;
  clients: Ref | null;
  projects: Ref | null;
  task_assignees: { id: string; user_id: string }[];
};

export type Viewer = {
  userId: string;
  role: string | null;
  isFounder: boolean;
  ledDepartments: string[];
};

const TASK_SELECT =
  "id, title, description, status, priority, blocked, due_at, client_id, project_id, clients(id, name), projects(id, name), task_assignees(id, user_id)";
const CLIENT_SELECT =
  "id, name, status, engagement_type, start_date, notes, department_id, departments(id, name), client_services(id, service_id, services(id, name))";
const PROJECT_SELECT =
  "id, name, status, description, start_date, due_date, client_id, service_id, clients(id, name), services(id, name)";

async function db() {
  await io();
  const { createClient } = await import("./supabase/server");
  return createClient();
}

export function agencyDataAvailable() {
  return !isPreviewMode();
}

export async function getViewer(): Promise<Viewer | null> {
  if (isPreviewMode()) return null;
  const supabase = await db();
  const { data: claims } = await supabase.auth.getClaims();
  const userId = claims?.claims?.sub;
  if (!userId) return null;
  const [{ data: ws }, { data: led }] = await Promise.all([
    supabase.rpc("current_workspace").maybeSingle<{ kind: string; role: string }>(),
    supabase.from("department_members").select("department_id").eq("user_id", userId).eq("is_lead", true),
  ]);
  const role = ws?.kind === "agency" ? ws.role : null;
  return {
    userId,
    role,
    isFounder: role === "founder",
    ledDepartments: (led ?? []).map((r) => r.department_id as string),
  };
}

export const canLead = (v: Viewer | null, departmentId: string | null | undefined) =>
  !!v && (v.isFounder || (!!departmentId && v.ledDepartments.includes(departmentId)));

export async function listClients(): Promise<ClientRow[]> {
  if (isPreviewMode()) return [];
  const supabase = await db();
  const { data, error } = await supabase.from("clients").select(CLIENT_SELECT).order("name");
  if (error) throw new Error(`Could not load clients (${error.code}).`);
  return (data ?? []) as unknown as ClientRow[];
}

export async function getClient(id: string) {
  if (isPreviewMode()) return null;
  const supabase = await db();
  const [{ data: client }, { data: contacts }, { data: projects }] = await Promise.all([
    supabase.from("clients").select(CLIENT_SELECT).eq("id", id).maybeSingle(),
    supabase.from("client_contacts").select("id, name, email, title, phone").eq("client_id", id).order("name"),
    supabase.from("projects").select(PROJECT_SELECT).eq("client_id", id).order("created_at"),
  ]);
  if (!client) return null;
  return {
    client: client as unknown as ClientRow,
    contacts: (contacts ?? []) as ContactRow[],
    projects: (projects ?? []) as unknown as ProjectRow[],
  };
}

export async function listProjects(): Promise<ProjectRow[]> {
  if (isPreviewMode()) return [];
  const supabase = await db();
  const { data, error } = await supabase.from("projects").select(PROJECT_SELECT).order("created_at");
  if (error) throw new Error(`Could not load projects (${error.code}).`);
  return (data ?? []) as unknown as ProjectRow[];
}

export async function getProject(id: string) {
  if (isPreviewMode()) return null;
  const supabase = await db();
  const [{ data: project }, { data: tasks }, { data: members }] = await Promise.all([
    supabase.from("projects").select(PROJECT_SELECT).eq("id", id).maybeSingle(),
    supabase.from("tasks").select(TASK_SELECT).eq("project_id", id),
    supabase.from("project_members").select("id, user_id").eq("project_id", id),
  ]);
  if (!project) return null;
  return {
    project: project as unknown as ProjectRow,
    tasks: sortTasks((tasks ?? []) as unknown as TaskRow[]),
    members: (members ?? []) as { id: string; user_id: string }[],
  };
}

export async function listTasks(opts: { openOnly?: boolean } = {}): Promise<TaskRow[]> {
  if (isPreviewMode()) return [];
  const supabase = await db();
  let q = supabase.from("tasks").select(TASK_SELECT);
  if (opts.openOnly) q = q.neq("status", "done");
  const { data, error } = await q;
  if (error) throw new Error(`Could not load tasks (${error.code}).`);
  return sortTasks((data ?? []) as unknown as TaskRow[]);
}

export async function clientDepartment(clientId: string): Promise<string | null> {
  const supabase = await db();
  const { data } = await supabase.from("clients").select("department_id").eq("id", clientId).maybeSingle();
  return (data?.department_id as string) ?? null;
}

export async function listDepartments(): Promise<Ref[]> {
  if (isPreviewMode()) return [];
  const supabase = await db();
  const { data } = await supabase.from("departments").select("id, name").order("name");
  return (data ?? []) as Ref[];
}

export async function listServices(): Promise<Ref[]> {
  if (isPreviewMode()) return [];
  const supabase = await db();
  const { data } = await supabase.from("services").select("id, name").order("name");
  return (data ?? []) as Ref[];
}

// Everyone the viewer may assign: founders see all agency members, leads their
// departments' people. Names for anyone else shown on screen come from here too.
export async function listPeople(): Promise<Person[]> {
  if (isPreviewMode()) return [];
  const supabase = await db();
  const { data } = await supabase.rpc("assignable_people");
  return ((data ?? []) as Person[]).sort((a, b) => a.display_name.localeCompare(b.display_name));
}

export function sortTasks(tasks: TaskRow[]) {
  return [...tasks].sort((a, b) => {
    const p = (PRIORITY_RANK[a.priority] ?? 9) - (PRIORITY_RANK[b.priority] ?? 9);
    if (p) return p;
    if (a.due_at && b.due_at) return a.due_at.localeCompare(b.due_at);
    if (a.due_at) return -1;
    if (b.due_at) return 1;
    return a.title.localeCompare(b.title);
  });
}
