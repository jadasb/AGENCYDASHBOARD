"use client";

import { useEffect, useRef, useState } from "react";
import { X } from "lucide-react";
import { Orb, ORB_LABEL } from "./Orb";
import { useAssistant } from "./useAssistant";

// Small floating orb shown on every page except home (where the large orb lives).
export function AssistantDock({
  hidden,
  externalAsk,
}: {
  hidden: boolean;
  externalAsk: { text: string; n: number } | null;
}) {
  const [open, setOpen] = useState(false);
  const [text, setText] = useState("");
  const { state, message, ask } = useAssistant();
  const inputRef = useRef<HTMLInputElement>(null);
  const seen = useRef(0);

  // A question sent from the command bar opens the panel and asks it here.
  useEffect(() => {
    if (externalAsk && externalAsk.n !== seen.current) {
      seen.current = externalAsk.n;
      setOpen(true);
      ask(externalAsk.text);
    }
  }, [externalAsk, ask]);

  useEffect(() => {
    if (open) inputRef.current?.focus();
  }, [open]);

  if (hidden && !open) return null;

  return (
    <div className="dock">
      {open ? (
        <div className="dock-panel" role="dialog" aria-label="Assistant">
          <div className="dock-panel-head">
            <span style={{ width: 28, height: 28, borderRadius: "50%", overflow: "hidden", background: "#07070d" }}>
              <Orb state={state} detail="lite" />
            </span>
            <strong style={{ fontSize: 14 }}>Assistant</strong>
            <span style={{ fontSize: 12, color: "var(--muted)" }}>{ORB_LABEL[state]}</span>
            <button className="icon-btn" style={{ marginLeft: "auto" }} onClick={() => setOpen(false)} aria-label="Close assistant">
              <X size={16} />
            </button>
          </div>
          {message ? <p className="dock-msg" role="status">{message}</p> : null}
          <form
            className="ask"
            style={{ marginTop: 0 }}
            onSubmit={(e) => { e.preventDefault(); ask(text); setText(""); }}
          >
            <input ref={inputRef} className="input" value={text} onChange={(e) => setText(e.target.value)} placeholder="Ask anything…" aria-label="Message the assistant" />
          </form>
        </div>
      ) : null}
      {!hidden || open ? (
        <button className="dock-orb" onClick={() => setOpen((o) => !o)} aria-label={open ? "Hide assistant" : "Open assistant"} aria-expanded={open}>
          <Orb state={state} detail="lite" label="Assistant" />
        </button>
      ) : null}
    </div>
  );
}
