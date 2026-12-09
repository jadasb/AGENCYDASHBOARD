"use client";

import { useEffect, useMemo, useState, useTransition } from "react";
import Link from "next/link";
import { usePathname } from "next/navigation";
import { Lock, LogOut, Menu, Search, X } from "lucide-react";
import { switchWorkspace, signOut } from "@/app/actions";
import { Icon } from "./Icon";
import { CommandBar, type Command } from "./CommandBar";
import { AssistantDock } from "./AssistantDock";
import type { IconName, SpaceKey } from "@/lib/spaces";

export type NavModule = { slug: string; label: string; icon: IconName; locked: boolean };
export type SpaceOption = { id: string; kind: SpaceKey; name: string };

export function ShellFrame({
  space,
  spaceName,
  kindLabel,
  homeLabel,
  modules,
  spaces,
  userName,
  preview,
  children,
}: {
  space: SpaceKey;
  spaceName: string;
  kindLabel: string;
  homeLabel: string;
  modules: NavModule[];
  spaces: SpaceOption[];
  userName: string;
  preview: boolean;
  children: React.ReactNode;
}) {
  const pathname = usePathname();
  const [drawer, setDrawer] = useState(false);
  const [cmdOpen, setCmdOpen] = useState(false);
  const [dockAsk, setDockAsk] = useState<{ text: string; n: number } | null>(null);
  const [pending, startTransition] = useTransition();

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === "k") {
        e.preventDefault();
        setCmdOpen((o) => !o);
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const switchTo = (kind: SpaceKey) => {
    const target = spaces.find((s) => s.kind === kind);
    if (!target || kind === space) return;
    const fd = new FormData();
    fd.set("workspace_id", target.id);
    fd.set("space", kind);
    startTransition(() => switchWorkspace(fd));
  };

  const commands = useMemo<Command[]>(() => {
    const go: Command[] = [
      { id: "home", group: `Go to · ${spaceName}`, label: homeLabel, icon: "home", run: { kind: "href", href: `/${space}` } },
      ...modules.filter((m) => !m.locked).map<Command>((m) => ({
        id: m.slug, group: `Go to · ${spaceName}`, label: m.label, icon: m.icon, run: { kind: "href", href: `/${space}/${m.slug}` },
      })),
    ];
    const sw: Command[] = spaces.filter((s) => s.kind !== space).map((s) => ({
      id: `switch-${s.kind}`, group: "Workspace", label: `Switch to ${s.name}`, icon: "switch", run: { kind: "switch", space: s.kind },
    }));
    return [...go, ...sw];
  }, [homeLabel, modules, space, spaceName, spaces]);

  const homeHref = `/${space}`;
  const initials = (userName || "?").trim().slice(0, 1).toUpperCase();

  return (
    <div className="shell" data-space={space} data-drawer={drawer ? "open" : "closed"}>
      <aside className="sidebar" aria-label={`${spaceName} navigation`}>
        <div className="sidebar-brand">
          <span className="brand-mark" aria-hidden />
          <div>
            <div className="brand-name">{spaceName}</div>
            <div className="brand-kind">{kindLabel}</div>
          </div>
          <button className="icon-btn menu-btn" style={{ marginLeft: "auto" }} onClick={() => setDrawer(false)} aria-label="Close menu">
            <X size={18} />
          </button>
        </div>
        <nav className="nav" onClick={() => setDrawer(false)}>
          <Link className="nav-link" href={homeHref} aria-current={pathname === homeHref ? "page" : undefined}>
            <Icon name="home" /> {homeLabel}
          </Link>
          <div className="nav-label">Modules</div>
          {modules.map((m) => {
            const href = `/${space}/${m.slug}`;
            return (
              <Link key={m.slug} className="nav-link" href={href} aria-current={pathname === href ? "page" : undefined}>
                <Icon name={m.icon} /> {m.label}
                {m.locked ? <Lock size={13} className="nav-lock" aria-label="Founders only" /> : null}
              </Link>
            );
          })}
        </nav>
        <div className="sidebar-foot">
          <form action={signOut}>
            <button className="nav-link" type="submit" style={{ width: "100%" }}>
              <LogOut size={16} aria-hidden /> Sign out
            </button>
          </form>
        </div>
      </aside>
      <div className="scrim" onClick={() => setDrawer(false)} />

      <div className="main">
        {preview ? (
          <div className="banner" role="status">
            <strong>Preview</strong> No database is connected, so every screen is empty. Nothing shown is real data.
          </div>
        ) : null}
        <header className="topbar">
          <button className="icon-btn menu-btn" onClick={() => setDrawer(true)} aria-label="Open menu">
            <Menu size={20} />
          </button>
          <div className="switcher" role="group" aria-label="Workspace">
            {spaces.map((s) => (
              <button key={s.kind} aria-pressed={s.kind === space} disabled={pending} onClick={() => switchTo(s.kind)}>
                {s.name}
              </button>
            ))}
          </div>
          <button className="cmd-trigger" onClick={() => setCmdOpen(true)} aria-label="Open command bar">
            <Search size={16} aria-hidden />
            <span className="cmd-text">Search or ask…</span>
            <kbd>⌘K</kbd>
          </button>
          <span className="avatar" title={userName} aria-label={`Signed in as ${userName}`}>{initials}</span>
        </header>
        <main className="content" id="content">{children}</main>
      </div>

      <AssistantDock hidden={pathname === homeHref} externalAsk={dockAsk} />
      <CommandBar
        open={cmdOpen}
        onClose={() => setCmdOpen(false)}
        commands={commands}
        onSwitch={switchTo}
        onAsk={(text) => setDockAsk((p) => ({ text, n: (p?.n ?? 0) + 1 }))}
      />
    </div>
  );
}
