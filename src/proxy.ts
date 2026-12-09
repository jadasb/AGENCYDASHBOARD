import { createServerClient } from "@supabase/ssr";
import { createClient, type SupabaseClient } from "@supabase/supabase-js";
import { NextResponse, type NextRequest } from "next/server";

const PUBLIC_PATHS = ["/login", "/auth/callback"];
const LOCAL_HOSTS = new Set(["localhost", "127.0.0.1", "[::1]", "::1"]);

// Development shortcut while the product is being built: on this computer only,
// signs the owner in automatically, so no sign-in email is needed. It needs all of:
// `next dev`, not running on Vercel, a localhost address, DEV_AUTO_SIGNIN_EMAIL and
// the server-only service key. A production build never takes this path.
// Remove when real sign-in is built back in (see PROJECT_STATE next_steps).
function devAutoSignInAllowed(request: NextRequest) {
  return (
    process.env.NODE_ENV === "development" &&
    !process.env.VERCEL &&
    LOCAL_HOSTS.has(request.nextUrl.hostname) &&
    !!process.env.DEV_AUTO_SIGNIN_EMAIL &&
    !!process.env.SUPABASE_SERVICE_ROLE_KEY
  );
}

// Creates a one-time sign-in token with the admin API (no email is sent) and
// redeems it into the normal session cookie. Database access rules apply as usual.
async function devAutoSignIn(supabase: SupabaseClient, url: string) {
  const admin = createClient(url, process.env.SUPABASE_SERVICE_ROLE_KEY!, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data, error } = await admin.auth.admin.generateLink({
    type: "magiclink",
    email: process.env.DEV_AUTO_SIGNIN_EMAIL!,
  });
  const tokenHash = data?.properties?.hashed_token;
  if (error || !tokenHash) {
    console.warn("[dev auto sign-in] could not create a sign-in token:", error?.message ?? "no token");
    return false;
  }
  const { error: verifyError } = await supabase.auth.verifyOtp({ token_hash: tokenHash, type: "magiclink" });
  if (verifyError) console.warn("[dev auto sign-in] could not sign in:", verifyError.message);
  return !verifyError;
}

// Refreshes the Supabase session cookie and sends signed-out visitors to /login.
// This is a convenience redirect only: the database enforces access on every query.
export async function proxy(request: NextRequest) {
  let response = NextResponse.next({ request });
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (!url || !key) return response;

  const supabase = createServerClient(url, key, {
    cookies: {
      getAll: () => request.cookies.getAll(),
      setAll: (toSet) => {
        toSet.forEach(({ name, value }) => request.cookies.set(name, value));
        response = NextResponse.next({ request });
        toSet.forEach(({ name, value, options }) => response.cookies.set(name, value, options));
      },
    },
  });

  const { data } = await supabase.auth.getClaims();
  let signedIn = !!data?.claims;
  const devAuto = devAutoSignInAllowed(request);
  if (!signedIn && devAuto) signedIn = await devAutoSignIn(supabase as unknown as SupabaseClient, url);

  const path = request.nextUrl.pathname;
  const isPublic = PUBLIC_PATHS.some((p) => path.startsWith(p));

  if (signedIn && devAuto && path.startsWith("/login")) {
    const home = request.nextUrl.clone();
    home.pathname = "/";
    home.search = "";
    const redirect = NextResponse.redirect(home);
    response.cookies.getAll().forEach((c) => redirect.cookies.set(c));
    return redirect;
  }
  if (!signedIn && !isPublic) {
    const login = request.nextUrl.clone();
    login.pathname = "/login";
    login.search = "";
    return NextResponse.redirect(login);
  }
  return response;
}

export const config = {
  matcher: ["/((?!_next/static|_next/image|favicon.ico|.*\\.(?:svg|png|jpg|jpeg|gif|webp)$).*)"],
};
