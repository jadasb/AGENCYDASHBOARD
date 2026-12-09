import { Suspense } from "react";
import { notFound, redirect } from "next/navigation";
import { ShellFrame } from "@/components/ShellFrame";
import { ContextMismatch } from "@/components/ContextMismatch";
import { getShellSession } from "@/lib/session";
import { SPACES, isSpaceKey } from "@/lib/spaces";

export function generateStaticParams() {
  return [{ space: "personal" }, { space: "agency" }];
}

export default function SpaceLayout({ children, params }: LayoutProps<"/[space]">) {
  return (
    <Suspense fallback={<div className="shell" />}>
      <Shell params={params}>{children}</Shell>
    </Suspense>
  );
}

async function Shell({ params, children }: { params: Promise<{ space: string }>; children: React.ReactNode }) {
  const { space } = await params;
  if (!isSpaceKey(space)) notFound();
  const session = await getShellSession(space);
  if (!session) redirect("/login");

  const def = SPACES[space];
  const membership = session.memberships.find((m) => m.kind === space);
  if (!membership) notFound();

  const role = membership.role;
  const isFounder = role === "founder" || role === "owner";
  const spaces = session.memberships.map(({ id, kind, name }) => ({ id, kind, name }));
  // The session's active workspace must match the URL. The database enforces
  // this on every query anyway; this just explains it instead of showing blanks.
  const mismatch = session.current?.kind !== space;

  return (
    <ShellFrame
      space={space}
      spaceName={membership.name || def.name}
      kindLabel={def.kind}
      homeLabel={def.homeLabel}
      modules={def.modules.map((m) => ({ slug: m.slug, label: m.label, icon: m.icon, locked: !!m.foundersOnly && !isFounder }))}
      spaces={spaces}
      userName={session.userName}
      preview={session.mode === "preview"}
    >
      {mismatch ? <ContextMismatch target={membership} current={session.current} /> : children}
    </ShellFrame>
  );
}
