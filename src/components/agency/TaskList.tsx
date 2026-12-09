import Link from "next/link";
import { X } from "lucide-react";
import {
  assignTaskAction,
  removeTaskAction,
  setTaskStatusAction,
  unassignTaskAction,
  updateTaskAction,
} from "@/app/[space]/agency-actions";
import { PRIORITIES, TASK_STATUSES, label } from "@/lib/agency-rules";
import type { Person, TaskRow, Viewer } from "@/lib/agency";
import { AutoSubmitCheckbox, AutoSubmitSelect } from "./AutoSubmit";
import { Pill, dateInput, dueState, fmtDate, personName } from "./ui";

type Props = {
  tasks: TaskRow[];
  viewer: Viewer | null;
  people: Person[];
  back: string;
  // Which tasks the viewer leads (founder, or lead of the client's department).
  leads: (task: TaskRow) => boolean;
  showContext?: boolean;
  emptyText: string;
};

export function TaskList({ tasks, viewer, people, back, leads, showContext, emptyText }: Props) {
  if (!tasks.length) return <p className="muted-line">{emptyText}</p>;
  return (
    <ul className="task-list">
      {tasks.map((t) => {
        const isLead = leads(t);
        const mine = t.task_assignees.some((a) => a.user_id === viewer?.userId);
        const canStatus = isLead || mine;
        const due = dueState(t.due_at, t.status === "done");
        const assigned = t.task_assignees.map((a) => a.user_id);
        return (
          <li key={t.id} className="task" data-status={t.status} data-blocked={t.blocked}>
            <div className="task-main">
              <div className="task-title-row">
                <span className="task-title">{t.title}</span>
                {t.priority !== "normal" ? <Pill value={t.priority} /> : null}
                {t.blocked ? <span className="pill" data-tone="blocked">Blocked</span> : null}
              </div>
              <div className="task-meta">
                <span data-due={due ?? undefined}>
                  {t.due_at ? `Due ${fmtDate(t.due_at)}` : "No deadline"}
                  {due === "overdue" ? " · overdue" : due === "today" ? " · today" : ""}
                </span>
                {showContext && t.projects ? (
                  <Link href={`/agency/projects/${t.projects.id}`}>
                    {t.clients?.name ? `${t.clients.name} · ` : ""}
                    {t.projects.name}
                  </Link>
                ) : null}
                <span>
                  {assigned.length
                    ? assigned.map((u) => personName(people, u, viewer?.userId)).join(", ")
                    : "Unassigned"}
                </span>
              </div>
            </div>

            {canStatus ? (
              <form action={setTaskStatusAction} className="task-status">
                <input type="hidden" name="id" value={t.id} />
                <input type="hidden" name="back" value={back} />
                <label className="sr-only" htmlFor={`st-${t.id}`}>Status of {t.title}</label>
                <AutoSubmitSelect id={`st-${t.id}`} name="status" defaultValue={t.status} className="input input-sm">
                  {TASK_STATUSES.map((s) => (
                    <option key={s} value={s}>{label(s)}</option>
                  ))}
                </AutoSubmitSelect>
                <label className="check">
                  <AutoSubmitCheckbox name="blocked" defaultChecked={t.blocked} /> Blocked
                </label>
                <noscript><button className="btn btn-sm">Save</button></noscript>
              </form>
            ) : (
              <Pill value={t.status} />
            )}

            {isLead ? (
              <details className="task-edit">
                <summary className="btn btn-ghost btn-sm">Edit</summary>
                <div className="task-edit-body">
                  <form action={updateTaskAction} className="form-grid">
                    <input type="hidden" name="id" value={t.id} />
                    <input type="hidden" name="back" value={back} />
                    <label className="field field-wide">
                      <span>Title</span>
                      <input className="input" name="title" defaultValue={t.title} required maxLength={300} />
                    </label>
                    <label className="field">
                      <span>Priority</span>
                      <select className="input" name="priority" defaultValue={t.priority}>
                        {PRIORITIES.map((p) => <option key={p} value={p}>{label(p)}</option>)}
                      </select>
                    </label>
                    <label className="field">
                      <span>Deadline</span>
                      <input className="input" type="date" name="due_date" defaultValue={dateInput(t.due_at)} />
                    </label>
                    <label className="field field-wide">
                      <span>Details</span>
                      <textarea className="input" name="description" rows={2} defaultValue={t.description ?? ""} />
                    </label>
                    <div className="form-actions"><button className="btn btn-primary btn-sm">Save task</button></div>
                  </form>

                  <div className="assignees">
                    <span className="field-label">Assigned</span>
                    {t.task_assignees.map((a) => (
                      <form key={a.id} action={unassignTaskAction} className="chip">
                        <input type="hidden" name="id" value={a.id} />
                        <input type="hidden" name="back" value={back} />
                        {personName(people, a.user_id, viewer?.userId)}
                        <button className="chip-x" aria-label={`Remove ${personName(people, a.user_id)} from ${t.title}`}>
                          <X size={12} />
                        </button>
                      </form>
                    ))}
                    {people.filter((p) => !assigned.includes(p.user_id)).length ? (
                      <form action={assignTaskAction} className="inline-form">
                        <input type="hidden" name="task_id" value={t.id} />
                        <input type="hidden" name="back" value={back} />
                        <select className="input input-sm" name="user_id" aria-label={`Assign someone to ${t.title}`} required defaultValue="">
                          <option value="" disabled>Assign…</option>
                          {people.filter((p) => !assigned.includes(p.user_id)).map((p) => (
                            <option key={p.user_id} value={p.user_id}>{p.display_name}</option>
                          ))}
                        </select>
                        <button className="btn btn-sm">Assign</button>
                      </form>
                    ) : null}
                  </div>

                  <form action={removeTaskAction}>
                    <input type="hidden" name="id" value={t.id} />
                    <input type="hidden" name="back" value={back} />
                    <button className="btn btn-ghost btn-sm btn-danger">Remove task</button>
                  </form>
                </div>
              </details>
            ) : null}
          </li>
        );
      })}
    </ul>
  );
}
