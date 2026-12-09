import {
  CLIENT_STATUSES,
  ENGAGEMENT_TYPES,
  PRIORITIES,
  PROJECT_STATUSES,
  label,
} from "@/lib/agency-rules";
import type { ClientRow, Person, ProjectRow, Ref } from "@/lib/agency";
import { dateInput } from "./ui";

export function ClientFields({
  client,
  departments,
  services,
  departmentLocked,
}: {
  client?: ClientRow;
  departments: Ref[];
  services: Ref[];
  departmentLocked?: boolean;
}) {
  const bought = new Set(client?.client_services.map((s) => s.service_id) ?? []);
  return (
    <>
      <label className="field field-wide">
        <span>Client name</span>
        <input className="input" name="name" required maxLength={200} defaultValue={client?.name} />
      </label>
      <label className="field">
        <span>Department</span>
        {departmentLocked && client ? (
          <>
            <input type="hidden" name="department_id" value={client.department_id} />
            <input className="input" value={client.departments?.name ?? ""} disabled />
          </>
        ) : (
          <select className="input" name="department_id" required defaultValue={client?.department_id ?? ""}>
            <option value="" disabled>Choose…</option>
            {departments.map((d) => <option key={d.id} value={d.id}>{d.name}</option>)}
          </select>
        )}
      </label>
      <label className="field">
        <span>Status</span>
        <select className="input" name="status" defaultValue={client?.status ?? "pipeline"}>
          {CLIENT_STATUSES.map((s) => <option key={s} value={s}>{label(s)}</option>)}
        </select>
      </label>
      <label className="field">
        <span>Engagement</span>
        <select className="input" name="engagement_type" defaultValue={client?.engagement_type ?? ""}>
          <option value="">Not set</option>
          {ENGAGEMENT_TYPES.map((s) => <option key={s} value={s}>{label(s)}</option>)}
        </select>
      </label>
      <label className="field">
        <span>Start date</span>
        <input className="input" type="date" name="start_date" defaultValue={dateInput(client?.start_date)} />
      </label>
      <fieldset className="field field-wide">
        <legend>Services bought</legend>
        <div className="check-grid">
          {services.map((s) => (
            <label key={s.id} className="check">
              <input type="checkbox" name="service_id" value={s.id} defaultChecked={bought.has(s.id)} /> {s.name}
            </label>
          ))}
        </div>
      </fieldset>
      <label className="field field-wide">
        <span>Internal notes</span>
        <textarea className="input" name="notes" rows={3} maxLength={5000} defaultValue={client?.notes ?? ""} />
      </label>
    </>
  );
}

export function ProjectFields({ project, services }: { project?: ProjectRow; services: Ref[] }) {
  return (
    <>
      <label className="field field-wide">
        <span>Project name</span>
        <input className="input" name="name" required maxLength={200} defaultValue={project?.name} />
      </label>
      <label className="field">
        <span>Status</span>
        <select className="input" name="status" defaultValue={project?.status ?? "briefing"}>
          {PROJECT_STATUSES.map((s) => <option key={s} value={s}>{label(s)}</option>)}
        </select>
      </label>
      <label className="field">
        <span>Service</span>
        <select className="input" name="service_id" defaultValue={project?.service_id ?? ""}>
          <option value="">Not set</option>
          {services.map((s) => <option key={s.id} value={s.id}>{s.name}</option>)}
        </select>
      </label>
      <label className="field">
        <span>Start date</span>
        <input className="input" type="date" name="start_date" defaultValue={dateInput(project?.start_date)} />
      </label>
      <label className="field">
        <span>Due date</span>
        <input className="input" type="date" name="due_date" defaultValue={dateInput(project?.due_date)} />
      </label>
      <label className="field field-wide">
        <span>Brief</span>
        <textarea className="input" name="description" rows={3} maxLength={5000} defaultValue={project?.description ?? ""} />
      </label>
    </>
  );
}

export function NewTaskFields({ people }: { people: Person[] }) {
  return (
    <>
      <label className="field field-wide">
        <span>Task</span>
        <input className="input" name="title" required maxLength={300} />
      </label>
      <label className="field">
        <span>Priority</span>
        <select className="input" name="priority" defaultValue="normal">
          {PRIORITIES.map((p) => <option key={p} value={p}>{label(p)}</option>)}
        </select>
      </label>
      <label className="field">
        <span>Deadline</span>
        <input className="input" type="date" name="due_date" />
      </label>
      <label className="field">
        <span>Assign to</span>
        <select className="input" name="assignee" defaultValue="">
          <option value="">Nobody yet</option>
          {people.map((p) => <option key={p.user_id} value={p.user_id}>{p.display_name}</option>)}
        </select>
      </label>
      <label className="field field-wide">
        <span>Details</span>
        <textarea className="input" name="description" rows={2} maxLength={5000} />
      </label>
    </>
  );
}
