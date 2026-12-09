"use server";

import { redirect } from "next/navigation";
import { z } from "zod";
import { isPreviewMode } from "@/lib/session";
import {
  CLIENT_STATUSES,
  ENGAGEMENT_TYPES,
  PRIORITIES,
  PROJECT_STATUSES,
  TASK_STATUSES,
} from "@/lib/agency-rules";

// Agency writes. Each one acts as the signed-in user; row-level security and
// the task guard trigger in the database decide whether it is allowed. These
// actions only validate shape and turn refusals into a readable message.

const uuid = z.uuid();
const text = (max: number) => z.string().trim().max(max);
const optText = (max: number) =>
  z.string().trim().max(max).transform((v) => (v === "" ? null : v)).nullable().optional();
const optDate = z
  .string()
  .trim()
  .transform((v) => (v === "" ? null : v))
  .pipe(z.iso.date().nullable())
  .nullable()
  .optional();
const optUuid = z
  .string()
  .transform((v) => (v === "" ? null : v))
  .pipe(uuid.nullable())
  .nullable()
  .optional();

function backPath(fd: FormData) {
  const b = String(fd.get("back") ?? "");
  return /^\/agency(\/[\w-]+)*$/.test(b) ? b : "/agency";
}

function fail(back: string, code: string): never {
  redirect(`${back}?error=${encodeURIComponent(code)}`);
}

function codeFor(err: { code?: string } | null | undefined) {
  if (!err) return "unknown";
  if (err.code === "42501") return "permission";
  if (err.code === "23514" || err.code === "22P02") return "invalid";
  if (err.code === "23505") return "duplicate";
  return "unknown";
}

async function db(back: string) {
  if (isPreviewMode()) fail(back, "preview");
  const { createClient } = await import("@/lib/supabase/server");
  return createClient();
}

async function agencyWorkspaceId(supabase: Awaited<ReturnType<typeof db>>, back: string) {
  const { data } = await supabase.rpc("current_workspace").maybeSingle<{ id: string; kind: string }>();
  if (!data || data.kind !== "agency") fail(back, "context");
  return data.id;
}

// New rows get their id here and are inserted without RETURNING: the access
// checks read the table itself, and a row isn't visible to them until the
// insert statement has finished.

// Due dates are picked as a day; they are stored at midday UTC so the day
// reads the same wherever the team is.
const dueAt = (d: string | null | undefined) => (d ? `${d}T12:00:00Z` : null);

// ---------------------------------------------------------------------------
// Clients
// ---------------------------------------------------------------------------
const ClientInput = z.object({
  name: text(200).min(1),
  department_id: uuid,
  status: z.enum(CLIENT_STATUSES),
  engagement_type: z.enum(ENGAGEMENT_TYPES).nullable().optional().or(z.literal("").transform(() => null)),
  start_date: optDate,
  notes: optText(5000),
});

function readClient(fd: FormData) {
  return ClientInput.safeParse({
    name: fd.get("name") ?? "",
    department_id: fd.get("department_id") ?? "",
    status: fd.get("status") ?? "",
    engagement_type: fd.get("engagement_type") ?? "",
    start_date: fd.get("start_date") ?? "",
    notes: fd.get("notes") ?? "",
  });
}

async function syncServices(
  supabase: Awaited<ReturnType<typeof db>>,
  workspaceId: string,
  clientId: string,
  wanted: string[],
) {
  const { data: current } = await supabase
    .from("client_services")
    .select("id, service_id")
    .eq("client_id", clientId);
  const have = new Map((current ?? []).map((r) => [r.service_id as string, r.id as string]));
  const remove = [...have].filter(([sid]) => !wanted.includes(sid)).map(([, id]) => id);
  const add = wanted.filter((sid) => !have.has(sid));
  if (remove.length) {
    const { error } = await supabase.from("client_services").update({ deleted_at: new Date().toISOString() }).in("id", remove);
    if (error) return error;
  }
  if (add.length) {
    const { error } = await supabase
      .from("client_services")
      .insert(add.map((service_id) => ({ workspace_id: workspaceId, client_id: clientId, service_id })));
    if (error) return error;
  }
  return null;
}

const serviceIds = (fd: FormData) =>
  fd.getAll("service_id").map(String).filter((s) => uuid.safeParse(s).success);

export async function createClientAction(fd: FormData) {
  const back = "/agency/clients";
  const input = readClient(fd);
  if (!input.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  const data = { id: crypto.randomUUID() };
  const { error } = await supabase.from("clients").insert({ ...input.data, id: data.id, workspace_id: ws });
  if (error) fail(back, codeFor(error));
  const svcError = await syncServices(supabase, ws, data.id, serviceIds(fd));
  if (svcError) fail(`/agency/clients/${data.id}`, codeFor(svcError));
  redirect(`/agency/clients/${data.id}?saved=1`);
}

export async function updateClientAction(fd: FormData) {
  const id = uuid.safeParse(fd.get("id"));
  const back = id.success ? `/agency/clients/${id.data}` : "/agency/clients";
  const input = readClient(fd);
  if (!id.success || !input.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  const { data, error } = await supabase.from("clients").update(input.data).eq("id", id.data).select("id");
  if (error || !data?.length) fail(back, error ? codeFor(error) : "permission");
  const svcError = await syncServices(supabase, ws, id.data, serviceIds(fd));
  if (svcError) fail(back, codeFor(svcError));
  redirect(`${back}?saved=1`);
}

const ContactInput = z.object({
  client_id: uuid,
  name: text(200).min(1),
  email: z.union([z.literal("").transform(() => null), z.email().max(320)]),
  title: optText(200),
  phone: optText(50),
});

export async function addContactAction(fd: FormData) {
  const back = backPath(fd);
  const input = ContactInput.safeParse({
    client_id: fd.get("client_id") ?? "",
    name: fd.get("name") ?? "",
    email: String(fd.get("email") ?? "").trim(),
    title: fd.get("title") ?? "",
    phone: fd.get("phone") ?? "",
  });
  if (!input.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  // Contacts are records only: no portal access is created (portal is deferred).
  const { error } = await supabase.from("client_contacts").insert({ ...input.data, workspace_id: ws });
  if (error) fail(back, codeFor(error));
  redirect(back);
}

export async function removeContactAction(fd: FormData) {
  const back = backPath(fd);
  const id = uuid.safeParse(fd.get("id"));
  if (!id.success) fail(back, "invalid");
  const supabase = await db(back);
  const { error } = await supabase.from("client_contacts").update({ deleted_at: new Date().toISOString() }).eq("id", id.data);
  if (error) fail(back, codeFor(error));
  redirect(back);
}

// ---------------------------------------------------------------------------
// Projects
// ---------------------------------------------------------------------------
const ProjectInput = z.object({
  name: text(200).min(1),
  status: z.enum(PROJECT_STATUSES),
  service_id: optUuid,
  start_date: optDate,
  due_date: optDate,
  description: optText(5000),
});

function readProject(fd: FormData) {
  return ProjectInput.safeParse({
    name: fd.get("name") ?? "",
    status: fd.get("status") ?? "",
    service_id: fd.get("service_id") ?? "",
    start_date: fd.get("start_date") ?? "",
    due_date: fd.get("due_date") ?? "",
    description: fd.get("description") ?? "",
  });
}

export async function createProjectAction(fd: FormData) {
  const back = backPath(fd);
  const client = uuid.safeParse(fd.get("client_id"));
  const input = readProject(fd);
  if (!client.success || !input.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  const data = { id: crypto.randomUUID() };
  const { error } = await supabase
    .from("projects")
    .insert({ ...input.data, id: data.id, client_id: client.data, workspace_id: ws });
  if (error) fail(back, codeFor(error));
  redirect(`/agency/projects/${data.id}`);
}

export async function updateProjectAction(fd: FormData) {
  const id = uuid.safeParse(fd.get("id"));
  const back = id.success ? `/agency/projects/${id.data}` : "/agency/projects";
  const input = readProject(fd);
  if (!id.success || !input.success) fail(back, "invalid");
  const supabase = await db(back);
  const { data, error } = await supabase.from("projects").update(input.data).eq("id", id.data).select("id");
  if (error || !data?.length) fail(back, error ? codeFor(error) : "permission");
  redirect(`${back}?saved=1`);
}

export async function staffProjectAction(fd: FormData) {
  const back = backPath(fd);
  const project = uuid.safeParse(fd.get("project_id"));
  const client = uuid.safeParse(fd.get("client_id"));
  const user = uuid.safeParse(fd.get("user_id"));
  if (!project.success || !client.success || !user.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  const { error } = await supabase
    .from("project_members")
    .insert({ workspace_id: ws, client_id: client.data, project_id: project.data, user_id: user.data });
  if (error) fail(back, codeFor(error));
  redirect(back);
}

export async function unstaffProjectAction(fd: FormData) {
  const back = backPath(fd);
  const id = uuid.safeParse(fd.get("id"));
  if (!id.success) fail(back, "invalid");
  const supabase = await db(back);
  // Soft delete without RETURNING: the removed row is no longer readable.
  const { error } = await supabase.from("project_members").update({ deleted_at: new Date().toISOString() }).eq("id", id.data);
  if (error) fail(back, codeFor(error));
  redirect(back);
}

// ---------------------------------------------------------------------------
// Tasks
// ---------------------------------------------------------------------------
const TaskInput = z.object({
  title: text(300).min(1),
  priority: z.enum(PRIORITIES),
  due_date: optDate,
  description: optText(5000),
});

function readTask(fd: FormData) {
  return TaskInput.safeParse({
    title: fd.get("title") ?? "",
    priority: fd.get("priority") ?? "normal",
    due_date: fd.get("due_date") ?? "",
    description: fd.get("description") ?? "",
  });
}

export async function createTaskAction(fd: FormData) {
  const back = backPath(fd);
  const project = uuid.safeParse(fd.get("project_id"));
  const client = uuid.safeParse(fd.get("client_id"));
  const assignee = optUuid.safeParse(fd.get("assignee") ?? "");
  const input = readTask(fd);
  if (!project.success || !client.success || !input.success || !assignee.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  const { due_date, ...rest } = input.data;
  const data = { id: crypto.randomUUID() };
  const { error } = await supabase.from("tasks").insert({
    ...rest,
    id: data.id,
    due_at: dueAt(due_date),
    workspace_id: ws,
    client_id: client.data,
    project_id: project.data,
  });
  if (error) fail(back, codeFor(error));
  if (assignee.data) {
    const { error: aErr } = await supabase
      .from("task_assignees")
      .insert({ workspace_id: ws, task_id: data.id, user_id: assignee.data });
    if (aErr) fail(back, codeFor(aErr));
  }
  redirect(back);
}

export async function updateTaskAction(fd: FormData) {
  const back = backPath(fd);
  const id = uuid.safeParse(fd.get("id"));
  const input = readTask(fd);
  if (!id.success || !input.success) fail(back, "invalid");
  const supabase = await db(back);
  const { due_date, ...rest } = input.data;
  const { data, error } = await supabase
    .from("tasks")
    .update({ ...rest, due_at: dueAt(due_date) })
    .eq("id", id.data)
    .select("id");
  if (error || !data?.length) fail(back, error ? codeFor(error) : "permission");
  redirect(back);
}

// Status and blocked: the one change assignees may make to their own tasks.
export async function setTaskStatusAction(fd: FormData) {
  const back = backPath(fd);
  const id = uuid.safeParse(fd.get("id"));
  const status = z.enum(TASK_STATUSES).safeParse(fd.get("status"));
  if (!id.success || !status.success) fail(back, "invalid");
  const blocked = fd.get("blocked") === "on";
  const supabase = await db(back);
  const { data, error } = await supabase
    .from("tasks")
    .update({ status: status.data, blocked })
    .eq("id", id.data)
    .select("id");
  if (error || !data?.length) fail(back, error ? codeFor(error) : "permission");
  redirect(back);
}

export async function removeTaskAction(fd: FormData) {
  const back = backPath(fd);
  const id = uuid.safeParse(fd.get("id"));
  if (!id.success) fail(back, "invalid");
  const supabase = await db(back);
  const { error } = await supabase.from("tasks").update({ deleted_at: new Date().toISOString() }).eq("id", id.data);
  if (error) fail(back, codeFor(error));
  redirect(back);
}

export async function assignTaskAction(fd: FormData) {
  const back = backPath(fd);
  const task = uuid.safeParse(fd.get("task_id"));
  const user = uuid.safeParse(fd.get("user_id"));
  if (!task.success || !user.success) fail(back, "invalid");
  const supabase = await db(back);
  const ws = await agencyWorkspaceId(supabase, back);
  const { error } = await supabase.from("task_assignees").insert({ workspace_id: ws, task_id: task.data, user_id: user.data });
  if (error) fail(back, codeFor(error));
  redirect(back);
}

export async function unassignTaskAction(fd: FormData) {
  const back = backPath(fd);
  const id = uuid.safeParse(fd.get("id"));
  if (!id.success) fail(back, "invalid");
  const supabase = await db(back);
  // Soft delete without RETURNING: the removed row is no longer readable.
  const { error } = await supabase.from("task_assignees").update({ deleted_at: new Date().toISOString() }).eq("id", id.data);
  if (error) fail(back, codeFor(error));
  redirect(back);
}
