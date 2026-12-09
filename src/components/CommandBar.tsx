"use client";

import { useEffect, useMemo, useRef, useState } from "react";
import { useRouter } from "next/navigation";
import { ArrowRightLeft, Search, Sparkles } from "lucide-react";
import { Icon } from "./Icon";
import type { IconName, SpaceKey } from "@/lib/spaces";

export type Command = {
  id: string;
  group: string;
  label: string;
  icon: IconName | "switch" | "ask";
  run: { kind: "href"; href: string } | { kind: "switch"; space: SpaceKey } | { kind: "ask" };
};

export function CommandBar({
  open,
  onClose,
  commands,
  onSwitch,
  onAsk,
}: {
  open: boolean;
  onClose: () => void;
  commands: Command[];
  onSwitch: (space: SpaceKey) => void;
  onAsk: (text: string) => void;
}) {
  const router = useRouter();
  const [query, setQuery] = useState("");
  const [active, setActive] = useState(0);
  const inputRef = useRef<HTMLInputElement>(null);

  const results = useMemo(() => {
    const q = query.trim().toLowerCase();
    const list = q ? commands.filter((c) => c.label.toLowerCase().includes(q) || c.group.toLowerCase().includes(q)) : commands;
    const ask: Command[] = q ? [{ id: "ask", group: "Assistant", label: `Ask: “${query.trim()}”`, icon: "ask", run: { kind: "ask" } }] : [];
    return [...list, ...ask];
  }, [commands, query]);

  useEffect(() => {
    if (open) inputRef.current?.focus();
  }, [open]);

  if (!open) return null;

  const close = () => {
    setQuery("");
    setActive(0);
    onClose();
  };

  const run = (c: Command) => {
    if (c.run.kind === "href") router.push(c.run.href);
    else if (c.run.kind === "switch") onSwitch(c.run.space);
    else onAsk(query.trim());
    close();
  };

  const onKey = (e: React.KeyboardEvent) => {
    if (e.key === "Escape") { e.preventDefault(); close(); }
    else if (e.key === "ArrowDown") { e.preventDefault(); setActive((a) => Math.min(a + 1, results.length - 1)); }
    else if (e.key === "ArrowUp") { e.preventDefault(); setActive((a) => Math.max(a - 1, 0)); }
    else if (e.key === "Enter" && results[active]) { e.preventDefault(); run(results[active]); }
  };

  let lastGroup = "";
  return (
    <div className="cmd-scrim" onMouseDown={(e) => { if (e.target === e.currentTarget) close(); }}>
      <div className="cmd" role="dialog" aria-modal="true" aria-label="Command bar" onKeyDown={onKey}>
        <div className="cmd-input-row">
          <Search size={18} aria-hidden />
          <input
            ref={inputRef}
            className="cmd-input"
            placeholder="Go to, switch workspace, or ask…"
            value={query}
            onChange={(e) => { setQuery(e.target.value); setActive(0); }}
            role="combobox"
            aria-expanded="true"
            aria-controls="cmd-list"
            aria-activedescendant={results[active] ? `cmd-${results[active].id}` : undefined}
          />
          <kbd>Esc</kbd>
        </div>
        <ul className="cmd-list" id="cmd-list" role="listbox">
          {results.length === 0 ? <li className="cmd-empty">No matches.</li> : null}
          {results.map((c, i) => {
            const header = c.group !== lastGroup ? c.group : null;
            lastGroup = c.group;
            return (
              <li key={c.id} role="presentation">
                {header ? <div className="cmd-group">{header}</div> : null}
                <div
                  id={`cmd-${c.id}`}
                  role="option"
                  aria-selected={i === active}
                  className="cmd-item"
                  onMouseMove={() => setActive(i)}
                  onClick={() => run(c)}
                >
                  {c.icon === "switch" ? <ArrowRightLeft size={18} aria-hidden /> : c.icon === "ask" ? <Sparkles size={18} aria-hidden /> : <Icon name={c.icon} />}
                  {c.label}
                  {i === active ? <span className="cmd-hint">↵</span> : null}
                </div>
              </li>
            );
          })}
        </ul>
      </div>
    </div>
  );
}
