import Link from "next/link";
import { label } from "@/lib/agency-rules";
import type { Person } from "@/lib/agency";

const ERRORS: Record<string, string> = {
  permission: "Your role doesn't allow that change. Nothing was saved.",
  invalid: "Something in the form wasn't valid. Check the fields and try again.",
  duplicate: "That's already there.",
  context: "Switch to NAMETBC HQ first, then try again.",
  preview: "Preview mode has no database, so nothing can be saved.",
  unknown: "That didn't save. Try again.",
};

export function Notice({ error, saved }: { error?: string | string[]; saved?: string | string[] }) {
  const code = Array.isArray(error) ? error[0] : error;
  if (code) return <p className="notice notice-error" role="alert">{ERRORS[code] ?? ERRORS.unknown}</p>;
  if (saved) return <p className="notice notice-ok" role="status">Saved.</p>;
  return null;
}

export function Pill({ value, tone }: { value: string; tone?: string }) {
  return <span className="pill" data-tone={tone ?? value}>{label(value)}</span>;
}

// Dates are shown as a day. Task deadlines are stored at midday UTC, so the
// day reads the same in any timezone.
export function fmtDate(iso: string | null | undefined) {
  if (!iso) return "—";
  const d = new Date(iso.length === 10 ? `${iso}T12:00:00Z` : iso);
  return d.toLocaleDateString("en-GB", { day: "numeric", month: "short", year: "numeric", timeZone: "UTC" });
}

export const dateInput = (iso: string | null | undefined) => (iso ? iso.slice(0, 10) : "");

export function dueState(iso: string | null | undefined, done = false) {
  if (!iso || done) return null;
  const today = new Date().toISOString().slice(0, 10);
  const day = iso.slice(0, 10);
  if (day < today) return "overdue";
  if (day === today) return "today";
  return null;
}

export function personName(people: Person[], userId: string, viewerId?: string) {
  if (userId === viewerId) return "You";
  return people.find((p) => p.user_id === userId)?.display_name ?? "Team member";
}

export function Crumbs({ items }: { items: { href?: string; label: string }[] }) {
  return (
    <nav className="crumbs" aria-label="Breadcrumb">
      {items.map((it, i) => (
        <span key={i}>
          {it.href ? <Link href={it.href}>{it.label}</Link> : <span aria-current="page">{it.label}</span>}
          {i < items.length - 1 ? <span aria-hidden> / </span> : null}
        </span>
      ))}
    </nav>
  );
}

export function EmptyState({ title, children }: { title: string; children?: React.ReactNode }) {
  return (
    <div className="module-card">
      <h2 style={{ fontSize: 18 }}>{title}</h2>
      {children ? <p className="page-sub">{children}</p> : null}
    </div>
  );
}
