import "server-only";
import { io } from "next/cache";
import type { SpaceKey } from "./spaces";

export type Membership = { id: string; kind: SpaceKey; name: string; role: string };
export type ShellSession = {
  mode: "live" | "preview";
  userName: string;
  memberships: Membership[];
  current: Membership | null;
};

// Preview mode: local development with no Supabase project configured yet.
// It shows the empty shell only (no records, no sample figures) and is
// impossible in production builds.
export function isPreviewMode() {
  return process.env.NODE_ENV !== "production" && !process.env.NEXT_PUBLIC_SUPABASE_URL;
}

const PREVIEW_MEMBERSHIPS: Membership[] = [
  { id: "preview-personal", kind: "personal", name: "JA WAR ROOM HQ", role: "owner" },
  { id: "preview-agency", kind: "agency", name: "NAMETBC HQ", role: "founder" },
];

export async function getShellSession(viewing?: SpaceKey): Promise<ShellSession | null> {
  if (isPreviewMode()) {
    return {
      mode: "preview",
      userName: "Preview",
      memberships: PREVIEW_MEMBERSHIPS,
      current: viewing ? PREVIEW_MEMBERSHIPS.find((m) => m.kind === viewing) ?? null : null,
    };
  }

  // Signed-in data is per request: never prerender it (the auth client reads the clock).
  await io();
  const { createClient } = await import("./supabase/server");
  const supabase = await createClient();
  const { data: claims } = await supabase.auth.getClaims();
  if (!claims?.claims) return null;

  const [{ data: rows }, { data: current }, { data: profile }] = await Promise.all([
    supabase.from("workspace_members").select("role, workspaces(id, kind, name)").eq("user_id", claims.claims.sub),
    supabase.rpc("current_workspace").maybeSingle<Membership>(),
    supabase.from("profiles").select("display_name").eq("user_id", claims.claims.sub).maybeSingle(),
  ]);

  const memberships = (rows ?? []).flatMap((r) => {
    const w = r.workspaces as unknown as Omit<Membership, "role"> | null;
    return w ? [{ ...w, role: String(r.role) }] : [];
  });

  return {
    mode: "live",
    userName: profile?.display_name || String(claims.claims.email ?? ""),
    memberships,
    current: current ?? null,
  };
}
