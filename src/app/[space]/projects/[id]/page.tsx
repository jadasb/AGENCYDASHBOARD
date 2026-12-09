import { Suspense } from "react";
import Link from "next/link";
import { notFound } from "next/navigation";
import { X } from "lucide-react";
import { createTaskAction, staffProjectAction, unstaffProjectAction, updateProjectAction } from "../../agency-actions";
import { NewTaskFields, ProjectFields } from "@/components/agency/forms";
import { TaskList } from "@/components/agency/TaskList";
import { Crumbs, Notice, Pill, fmtDate, personName } from "@/components/agency/ui";
import { agencyDataAvailable, canLead, clientDepartment, getProject, getViewer, listPeople, listServices } from "@/lib/agency";
import { TASK_STATUSES, label } from "@/lib/agency-rules";

// Signed-in, per-user content: rendered per request, so not validated for instant navigation.
export const instant = false;

export default function ProjectPage(props: PageProps<"/[space]/projects/[id]">) {
  return (
    <Suspense fallback={null}>
      <ProjectContent {...props} />
    </Suspense>
  );
}

const UUID = /^[0-9a-f-]{36}$/i;

async function ProjectContent({ params, searchParams }: PageProps<"/[space]/projects/[id]">) {
  const { space, id } = await params;
  if (space !== "agency" || !UUID.test(id) || !agencyDataAvailable()) notFound();
  const sp = await searchParams;

  const [viewer, found, services, people] = await Promise.all([getViewer(), getProject(id), listServices(), listPeople()]);
  if (!found) notFound();
  const { project, tasks, members } = found;
  const leads = canLead(viewer, await clientDepartment(project.client_id));
  const back = `/agency/projects/${project.id}`;
  const staffed = members.map((m) => m.user_id);

  return (
    <>
      <Crumbs
        items={[
          { href: "/agency/projects?view=projects", label: "Projects" },
          ...(project.clients ? [{ href: `/agency/clients/${project.clients.id}`, label: project.clients.name }] : []),
          { label: project.name },
        ]}
      />
      <div className="page-head">
        <div>
          <h1 className="page-title">{project.name}</h1>
          <p className="page-sub">
            <Pill value={project.status} />
            {project.services ? ` · ${project.services.name}` : ""}
            {project.start_date ? ` · starts ${fmtDate(project.start_date)}` : ""}
            {project.due_date ? ` · due ${fmtDate(project.due_date)}` : ""}
          </p>
          {project.description ? <p className="page-sub pre">{project.description}</p> : null}
        </div>
      </div>
      <Notice error={sp.error} saved={sp.saved} />

      {leads ? (
        <details className="panel">
          <summary className="panel-summary">New task</summary>
          <form action={createTaskAction} className="form-grid">
            <input type="hidden" name="project_id" value={project.id} />
            <input type="hidden" name="client_id" value={project.client_id} />
            <input type="hidden" name="back" value={back} />
            <NewTaskFields people={people} />
            <div className="form-actions"><button className="btn btn-primary">Add task</button></div>
          </form>
        </details>
      ) : null}

      {TASK_STATUSES.map((s) => {
        const group = tasks.filter((t) => t.status === s);
        return (
          <section key={s} className="panel">
            <h2 className="panel-title">{label(s)} <span className="count">{group.length}</span></h2>
            <TaskList
              tasks={group}
              viewer={viewer}
              people={people}
              back={back}
              leads={() => leads}
              emptyText="Nothing here."
            />
          </section>
        );
      })}

      <div className="split">
        <section className="panel">
          <h2 className="panel-title">Team on this project</h2>
          <p className="muted-line">People on the team can see the whole project. Only assignees can update a task.</p>
          <div className="assignees">
            {members.length ? null : <span className="muted-line">Nobody yet.</span>}
            {members.map((m) =>
              leads ? (
                <form key={m.id} action={unstaffProjectAction} className="chip">
                  <input type="hidden" name="id" value={m.id} />
                  <input type="hidden" name="back" value={back} />
                  {personName(people, m.user_id, viewer?.userId)}
                  <button className="chip-x" aria-label={`Remove ${personName(people, m.user_id)} from the project`}><X size={12} /></button>
                </form>
              ) : (
                <span key={m.id} className="chip">{personName(people, m.user_id, viewer?.userId)}</span>
              ),
            )}
            {leads && people.some((p) => !staffed.includes(p.user_id)) ? (
              <form action={staffProjectAction} className="inline-form">
                <input type="hidden" name="project_id" value={project.id} />
                <input type="hidden" name="client_id" value={project.client_id} />
                <input type="hidden" name="back" value={back} />
                <select className="input input-sm" name="user_id" required defaultValue="" aria-label="Add someone to the project">
                  <option value="" disabled>Add person…</option>
                  {people.filter((p) => !staffed.includes(p.user_id)).map((p) => (
                    <option key={p.user_id} value={p.user_id}>{p.display_name}</option>
                  ))}
                </select>
                <button className="btn btn-sm">Add</button>
              </form>
            ) : null}
          </div>
        </section>

        {leads ? (
          <details className="panel">
            <summary className="panel-summary">Edit project</summary>
            <form action={updateProjectAction} className="form-grid">
              <input type="hidden" name="id" value={project.id} />
              <ProjectFields project={project} services={services} />
              <div className="form-actions"><button className="btn btn-primary">Save project</button></div>
            </form>
          </details>
        ) : null}
      </div>
      {project.clients ? (
        <p className="muted-line"><Link href={`/agency/clients/${project.clients.id}`}>Back to {project.clients.name}</Link></p>
      ) : null}
    </>
  );
}
