"use client";

import { useMemo, useState, useSyncExternalStore, type ReactNode } from "react";
import { ChevronDown, ChevronUp, GripVertical } from "lucide-react";

// body: live content rendered on the server; without it the widget shows its empty state.
export type BoardWidget = { key: string; title: string; empty: string; phase: string; body?: ReactNode };

// Widget order is kept in this browser for now. It moves to the user's
// profile in the database once preferences are built.
const EVENT = "nametbc:widgets";
const subscribe = (cb: () => void) => {
  window.addEventListener("storage", cb);
  window.addEventListener(EVENT, cb);
  return () => {
    window.removeEventListener("storage", cb);
    window.removeEventListener(EVENT, cb);
  };
};

export function WidgetBoard({ storageKey, widgets }: { storageKey: string; widgets: BoardWidget[] }) {
  const saved = useSyncExternalStore(subscribe, () => localStorage.getItem(storageKey), () => null);
  const [editing, setEditing] = useState(false);
  const [dragKey, setDragKey] = useState<string | null>(null);
  const [overKey, setOverKey] = useState<string | null>(null);

  const order = useMemo(() => {
    const keys = widgets.map((w) => w.key);
    let stored: string[] = [];
    try { stored = saved ? (JSON.parse(saved) as string[]) : []; } catch { stored = []; }
    const kept = stored.filter((k) => keys.includes(k));
    return [...kept, ...keys.filter((k) => !kept.includes(k))];
  }, [saved, widgets]);

  const save = (next: string[]) => {
    localStorage.setItem(storageKey, JSON.stringify(next));
    window.dispatchEvent(new Event(EVENT));
  };
  const move = (key: string, to: number) => {
    const next = order.filter((k) => k !== key);
    next.splice(Math.max(0, Math.min(to, next.length)), 0, key);
    save(next);
  };
  const byKey = new Map(widgets.map((w) => [w.key, w]));

  return (
    <section aria-label="Widgets">
      <div className="board-head">
        <h2 className="board-title">Overview</h2>
        <div style={{ display: "flex", gap: 8 }}>
          {editing ? (
            <button className="btn btn-ghost" onClick={() => { localStorage.removeItem(storageKey); window.dispatchEvent(new Event(EVENT)); }}>
              Reset order
            </button>
          ) : null}
          <button className="btn" aria-pressed={editing} onClick={() => setEditing((e) => !e)}>
            {editing ? "Done" : "Rearrange"}
          </button>
        </div>
      </div>
      <ul className="board" data-editing={editing}>
        {order.map((key, i) => {
          const w = byKey.get(key)!;
          return (
            <li
              key={key}
              className="widget"
              draggable={editing}
              data-dragging={dragKey === key}
              data-over={overKey === key && dragKey !== key}
              onDragStart={(e) => { setDragKey(key); e.dataTransfer.effectAllowed = "move"; }}
              onDragOver={(e) => { if (dragKey) { e.preventDefault(); setOverKey(key); } }}
              onDragLeave={() => setOverKey((k) => (k === key ? null : k))}
              onDrop={(e) => { e.preventDefault(); if (dragKey && dragKey !== key) move(dragKey, i); setDragKey(null); setOverKey(null); }}
              onDragEnd={() => { setDragKey(null); setOverKey(null); }}
            >
              <div className="widget-head">
                {editing ? <GripVertical size={16} aria-hidden style={{ color: "var(--muted)" }} /> : null}
                <h3 className="widget-title">{w.title}</h3>
                {editing ? (
                  <div className="widget-tools">
                    <button className="icon-btn" onClick={() => move(key, i - 1)} disabled={i === 0} aria-label={`Move ${w.title} earlier`}>
                      <ChevronUp size={16} />
                    </button>
                    <button className="icon-btn" onClick={() => move(key, i + 1)} disabled={i === order.length - 1} aria-label={`Move ${w.title} later`}>
                      <ChevronDown size={16} />
                    </button>
                  </div>
                ) : null}
              </div>
              {w.body ?? (
                <div className="empty">
                  <span className="empty-tag">Not connected · {w.phase}</span>
                  {w.empty}
                </div>
              )}
            </li>
          );
        })}
      </ul>
    </section>
  );
}
