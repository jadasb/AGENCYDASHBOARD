import { Suspense } from "react";
import { notFound } from "next/navigation";
import { Lock } from "lucide-react";
import { Icon } from "@/components/Icon";
import { getShellSession } from "@/lib/session";
import { SPACES, isSpaceKey } from "@/lib/spaces";

// Modules with their own routes (src/app/[space]/<slug>) are left out here.
const BUILT_AGENCY_MODULES = new Set(["clients", "projects"]);

export function generateStaticParams() {
  return (["personal", "agency"] as const).flatMap((space) =>
    SPACES[space].modules
      .filter((m) => !(space === "agency" && BUILT_AGENCY_MODULES.has(m.slug)))
      .map((m) => ({ space, module: m.slug })),
  );
}

// Signed-in, per-user content: rendered per request, so not validated for instant navigation.
export const instant = false;

export default function ModulePage({ params }: PageProps<"/[space]/[module]">) {
  return (
    <Suspense fallback={null}>
      <ModuleContent params={params} />
    </Suspense>
  );
}

async function ModuleContent({ params }: Pick<PageProps<"/[space]/[module]">, "params">) {
  const { space, module } = await params;
  if (!isSpaceKey(space)) notFound();
  const def = SPACES[space].modules.find((m) => m.slug === module);
  if (!def) notFound();

  const session = await getShellSession(space);
  const role = session?.memberships.find((m) => m.kind === space)?.role;
  const locked = !!def.foundersOnly && role !== "founder" && role !== "owner";

  return (
    <>
      <div className="page-head">
        <div>
          <p className="eyebrow">{SPACES[space].name}</p>
          <h1 className="page-title">{def.label}</h1>
          <p className="page-sub">{def.summary}</p>
        </div>
      </div>
      <div className="module-card">
        <span className="module-icon">{locked ? <Lock size={20} aria-hidden /> : <Icon name={def.icon} size={22} />}</span>
        {locked ? (
          <>
            <h2 style={{ fontSize: 18 }}>Founders only</h2>
            <p className="page-sub">Your role doesn&apos;t include this module. The database refuses these records for your account too.</p>
          </>
        ) : (
          <>
            <h2 style={{ fontSize: 18 }}>Nothing here yet</h2>
            <p className="page-sub">
              This module is built in {def.phase}. The shell, navigation and permissions are in place; the screens and data come next.
            </p>
          </>
        )}
      </div>
    </>
  );
}
