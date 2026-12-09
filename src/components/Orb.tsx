"use client";

import { useEffect, useRef } from "react";

// The AI orb. An original design: a dark glass sphere with a glowing particle
// rim and translucent ribbons drifting inside it. Direction only from the
// reference image (blue/violet ribbons, warm inner wisps); the wisp colour
// follows the workspace accent.

export type OrbState =
  | "idle" | "listening" | "thinking" | "executing" | "awaiting_approval" | "complete" | "error";

export const ORB_STATES: OrbState[] = [
  "idle", "listening", "thinking", "executing", "awaiting_approval", "complete", "error",
];

export const ORB_LABEL: Record<OrbState, string> = {
  idle: "Ready",
  listening: "Listening",
  thinking: "Thinking",
  executing: "Working on it",
  awaiting_approval: "Waiting for your approval",
  complete: "Done",
  error: "Something went wrong",
};

type Params = {
  speed: number; amp: number; bright: number; wisp: number; spread: number;
  jitter: number; pulse: number; ring: [number, number, number];
};

const BLUE: [number, number, number] = [92, 110, 255];
const TARGETS: Record<OrbState, Params> = {
  idle:              { speed: 0.12, amp: 0.34, bright: 0.85, wisp: 0.7, spread: 0.93, jitter: 0, pulse: 0.15, ring: BLUE },
  listening:         { speed: 0.22, amp: 0.22, bright: 1.15, wisp: 0.6, spread: 0.97, jitter: 0, pulse: 0.6, ring: [120, 150, 255] },
  thinking:          { speed: 0.85, amp: 0.62, bright: 1.0, wisp: 0.9, spread: 0.9, jitter: 0, pulse: 0.3, ring: [150, 110, 255] },
  executing:         { speed: 1.5, amp: 0.48, bright: 1.25, wisp: 1.35, spread: 0.94, jitter: 0, pulse: 0.4, ring: [170, 120, 255] },
  awaiting_approval: { speed: 0.08, amp: 0.3, bright: 0.95, wisp: 0.5, spread: 0.93, jitter: 0, pulse: 0.9, ring: [245, 176, 66] },
  complete:          { speed: 0.25, amp: 0.26, bright: 1.45, wisp: 0.8, spread: 0.95, jitter: 0, pulse: 0.2, ring: [120, 224, 176] },
  error:             { speed: 0.04, amp: 0.4, bright: 0.8, wisp: 0.4, spread: 0.9, jitter: 0.012, pulse: 0.5, ring: [255, 70, 70] },
};

function hexToRgb(hex: string): [number, number, number] {
  const m = hex.trim().replace("#", "");
  if (m.length !== 6) return [224, 48, 74];
  return [parseInt(m.slice(0, 2), 16), parseInt(m.slice(2, 4), 16), parseInt(m.slice(4, 6), 16)];
}

export function Orb({
  state = "idle",
  detail = "full",
  label,
}: {
  state?: OrbState;
  detail?: "full" | "lite";
  label?: string;
}) {
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const stateRef = useRef<OrbState>(state);

  useEffect(() => {
    stateRef.current = state;
  }, [state]);

  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext("2d");
    if (!ctx) return;

    const reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    const lite = detail === "lite";
    const RIBBONS = lite ? 3 : 5;
    const LINES = lite ? 9 : 26;
    const STEPS = lite ? 48 : 96;
    const RIM = lite ? 700 : 3600;

    // Fixed random points on the sphere surface for the rim glow.
    const rim: number[] = [];
    for (let i = 0; i < RIM; i++) {
      const u = Math.random() * 2 - 1;
      const a = Math.random() * Math.PI * 2;
      const s = Math.sqrt(1 - u * u);
      rim.push(Math.cos(a) * s, u, Math.sin(a) * s, Math.random());
    }
    const ribbonSeeds = Array.from({ length: RIBBONS }, (_, i) => ({
      phase: i * 1.7 + Math.random(),
      freq: 1 + (i % 3) * 0.5,
      tilt: (i / RIBBONS) * Math.PI,
      width: 0.38 + Math.random() * 0.3,
      warm: i % 2 === 1,
    }));

    const wispColor = hexToRgb(getComputedStyle(canvas).getPropertyValue("--orb-wisp") || "#e0304a");
    const cur: Params = { ...TARGETS[stateRef.current], ring: [...TARGETS[stateRef.current].ring] };

    let w = 0, h = 0, dpr = 1, raf = 0, last = performance.now(), t = 0, rot = 0, visible = true;

    const resize = () => {
      const r = canvas.getBoundingClientRect();
      dpr = Math.min(window.devicePixelRatio || 1, 2);
      w = Math.max(1, Math.round(r.width * dpr));
      h = Math.max(1, Math.round(r.height * dpr));
      canvas.width = w;
      canvas.height = h;
    };
    resize();
    const ro = new ResizeObserver(resize);
    ro.observe(canvas);
    const io = new IntersectionObserver(([e]) => { visible = e.isIntersecting; });
    io.observe(canvas);

    const frame = (now: number) => {
      raf = requestAnimationFrame(frame);
      const dt = Math.min(0.05, (now - last) / 1000);
      last = now;
      if (!visible || document.hidden) return;

      // Ease every parameter toward the current state's target.
      const tg = TARGETS[stateRef.current];
      const k = 1 - Math.pow(0.02, dt);
      cur.speed += (tg.speed - cur.speed) * k;
      cur.amp += (tg.amp - cur.amp) * k;
      cur.bright += (tg.bright - cur.bright) * k;
      cur.wisp += (tg.wisp - cur.wisp) * k;
      cur.spread += (tg.spread - cur.spread) * k;
      cur.jitter += (tg.jitter - cur.jitter) * k;
      cur.pulse += (tg.pulse - cur.pulse) * k;
      for (let i = 0; i < 3; i++) cur.ring[i] += (tg.ring[i] - cur.ring[i]) * k;

      const motion = reduced ? 0.15 : 1;
      t += dt * motion;
      rot += dt * cur.speed * motion;

      const cx = w / 2, cy = h / 2;
      const R = Math.min(w, h) * 0.4;
      const jx = reduced ? 0 : (Math.random() - 0.5) * cur.jitter * R;
      const jy = reduced ? 0 : (Math.random() - 0.5) * cur.jitter * R;
      const breathe = 1 + Math.sin(t * (1.2 + cur.pulse * 2.2)) * 0.012 * (0.5 + cur.pulse);

      ctx.setTransform(1, 0, 0, 1, 0, 0);
      ctx.globalCompositeOperation = "source-over";
      ctx.clearRect(0, 0, w, h);

      // Outer halo in the state's ring colour.
      const [rr, rg, rb] = cur.ring.map(Math.round);
      const haloA = 0.22 + cur.pulse * 0.18 * (0.5 + 0.5 * Math.sin(t * 3));
      const halo = ctx.createRadialGradient(cx, cy, R * 0.9, cx, cy, R * 1.25);
      halo.addColorStop(0, `rgba(${rr},${rg},${rb},${haloA})`);
      halo.addColorStop(1, `rgba(${rr},${rg},${rb},0)`);
      ctx.fillStyle = halo;
      ctx.beginPath();
      ctx.arc(cx, cy, R * 1.25, 0, Math.PI * 2);
      ctx.fill();

      // Dark glass body.
      const body = ctx.createRadialGradient(cx - R * 0.25, cy - R * 0.3, R * 0.1, cx, cy, R * breathe);
      body.addColorStop(0, "#14122a");
      body.addColorStop(0.7, "#08070f");
      body.addColorStop(1, "#05050a");
      ctx.fillStyle = body;
      ctx.beginPath();
      ctx.arc(cx + jx, cy + jy, R * breathe, 0, Math.PI * 2);
      ctx.fill();

      ctx.save();
      ctx.beginPath();
      ctx.arc(cx + jx, cy + jy, R * breathe, 0, Math.PI * 2);
      ctx.clip();
      ctx.globalCompositeOperation = "lighter";

      // Soft inner rim light and a faint warm core.
      const rimGlow = ctx.createRadialGradient(cx + jx, cy + jy, R * 0.62, cx + jx, cy + jy, R * breathe);
      rimGlow.addColorStop(0, "rgba(70,80,255,0)");
      rimGlow.addColorStop(0.8, `rgba(80,90,255,${0.08 * cur.bright})`);
      rimGlow.addColorStop(1, `rgba(${rr},${rg},${rb},${0.32 * cur.bright})`);
      ctx.fillStyle = rimGlow;
      ctx.fillRect(cx - R * 1.1, cy - R * 1.1, R * 2.2, R * 2.2);
      const core = ctx.createRadialGradient(cx + jx, cy + jy, 0, cx + jx, cy + jy, R * 0.7);
      core.addColorStop(0, `rgba(${wispColor[0]},${wispColor[1]},${wispColor[2]},${0.1 * cur.wisp})`);
      core.addColorStop(1, `rgba(${wispColor[0]},${wispColor[1]},${wispColor[2]},0)`);
      ctx.fillStyle = core;
      ctx.fillRect(cx - R, cy - R, R * 2, R * 2);

      const cosR = Math.cos(rot), sinR = Math.sin(rot);
      const tilt = 0.38, cosT = Math.cos(tilt), sinT = Math.sin(tilt);

      // Ribbons: bands of fine parallel lines on an inner sphere.
      const rIn = R * cur.spread * breathe;
      for (const rb2 of ribbonSeeds) {
        const col = rb2.warm
          ? wispColor
          : ([BLUE[0] + (rb2.tilt / Math.PI) * 70, BLUE[1] - 10, 255] as [number, number, number]);
        const alpha = (rb2.warm ? 0.035 + 0.035 * cur.wisp : 0.045) * cur.bright * (lite ? 1.8 : 1);
        ctx.strokeStyle = `rgba(${col[0] | 0},${col[1] | 0},${col[2] | 0},${Math.min(alpha, 0.5)})`;
        ctx.lineWidth = Math.max(0.6, dpr * 0.6);
        const cA = Math.cos(rb2.tilt), sA = Math.sin(rb2.tilt);
        for (let l = 0; l < LINES; l++) {
          const off = (l / (LINES - 1) - 0.5) * rb2.width;
          ctx.beginPath();
          for (let s = 0; s <= STEPS; s++) {
            const u = s / STEPS;
            // The band's cross-section turns slowly along its length, so it
            // reads as a twisting sheet rather than a single line.
            const taper = Math.sin(Math.PI * u);
            const tw = u * 4 + t * (0.5 + cur.speed) + rb2.phase;
            const theta = u * Math.PI * 1.7 + rb2.phase + t * 0.15 + off * taper * Math.sin(tw) * 1.4;
            const phi = cur.amp * Math.sin(u * Math.PI * 2 * rb2.freq + t * 0.7 + rb2.phase) + off * taper * Math.cos(tw);
            let x = Math.cos(phi) * Math.cos(theta);
            let y = Math.sin(phi);
            let z = Math.cos(phi) * Math.sin(theta);
            const y1 = y * cA - z * sA; z = y * sA + z * cA; y = y1;
            const x2 = x * cosR + z * sinR; z = -x * sinR + z * cosR; x = x2;
            const y3 = y * cosT - z * sinT; y = y3;
            const px = cx + jx + x * rIn, py = cy + jy + y * rIn;
            if (s === 0) ctx.moveTo(px, py); else ctx.lineTo(px, py);
          }
          ctx.stroke();
        }
      }

      // Rim particles: brightest where the surface turns away from the viewer.
      for (let i = 0; i < rim.length; i += 4) {
        let x = rim[i], y = rim[i + 1], z = rim[i + 2];
        const x2 = x * cosR + z * sinR; z = -x * sinR + z * cosR; x = x2;
        const y3 = y * cosT - z * sinT; z = y * sinT + z * cosT; y = y3;
        const edge = 1 - Math.abs(z);
        const a = Math.pow(edge, 4) * 0.95 * cur.bright * (z > 0 ? 1 : 0.35) * (0.6 + 0.4 * rim[i + 3]);
        if (a < 0.02) continue;
        const mix = (y + 1) / 2;
        const r = 80 + mix * 90 + (rr - 92) * 0.3, g = 100 - mix * 30 + (rg - 110) * 0.3, b = 255;
        ctx.fillStyle = `rgba(${r | 0},${g | 0},${b},${Math.min(a, 1)})`;
        const size = dpr * (lite ? 1.2 : 1);
        ctx.fillRect(cx + jx + x * R * breathe * 0.995, cy + jy + y * R * breathe * 0.995, size, size);
      }
      ctx.restore();

      // Thin luminous edge.
      ctx.globalCompositeOperation = "lighter";
      ctx.strokeStyle = `rgba(${rr},${rg},${rb},${0.25 + 0.2 * cur.bright})`;
      ctx.lineWidth = dpr;
      ctx.beginPath();
      ctx.arc(cx + jx, cy + jy, R * breathe, 0, Math.PI * 2);
      ctx.stroke();
    };
    // Paint the first frame now so the orb never starts blank.
    frame(performance.now());

    return () => {
      cancelAnimationFrame(raf);
      ro.disconnect();
      io.disconnect();
    };
  }, [detail]);

  return (
    <canvas
      ref={canvasRef}
      role="img"
      aria-label={label ?? `Assistant: ${ORB_LABEL[state]}`}
      style={{ width: "100%", height: "100%", display: "block" }}
    />
  );
}
