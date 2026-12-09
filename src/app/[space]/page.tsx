import { Suspense } from "react";
import { notFound } from "next/navigation";
import { HomeAssistant } from "@/components/HomeAssistant";
import { WidgetBoard } from "@/components/WidgetBoard";
import { getShellSession } from "@/lib/session";
import { SPACES, isSpaceKey } from "@/lib/spaces";

export default function SpaceHome({ params }: PageProps<"/[space]">) {
  return (
    <Suspense fallback={null}>
      <HomeContent params={params} />
    </Suspense>
  );
}

async function HomeContent({ params }: Pick<PageProps<"/[space]">, "params">) {
  const { space } = await params;
  if (!isSpaceKey(space)) notFound();
  const def = SPACES[space];
  const session = await getShellSession(space);
  const role = session?.memberships.find((m) => m.kind === space)?.role;
  const isFounder = role === "founder" || role === "owner";
  const phase = space === "personal" ? "Phase 5" : "Phase 3";
  const name = session?.mode === "live" ? session.userName.split(/[\s@]/)[0] : "";

  return (
    <>
      <HomeAssistant
        name={name}
        placeholder={space === "personal" ? "Ask your chief of staff…" : "Ask the business orchestrator…"}
        briefs={space === "personal" ? ["Morning brief", "Evening wrap"] : []}
        showStates={session?.mode === "preview"}
      />
      <WidgetBoard
        storageKey={`nametbc.widgets.${space}`}
        widgets={def.widgets.filter((w) => !w.foundersOnly || isFounder).map((w) => ({ ...w, phase }))}
      />
    </>
  );
}
