import { useEffect, useState } from "react";
import type { FormEvent, ReactNode } from "react";
import type { Session } from "@supabase/supabase-js";
import { isSupabaseConfigured, supabase } from "./lib/supabase";

type Props = { children: ReactNode };

const shellStyle = {
  minHeight: "100vh",
  display: "grid",
  placeItems: "center",
  padding: "24px",
  background: "#f7f8f5",
  fontFamily: "Arial, sans-serif",
  color: "#24332c",
} as const;

export default function AuthGate({ children }: Props) {
  const [session, setSession] = useState<Session | null>(null);
  const [checking, setChecking] = useState(true);
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [busy, setBusy] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");

  useEffect(() => {
    const client = supabase;
    if (!client) {
      setChecking(false);
      return;
    }

    let active = true;
    client.auth.getSession().then(({ data, error: sessionError }) => {
      if (!active) return;
      if (sessionError) setError(sessionError.message);
      setSession(data.session);
      setChecking(false);
    });

    const { data: listener } = client.auth.onAuthStateChange((_event, nextSession) => {
      if (!active) return;
      setSession(nextSession);
      setChecking(false);
    });

    return () => {
      active = false;
      listener.subscription.unsubscribe();
    };
  }, []);

  async function handleSignIn(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    if (!supabase) return;
    setBusy(true);
    setError("");
    setMessage("");
    const { error: signInError } = await supabase.auth.signInWithPassword({
      email: email.trim(),
      password,
    });
    if (signInError) setError(signInError.message);
    setBusy(false);
  }

  async function handlePasswordReset() {
    if (!supabase || !email.trim()) {
      setError("Enter your account email first.");
      return;
    }
    setBusy(true);
    setError("");
    setMessage("");
    const { error: resetError } = await supabase.auth.resetPasswordForEmail(email.trim(), {
      redirectTo: window.location.origin,
    });
    if (resetError) setError(resetError.message);
    else setMessage("If an account exists for that email, a password reset link has been sent.");
    setBusy(false);
  }

  async function handleSignOut() {
    if (!supabase) return;
    setBusy(true);
    const { error: signOutError } = await supabase.auth.signOut();
    if (signOutError) setError(signOutError.message);
    setBusy(false);
  }

  if (!isSupabaseConfigured || !supabase) {
    return (
      <>
        <div role="status" style={{ background: "#fff3d8", color: "#755116", padding: "11px 18px", textAlign: "center", fontSize: 13, lineHeight: 1.5 }}>
          <strong>Preview mode:</strong> Supabase is not configured. This workspace uses sample/browser data; the role selector is not authentication or access control.
        </div>
        {children}
      </>
    );
  }

  if (checking) {
    return <main style={shellStyle}><p>Checking your secure SchoolSpace session…</p></main>;
  }

  if (!session) {
    return (
      <main style={shellStyle}>
        <section style={{ width: "100%", maxWidth: 430, background: "#fff", border: "1px solid #e3e9e4", borderRadius: 20, padding: 30, boxShadow: "0 18px 55px rgba(27,55,40,.08)" }}>
          <div style={{ color: "#25806b", fontSize: 12, fontWeight: 800, letterSpacing: 2 }}>SCHOOLSPACE</div>
          <h1 style={{ margin: "12px 0 7px", fontSize: 28 }}>Sign in to your school</h1>
          <p style={{ color: "#6d7b73", fontSize: 14, lineHeight: 1.6, marginBottom: 24 }}>Use the account provided by your school administrator.</p>
          <form onSubmit={handleSignIn} style={{ display: "grid", gap: 14 }}>
            <label style={{ display: "grid", gap: 7, fontSize: 13, fontWeight: 700 }}>
              Email address
              <input required type="email" autoComplete="username" value={email} onChange={event => setEmail(event.target.value)} style={{ padding: "12px 13px", border: "1px solid #dce5de", borderRadius: 10, fontSize: 15 }} />
            </label>
            <label style={{ display: "grid", gap: 7, fontSize: 13, fontWeight: 700 }}>
              Password
              <input required type="password" autoComplete="current-password" value={password} onChange={event => setPassword(event.target.value)} style={{ padding: "12px 13px", border: "1px solid #dce5de", borderRadius: 10, fontSize: 15 }} />
            </label>
            {error && <p role="alert" style={{ color: "#a33b32", fontSize: 13, margin: 0 }}>{error}</p>}
            {message && <p role="status" style={{ color: "#23745d", fontSize: 13, margin: 0 }}>{message}</p>}
            <button disabled={busy} type="submit" style={{ border: 0, borderRadius: 10, padding: 13, background: "#247b67", color: "#fff", fontWeight: 800, fontSize: 14, cursor: busy ? "wait" : "pointer" }}>
              {busy ? "Please wait…" : "Sign in"}
            </button>
          </form>
          <button type="button" disabled={busy} onClick={handlePasswordReset} style={{ marginTop: 15, padding: 0, border: 0, background: "transparent", color: "#247b67", fontSize: 13, fontWeight: 700, cursor: "pointer" }}>
            Forgot password?
          </button>
          <p style={{ color: "#849087", fontSize: 11, lineHeight: 1.5, margin: "22px 0 0" }}>New accounts must be created or invited by an authorised school administrator. Public self-registration is disabled.</p>
        </section>
      </main>
    );
  }

  return (
    <>
      <div style={{ display: "flex", alignItems: "center", justifyContent: "space-between", gap: 12, flexWrap: "wrap", background: "#eaf4ee", color: "#245b49", padding: "9px 18px", fontSize: 12 }}>
        <span><strong>Signed in:</strong> {session.user.email ?? "SchoolSpace user"} · App modules still contain preview data until their database integration is completed.</span>
        <button type="button" disabled={busy} onClick={handleSignOut} style={{ border: "1px solid #b9d5c6", borderRadius: 8, padding: "6px 10px", background: "#fff", color: "#245b49", fontWeight: 700, cursor: "pointer" }}>Sign out</button>
      </div>
      {error && <p role="alert" style={{ margin: 0, padding: 8, textAlign: "center", color: "#a33b32", background: "#fff1ef", fontSize: 12 }}>{error}</p>}
      {children}
    </>
  );
}
