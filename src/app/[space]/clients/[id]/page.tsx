import { Suspense } from "react";
import Link from "next/link";
import { notFound } from "next/navigation";
import { X } from "lucide-react";
import { addContactAction, createProjectAction, removeContactAction, updateClientAction } from "../../agency-actions";
import { ClientFields, ProjectFields } from "@/components/agency/forms";
import { Crumbs, Notice, Pill, fmtDate } from "@/components/agency/ui";
import { agencyDataAvailable, canLead, getClient, getViewer, listDepartments, listServices } from "@/lib/agency";
import { label } from "@/lib/agency-rules";

// Signed-in, per-user content: rendered per request, so not validated for instant navigation.
export const instant = false;

export default function ClientPage(props: PageProps<"/[space]/clients/[id]">) {
  return (
    <Suspense fallback={null}>
      <ClientContent {...props} />
    </Suspense>
  );
}

const UUID = /^[0-9a-f-]{36}$/i;

async function ClientContent({ params, searchParams }: PageProps<"/[space]/clients/[id]">) {
  const { space, id } = await params;
  if (space !== "agency" || !UUID.test(id) || !agencyDataAvailable()) notFound();
  const sp = await searchParams;

  const [viewer, found, departments, services] = await Promise.all([
    getViewer(),
    getClient(id),
    listDepartments(),
    listServices(),
  ]);
  // Not found and not allowed look the same, so ids can't be probed.
  if (!found) notFound();
  const { client, contacts, projects } = found;
  const leads = canLead(viewer, client.department_id);
  const back = `/agency/clients/${client.id}`;

  return (
    <>
      <Crumbs items={[{ href: "/agency/clients", label: "Clients" }, { label: client.name }]} />
      <div className="page-head">
        <div>
          <h1 className="page-title">{client.name}</h1>
          <p className="page-sub">
            <Pill value={client.status} /> · {label(client.engagement_type)} · {client.departments?.name}
            {client.start_date ? ` · since ${fmtDate(client.start_date)}` : ""}
          </p>
        </div>
      </div>
      <Notice error={sp.error} saved={sp.saved} />

      <div className="split">
        <section className="panel">
          <h2 className="panel-title">Projects</h2>
          {projects.length ? (
            <ul className="link-list">
              {projects.map((p) => (
                <li key={p.id}>
                  <Link href={`/agency/projects/${p.id}`}>{p.name}</Link>
                  <span className="muted-cell">
                    <Pill value={p.status} />
                    {p.due_date ? ` · due ${fmtDate(p.due_date)}` : ""}
                  </span>
                </li>
              ))}
            </ul>
          ) : (
            <p className="muted-line">No projects yet.</p>
          )}
          {leads ? (
            <details className="sub-panel">
              <summary className="btn btn-sm">New project</summary>
              <form action={createProjectAction} className="form-grid">
                <input type="hidden" name="client_id" value={client.id} />
                <input type="hidden" name="back" value={back} />
                <ProjectFields services={services} />
                <div className="form-actions"><button className="btn btn-primary">Create project</button></div>
              </form>
            </details>
          ) : null}
        </section>

        <section className="panel">
          <h2 className="panel-title">Main contacts</h2>
          {leads ? (
            <>
              {contacts.length ? (
                <ul className="link-list">
                  {contacts.map((c) => (
                    <li key={c.id}>
                      <span>
                        <strong>{c.name}</strong>
                        {c.title ? `, ${c.title}` : ""}
                        <br />
                        <span className="muted-cell">{[c.email, c.phone].filter(Boolean).join(" · ") || "No contact details"}</span>
                      </span>
                      <form action={removeContactAction}>
                        <input type="hidden" name="id" value={c.id} />
                        <input type="hidden" name="back" value={back} />
                        <button className="icon-btn" aria-label={`Remove ${c.name}`}><X size={14} /></button>
                      </form>
                    </li>
                  ))}
                </ul>
              ) : (
                <p className="muted-line">No contacts yet.</p>
              )}
              <details className="sub-panel">
                <summary className="btn btn-sm">Add contact</summary>
                <form action={addContactAction} className="form-grid">
                  <input type="hidden" name="client_id" value={client.id} />
                  <input type="hidden" name="back" value={back} />
                  <label className="field"><span>Name</span><input className="input" name="name" required maxLength={200} /></label>
                  <label className="field"><span>Role</span><input className="input" name="title" maxLength={200} /></label>
                  <label className="field"><span>Email</span><input className="input" type="email" name="email" maxLength={320} /></label>
                  <label className="field"><span>Phone</span><input className="input" name="phone" maxLength={50} /></label>
                  <p className="field-wide muted-line">Contacts are a record only. They get no access to the system (the client portal comes later).</p>
                  <div className="form-actions"><button className="btn btn-primary">Add contact</button></div>
                </form>
              </details>
            </>
          ) : (
            <p className="muted-line">Contacts are visible to founders and the client&apos;s department lead.</p>
          )}
        </section>
      </div>

      <section className="panel">
        <h2 className="panel-title">Details</h2>
        {leads ? (
          <form action={updateClientAction} className="form-grid">
            <input type="hidden" name="id" value={client.id} />
            <ClientFields client={client} departments={departments} services={services} departmentLocked={!viewer?.isFounder} />
            <div className="form-actions"><button className="btn btn-primary">Save changes</button></div>
          </form>
        ) : (
          <dl className="facts">
            <dt>Services</dt>
            <dd>{client.client_services.map((s) => s.services?.name).filter(Boolean).join(", ") || "—"}</dd>
            <dt>Notes</dt>
            <dd className="pre">{client.notes || "—"}</dd>
          </dl>
        )}
      </section>
    </>
  );
}
