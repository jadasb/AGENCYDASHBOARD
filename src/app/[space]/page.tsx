import { Suspense } from "react";
import { notFound } from "next/navigation";
import { HomeAssistant } from "@/components/HomeAssistant";
import { WidgetBoard } from "@/components/WidgetBoard";
import { ClientsWidget, DeadlinesWidget } from "@/components/agency/Widgets";
import { getViewer, listClients, listPeople, listTasks } from "@/lib/agency";
import { getShellSession } from "@/lib/session";
import { SPACES, isSpaceKey } from "@/lib/spaces";

// Signed-in, per-user content: rendered per request, so not validated for instant navigation.
export const instant = false;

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
  const live = await liveWidgets(space, session?.mode === "live" && session.current?.kind === "agency");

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
        widgets={def.widgets.filter((w) => !w.foundersOnly || isFounder).map((w) => ({ ...w, phase, body: live[w.key] }))}
      />
    </>
  );
}

// Widgets backed by real data so far (Phase 3, slice 1). Others keep their empty state.
async function liveWidgets(space: string, agencyLive: boolean): Promise<Record<string, React.ReactNode>> {
  if (space !== "agency" || !agencyLive) return {};
  const [viewer, tasks, clients, people] = await Promise.all([
    getViewer(),
    listTasks({ openOnly: true }),
    listClients(),
    listPeople(),
  ]);
  return {
    deadlines: <DeadlinesWidget tasks={tasks} people={people} viewer={viewer} />,
    clients: <ClientsWidget clients={clients} tasks={tasks} />,
  };
}
