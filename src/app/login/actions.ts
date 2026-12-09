"use server";

import { headers } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";

const Email = z.email();

// Email link sign-in. shouldCreateUser is false: accounts exist only by invite.
export async function sendSignInLink(formData: FormData) {
  const email = Email.safeParse(String(formData.get("email") ?? "").trim());
  if (!email.success) redirect("/login?error=email");

  const origin = (await headers()).get("origin") ?? "";
  const supabase = await createClient();
  await supabase.auth.signInWithOtp({
    email: email.data,
    options: { shouldCreateUser: false, emailRedirectTo: `${origin}/auth/callback` },
  });
  // Same message whether or not the address has an account.
  redirect("/login?sent=1");
}
