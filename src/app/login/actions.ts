"use server";

import { cookies, headers } from "next/headers";
import { redirect } from "next/navigation";
import { z } from "zod";
import { createClient } from "@/lib/supabase/server";

const Email = z.email();
const Code = z.string().regex(/^\d{6,10}$/);

// Holds the address between "send" and "enter code", so it never goes in the URL.
const EMAIL_COOKIE = "nametbc_signin_email";
const EMAIL_COOKIE_MAX_AGE = 60 * 60; // matches Supabase's default OTP expiry (1 hour)

// Sends one email containing both a sign-in link and a one-time code.
// shouldCreateUser is false: accounts exist only by invite.
export async function sendSignInLink(formData: FormData) {
  const email = Email.safeParse(String(formData.get("email") ?? "").trim().toLowerCase());
  if (!email.success) redirect("/login?error=email");

  const origin = (await headers()).get("origin") ?? "";
  const supabase = await createClient();
  await supabase.auth.signInWithOtp({
    email: email.data,
    options: { shouldCreateUser: false, emailRedirectTo: `${origin}/auth/callback` },
  });

  (await cookies()).set(EMAIL_COOKIE, email.data, {
    httpOnly: true,
    sameSite: "lax",
    secure: process.env.NODE_ENV === "production",
    path: "/login",
    maxAge: EMAIL_COOKIE_MAX_AGE,
  });
  // Same message whether or not the address has an account.
  redirect("/login?sent=1");
}

// Signs in with the code from the email. Works on any device that shows the email.
export async function verifySignInCode(formData: FormData) {
  if (process.env.AUTH_EMAIL_CODE !== "on") redirect("/login");
  const jar = await cookies();
  const email = Email.safeParse(jar.get(EMAIL_COOKIE)?.value ?? "");
  if (!email.success) redirect("/login?error=expired");

  const code = Code.safeParse(String(formData.get("code") ?? "").replace(/\s/g, ""));
  if (!code.success) redirect("/login?sent=1&error=code");

  const supabase = await createClient();
  const { error } = await supabase.auth.verifyOtp({ email: email.data, token: code.data, type: "email" });
  if (error) redirect("/login?sent=1&error=code");

  jar.delete({ name: EMAIL_COOKIE, path: "/login" });
  redirect("/");
}

export async function startOver() {
  (await cookies()).delete({ name: EMAIL_COOKIE, path: "/login" });
  redirect("/login");
}
