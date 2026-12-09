"use client";

import { useState, useSyncExternalStore } from "react";
import { ArrowUp } from "lucide-react";
import { Orb, ORB_LABEL, ORB_STATES } from "./Orb";
import { useAssistant } from "./useAssistant";

// Large orb on the home screen, with the text box that will talk to the
// workspace's assistant. In preview, a row of chips shows every orb state.
// Greeting and date use the browser's clock and time zone, so they are
// filled in on the client (the server renders a neutral greeting).
const noSubscribe = () => () => {};
function partOfDay() {
  const h = new Date().getHours();
  return h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
}
function today() {
  return new Date().toLocaleDateString(undefined, { weekday: "long", day: "numeric", month: "long" });
}

export function HomeAssistant({
  name,
  placeholder,
  briefs,
  showStates,
}: {
  name: string;
  placeholder: string;
  briefs: string[];
  showStates: boolean;
}) {
  const { state, setState, message, ask } = useAssistant();
  const [text, setText] = useState("");
  const hello = useSyncExternalStore(noSubscribe, partOfDay, () => "Welcome back");
  const dateLine = useSyncExternalStore(noSubscribe, today, () => "\u00a0");
  const greeting = name ? `${hello}, ${name}` : hello;

  return (
    <section className="hero" aria-label="Assistant">
      <div>
        <h1 className="hero-greeting">{greeting}</h1>
        <p className="hero-date">{dateLine}</p>
        <form className="ask" onSubmit={(e) => { e.preventDefault(); ask(text); setText(""); }}>
          <input
            className="input"
            value={text}
            onChange={(e) => setText(e.target.value)}
            onFocus={() => state === "idle" && setState("listening")}
            onBlur={() => state === "listening" && setState("idle")}
            placeholder={placeholder}
            aria-label="Message the assistant"
          />
          <button className="btn btn-primary" type="submit" aria-label="Send">
            <ArrowUp size={18} />
          </button>
        </form>
        <p className="orb-status" role="status" aria-live="polite">
          <span className="orb-dot" aria-hidden /> {message ?? ORB_LABEL[state]}
        </p>
        {briefs.length ? (
          <div className="briefs">
            {briefs.map((b) => (
              <span key={b} className="brief-chip">{b} · not set up yet</span>
            ))}
          </div>
        ) : null}
        {showStates ? (
          <div className="state-picker" role="group" aria-label="Preview orb states">
            {ORB_STATES.map((s) => (
              <button key={s} type="button" aria-pressed={state === s} onClick={() => setState(s)}>
                {ORB_LABEL[s]}
              </button>
            ))}
          </div>
        ) : null}
      </div>
      <div className="hero-orb">
        <Orb state={state} />
      </div>
    </section>
  );
}
