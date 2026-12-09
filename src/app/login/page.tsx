import { Suspense } from "react";
import { sendSignInLink } from "./actions";

export default function LoginPage({ searchParams }: PageProps<"/login">) {
  return (
    <Suspense fallback={null}>
      <LoginForm searchParams={searchParams} />
    </Suspense>
  );
}

async function LoginForm({ searchParams }: Pick<PageProps<"/login">, "searchParams">) {
  const params = await searchParams;
  return (
    <main className="center-page">
      <div className="auth-card">
        <h1 style={{ fontSize: 24 }}>Sign in</h1>
        {params.sent ? (
          <p className="page-sub">If that address has an account, a sign-in link is on its way.</p>
        ) : (
          <form action={sendSignInLink} style={{ display: "grid", gap: 12 }}>
            <label htmlFor="email">Email</label>
            <input id="email" name="email" type="email" required autoComplete="email" className="input" />
            {params.error ? <p role="alert" className="error-text">Enter a valid email address, or request a new link.</p> : null}
            <button type="submit" className="btn btn-primary">Email me a sign-in link</button>
          </form>
        )}
      </div>
    </main>
  );
}
