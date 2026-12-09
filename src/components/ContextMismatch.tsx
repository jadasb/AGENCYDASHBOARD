import { switchWorkspace } from "@/app/actions";
import type { Membership } from "@/lib/session";

export function ContextMismatch({ target, current }: { target: Membership; current: Membership | null }) {
  return (
    <div className="module-card">
      <p className="eyebrow">Workspace</p>
      <h1 className="page-title">Switch to {target.name} to see this</h1>
      <p className="page-sub">
        {current ? `You are working in ${current.name}. ` : ""}
        Each workspace&apos;s data is only visible while that workspace is active, so the two never mix.
      </p>
      <form action={switchWorkspace}>
        <input type="hidden" name="workspace_id" value={target.id} />
        <input type="hidden" name="space" value={target.kind} />
        <button className="btn btn-primary" type="submit">Switch to {target.name}</button>
      </form>
    </div>
  );
}
