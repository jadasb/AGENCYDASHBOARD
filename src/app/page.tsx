import { Suspense } from "react";
import { redirect } from "next/navigation";
import { switchWorkspace } from "./actions";
import { getShellSession } from "@/lib/session";

const SWATCHES = {
  personal: ["#0E0E0E", "#B5180F", "#6E1A1C", "#C98B8F", "#EEEAE3"],
  agency: ["#2B1A12", "#E2621B", "#F3E9DC"],
} as const;

export default function Home() {
  return (
    <Suspense fallback={<main className="center-page" />}>
      <Entry />
    </Suspense>
  );
}

// Opens the active workspace, or asks which one to open.
async function Entry() {
  const session = await getShellSession();
  if (!session) redirect("/login");
  if (session.current) redirect(`/${session.current.kind}`);

  return (
    <main className="center-page">
      <div style={{ display: "grid", gap: 24, justifyItems: "center" }}>
        <div style={{ textAlign: "center" }}>
          <h1 className="page-title">Choose a workspace</h1>
          <p className="page-sub">You can switch at any time from the top bar.</p>
        </div>
        <div className="choose">
          {session.memberships.map((m) => (
            <form key={m.id} action={switchWorkspace}>
              <input type="hidden" name="workspace_id" value={m.id} />
              <input type="hidden" name="space" value={m.kind} />
              <button className="choose-card" type="submit" style={{ width: "100%" }}>
                <span className="choose-swatch" aria-hidden>
                  {SWATCHES[m.kind].map((c) => <span key={c} style={{ background: c }} />)}
                </span>
                <span>
                  <strong style={{ display: "block", fontSize: 17 }}>{m.name}</strong>
                  <span style={{ color: "var(--muted)", fontSize: 14 }}>{m.kind === "personal" ? "Personal" : "Agency"}</span>
                </span>
              </button>
            </form>
          ))}
        </div>
      </div>
    </main>
  );
}
