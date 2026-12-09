import { Suspense } from "react";
import Link from "next/link";
import { notFound } from "next/navigation";
import { createClientAction } from "../agency-actions";
import { ClientFields } from "@/components/agency/forms";
import { EmptyState, Notice, Pill, fmtDate } from "@/components/agency/ui";
import { agencyDataAvailable, getViewer, listClients, listDepartments, listServices } from "@/lib/agency";
import { CLIENT_STATUSES, label } from "@/lib/agency-rules";

// Signed-in, per-user content: rendered per request, so not validated for instant navigation.
export const instant = false;

export default function ClientsPage(props: PageProps<"/[space]/clients">) {
  return (
    <Suspense fallback={null}>
      <ClientsContent {...props} />
    </Suspense>
  );
}

async function ClientsContent({ params, searchParams }: PageProps<"/[space]/clients">) {
  const { space } = await params;
  if (space !== "agency") notFound();
  const sp = await searchParams;

  if (!agencyDataAvailable()) {
    return <EmptyState title="No database connected">Clients appear here once Supabase is configured.</EmptyState>;
  }

  const [viewer, clients, departments, services] = await Promise.all([
    getViewer(),
    listClients(),
    listDepartments(),
    listServices(),
  ]);
  const filter = typeof sp.status === "string" && (CLIENT_STATUSES as readonly string[]).includes(sp.status) ? sp.status : null;
  const shown = filter ? clients.filter((c) => c.status === filter) : clients;
  const counts = new Map(CLIENT_STATUSES.map((s) => [s, clients.filter((c) => c.status === s).length]));

  return (
    <>
      <div className="page-head">
        <div>
          <p className="eyebrow">NAMETBC HQ</p>
          <h1 className="page-title">Clients</h1>
          <p className="page-sub">
            {viewer?.isFounder
              ? "Every client in the agency."
              : "Clients you lead or are staffed on. Founders add new clients."}
          </p>
        </div>
      </div>
      <Notice error={sp.error} />

      {viewer?.isFounder ? (
        <details className="panel" open={clients.length === 0}>
          <summary className="panel-summary">New client</summary>
          <form action={createClientAction} className="form-grid">
            <ClientFields departments={departments} services={services} />
            <div className="form-actions"><button className="btn btn-primary">Add client</button></div>
          </form>
        </details>
      ) : null}

      <nav className="filter-row" aria-label="Filter by status">
        <Link href="/agency/clients" className="filter" aria-current={!filter ? "true" : undefined}>
          All <span>{clients.length}</span>
        </Link>
        {CLIENT_STATUSES.map((s) => (
          <Link key={s} href={`/agency/clients?status=${s}`} className="filter" aria-current={filter === s ? "true" : undefined}>
            {label(s)} <span>{counts.get(s)}</span>
          </Link>
        ))}
      </nav>

      {shown.length ? (
        <div className="table-wrap">
          <table className="table">
            <thead>
              <tr>
                <th>Client</th>
                <th>Status</th>
                <th>Engagement</th>
                <th>Department</th>
                <th>Services</th>
                <th>Since</th>
              </tr>
            </thead>
            <tbody>
              {shown.map((c) => (
                <tr key={c.id}>
                  <td><Link className="row-link" href={`/agency/clients/${c.id}`}>{c.name}</Link></td>
                  <td><Pill value={c.status} /></td>
                  <td>{label(c.engagement_type)}</td>
                  <td>{c.departments?.name ?? "—"}</td>
                  <td className="muted-cell">
                    {c.client_services.map((s) => s.services?.name).filter(Boolean).join(", ") || "—"}
                  </td>
                  <td>{fmtDate(c.start_date)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      ) : (
        <p className="muted-line">
          {clients.length ? "No clients with this status." : viewer?.isFounder ? "No clients yet. Add the first one above." : "No clients to show for your role yet."}
        </p>
      )}
    </>
  );
}
