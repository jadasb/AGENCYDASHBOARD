"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import type { OrbState } from "./Orb";

// Front-end behaviour of the assistant. The AI itself is not connected in
// Phase 2, so a question is acknowledged honestly instead of answered.
export const NOT_CONNECTED =
  "The assistant isn't connected yet. It arrives with the AI agents in a later phase; nothing you type here is sent anywhere.";

export function useAssistant() {
  const [state, setState] = useState<OrbState>("idle");
  const [message, setMessage] = useState<string | null>(null);
  const timers = useRef<number[]>([]);

  useEffect(() => () => timers.current.forEach(clearTimeout), []);

  const ask = useCallback((text: string) => {
    if (!text.trim()) return;
    timers.current.forEach(clearTimeout);
    setMessage(null);
    setState("thinking");
    timers.current = [
      window.setTimeout(() => {
        setState("idle");
        setMessage(NOT_CONNECTED);
      }, 900),
    ];
  }, []);

  return { state, setState, message, ask };
}
