"use server";

import { revalidatePath } from "next/cache";
import { redirect } from "next/navigation";
import { z } from "zod";
import { isPreviewMode } from "@/lib/session";

const SwitchInput = z.object({
  workspace_id: z.string().min(1),
  space: z.enum(["personal", "agency"]),
});

// The database checks membership, records the switch in the audit log and
// scopes every later query to this workspace for the current session only.
export async function switchWorkspace(formData: FormData) {
  const input = SwitchInput.safeParse({
    workspace_id: formData.get("workspace_id"),
    space: formData.get("space"),
  });
  if (!input.success) return;

  if (!isPreviewMode()) {
    const id = z.uuid().safeParse(input.data.workspace_id);
    if (!id.success) return;
    const { createClient } = await import("@/lib/supabase/server");
    const supabase = await createClient();
    const { error } = await supabase.rpc("switch_workspace", { p_workspace_id: id.data });
    if (error) throw new Error("Could not switch workspace.");
    revalidatePath("/", "layout");
  }
  redirect(`/${input.data.space}`);
}

export async function signOut() {
  if (!isPreviewMode()) {
    const { createClient } = await import("@/lib/supabase/server");
    const supabase = await createClient();
    await supabase.auth.signOut();
  }
  redirect("/login");
}
