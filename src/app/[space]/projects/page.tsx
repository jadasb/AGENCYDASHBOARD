import { Suspense } from "react";
import Link from "next/link";
import { notFound } from "next/navigation";
import { TaskList } from "@/components/agency/TaskList";
import { EmptyState, Notice, Pill, fmtDate } from "@/components/agency/ui";
import { agencyDataAvailable, canLead, getViewer, listClients, listPeople, listProjects, listTasks } from "@/lib/agency";
import { PROJECT_STATUSES, label } from "@/lib/agency-rules";

// Signed-in, per-user content: rendered per request, so not validated for instant navigation.
export const instant = false;

export default function ProjectsPage(props: PageProps<"/[space]/projects">) {
  return (
    <Suspense fallback={null}>
      <ProjectsContent {...props} />
    </Suspense>
  );
}

async function ProjectsContent({ params, searchParams }: PageProps<"/[space]/projects">) {
  const { space } = await params;
  if (space !== "agency") notFound();
  const sp = await searchParams;

  if (!agencyDataAvailable()) {
    return <EmptyState title="No database connected">Projects and tasks appear here once Supabase is configured.</EmptyState>;
  }

  const view = sp.view === "projects" ? "projects" : sp.view === "all" ? "all" : "mine";
  const [viewer, projects, tasks, clients, people] = await Promise.all([
    getViewer(),
    listProjects(),
    listTasks({ openOnly: true }),
    listClients(),
    listPeople(),
  ]);
  const deptOf = new Map(clients.map((c) => [c.id, c.department_id]));
  const leadsTask = (t: { client_id: string }) => canLead(viewer, deptOf.get(t.client_id));
  const mine = tasks.filter((t) => t.task_assignees.some((a) => a.user_id === viewer?.userId));
  // Actions return here; the view resets to My tasks after a change.
  const back = "/agency/projects";

  return (
    <>
      <div className="page-head">
        <div>
          <p className="eyebrow">NAMETBC HQ</p>
          <h1 className="page-title">Projects</h1>
          <p className="page-sub">Projects and tasks. Deadlines and assignments are set by people, never automatically.</p>
        </div>
      </div>
      <Notice error={sp.error} />

      <nav className="filter-row" aria-label="View">
        <Link href="/agency/projects" className="filter" aria-current={view === "mine" ? "true" : undefined}>
          My tasks <span>{mine.length}</span>
        </Link>
        <Link href="/agency/projects?view=all" className="filter" aria-current={view === "all" ? "true" : undefined}>
          All open tasks <span>{tasks.length}</span>
        </Link>
        <Link href="/agency/projects?view=projects" className="filter" aria-current={view === "projects" ? "true" : undefined}>
          Projects <span>{projects.length}</span>
        </Link>
      </nav>

      {view === "projects" ? (
        projects.length ? (
          PROJECT_STATUSES.map((s) => {
            const group = projects.filter((p) => p.status === s);
            if (!group.length) return null;
            return (
              <section key={s} className="panel">
                <h2 className="panel-title">{label(s)} <span className="count">{group.length}</span></h2>
                <ul className="link-list">
                  {group.map((p) => {
                    const open = tasks.filter((t) => t.project_id === p.id).length;
                    return (
                      <li key={p.id}>
                        <span>
                          <Link href={`/agency/projects/${p.id}`}>{p.name}</Link>
                          <span className="muted-cell"> · {p.clients?.name ?? "Client"}</span>
                        </span>
                        <span className="muted-cell">
                          {open} open task{open === 1 ? "" : "s"}
                          {p.due_date ? ` · due ${fmtDate(p.due_date)}` : ""}
                        </span>
                      </li>
                    );
                  })}
                </ul>
              </section>
            );
          })
        ) : (
          <p className="muted-line">
            No projects yet. Founders and department leads create projects from a client&apos;s page.
          </p>
        )
      ) : (
        <section className="panel">
          <TaskList
            tasks={view === "mine" ? mine : tasks}
            viewer={viewer}
            people={people}
            back={back}
            leads={leadsTask}
            showContext
            emptyText={view === "mine" ? "Nothing assigned to you right now." : "No open tasks."}
          />
        </section>
      )}
      <p className="muted-line">
        Ordered urgent first, then by deadline. <Pill value="done" /> tasks are hidden here and stay on their project.
      </p>
    </>
  );
}
