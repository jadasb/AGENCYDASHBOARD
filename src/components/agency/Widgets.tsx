import Link from "next/link";
import type { ClientRow, Person, TaskRow, Viewer } from "@/lib/agency";
import { Pill, dueState, fmtDate, personName } from "./ui";

// Live agency widgets. They show only what the signed-in user may see (the
// database filters the rows); there are no sample figures.

export function DeadlinesWidget({ tasks, people, viewer }: { tasks: TaskRow[]; people: Person[]; viewer: Viewer | null }) {
  if (!tasks.length) {
    return <div className="empty">No open tasks. Deadlines appear here once tasks are added to projects.</div>;
  }
  const top = tasks.slice(0, 6);
  const load = new Map<string, number>();
  for (const t of tasks) for (const a of t.task_assignees) load.set(a.user_id, (load.get(a.user_id) ?? 0) + 1);
  const unassigned = tasks.filter((t) => !t.task_assignees.length).length;
  return (
    <div className="widget-body">
      <ul className="mini-list">
        {top.map((t) => {
          const due = dueState(t.due_at);
          return (
            <li key={t.id}>
              <Link href={t.project_id ? `/agency/projects/${t.project_id}` : "/agency/projects?view=all"}>{t.title}</Link>
              <span className="mini-meta">
                {t.priority === "urgent" || t.priority === "high" ? <Pill value={t.priority} /> : null}
                {t.blocked ? <span className="pill" data-tone="blocked">Blocked</span> : null}
                <span data-due={due ?? undefined}>{t.due_at ? fmtDate(t.due_at) : "No deadline"}</span>
              </span>
            </li>
          );
        })}
      </ul>
      <p className="mini-foot">
        {[...load]
          .sort((a, b) => b[1] - a[1])
          .slice(0, 4)
          .map(([u, n]) => `${personName(people, u, viewer?.userId)} ${n}`)
          .join(" · ")}
        {unassigned ? `${load.size ? " · " : ""}Unassigned ${unassigned}` : ""}
        {tasks.length > top.length ? (
          <>
            {" · "}
            <Link href="/agency/projects?view=all">All {tasks.length} open</Link>
          </>
        ) : null}
      </p>
    </div>
  );
}

export function ClientsWidget({ clients, tasks }: { clients: ClientRow[]; tasks: TaskRow[] }) {
  const current = clients.filter((c) => c.status !== "ended");
  if (!current.length) {
    return <div className="empty">No clients yet. Founders add clients in the Clients module.</div>;
  }
  return (
    <div className="widget-body">
      <ul className="mini-list">
        {current.slice(0, 7).map((c) => {
          const next = tasks
            .filter((t) => t.client_id === c.id && t.due_at)
            .sort((a, b) => a.due_at!.localeCompare(b.due_at!))[0];
          return (
            <li key={c.id}>
              <Link href={`/agency/clients/${c.id}`}>{c.name}</Link>
              <span className="mini-meta">
                <Pill value={c.status} />
                <span>{next ? `Next: ${fmtDate(next.due_at)}` : "Nothing due"}</span>
              </span>
            </li>
          );
        })}
      </ul>
      {current.length > 7 ? <p className="mini-foot"><Link href="/agency/clients">All {current.length} clients</Link></p> : null}
    </div>
  );
}
