import { Suspense } from "react";
import { sendSignInLink, startOver, verifySignInCode } from "./actions";

export default function LoginPage({ searchParams }: PageProps<"/login">) {
  return (
    <Suspense fallback={null}>
      <LoginForm searchParams={searchParams} />
    </Suspense>
  );
}

// Code sign-in needs {{ .Token }} in Supabase's Magic Link email template, which
// Supabase only allows once a custom SMTP sender is set up. Until then the code
// step stays hidden and the email link is the only way in.
const CODE_SIGN_IN = process.env.AUTH_EMAIL_CODE === "on";

const ERRORS: Record<string, string> = {
  email: "Enter a valid email address.",
  code: "That code didn't work or has expired. Check the latest email, or start again.",
  expired: "That sign-in attempt has expired. Enter your email to try again.",
  link: "That link didn't work or has expired. Enter your email to get a new one.",
};

async function LoginForm({ searchParams }: Pick<PageProps<"/login">, "searchParams">) {
  const params = await searchParams;
  const error = typeof params.error === "string" ? ERRORS[params.error] : undefined;

  return (
    <main className="center-page">
      <div className="auth-card">
        <h1 style={{ fontSize: 24 }}>Sign in</h1>
        {params.sent && !CODE_SIGN_IN ? (
          <>
            <p className="page-sub">
              If that address has an account, a sign-in link is on its way. Open it on this computer, in the same
              browser.
            </p>
            <form action={startOver}>
              <button type="submit" className="btn btn-ghost" style={{ width: "100%" }}>
                Use a different email or send a new link
              </button>
            </form>
          </>
        ) : params.sent ? (
          <>
            <p className="page-sub">
              If that address has an account, we&apos;ve emailed it a sign-in code and link. Enter the code here, or
              open the link on this computer.
            </p>
            <form action={verifySignInCode} style={{ display: "grid", gap: 12 }}>
              <label htmlFor="code">Sign-in code</label>
              <input
                id="code"
                name="code"
                required
                inputMode="numeric"
                autoComplete="one-time-code"
                pattern="[0-9 ]{6,12}"
                maxLength={12}
                autoFocus
                className="input"
                style={{ letterSpacing: "0.3em", fontSize: 20, textAlign: "center" }}
              />
              {error ? <p role="alert" className="error-text">{error}</p> : null}
              <button type="submit" className="btn btn-primary">Sign in</button>
            </form>
            <form action={startOver}>
              <button type="submit" className="btn btn-ghost" style={{ width: "100%" }}>
                Use a different email or send a new code
              </button>
            </form>
          </>
        ) : (
          <form action={sendSignInLink} style={{ display: "grid", gap: 12 }}>
            <label htmlFor="email">Email</label>
            <input id="email" name="email" type="email" required autoComplete="email" className="input" />
            {error ? <p role="alert" className="error-text">{error}</p> : null}
            <button type="submit" className="btn btn-primary">
              {CODE_SIGN_IN ? "Email me a sign-in code" : "Email me a sign-in link"}
            </button>
          </form>
        )}
      </div>
    </main>
  );
}
