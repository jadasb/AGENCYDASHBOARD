# UX/UI Design System

## Confirmed direction
Blend Notion clarity with Apple-like premium simplicity. Editorial layouts, soft colour, balanced information density.

## Brand relationship (confirmed 2026-12-09)
The OS has its own identity, separate from the agency brand. The agency brand is for client-facing and social work. The OS borrows **colour values only**: no agency names, logos or brand fonts.

## Typography and theme (confirmed)
- **Inter only**, everywhere.
- The default theme **follows the system** light/dark setting.
- Mobile: responsive web, used sometimes. Desktop is the primary device.

## Environment accents (confirmed tokens)
| JA WAR ROOM HQ | Hex |
|---|---|
| Lipstick red | `#B5180F` |
| Oxblood | `#6E1A1C` |
| Dusty rose | `#C98B8F` |
| Bone | `#EEEAE3` |
| Ink | `#0E0E0E` |

| NAMETBC HQ (orange + brown; replaces blue + pink) | Hex |
|---|---|
| Espresso | `#2B1A12` |
| Orange | `#E2621B` |
| Cream | `#F3E9DC` |

- NAMETBC CLIENT PORTAL: orange / red, to be revisited at portal build because it sits close to NAMETBC HQ's orange.

## Confirmed interaction preferences
- Light and dark modes
- Hybrid sidebar and top navigation
- Rearrangeable widgets
- Universal command bar
- Dashboard home plus persistent AI interface
- Large interactive AI orb on home; smaller floating orb throughout
- Orb states: idle, listening, thinking, executing, awaiting approval, complete, error
- Text-first; voice may be added later
- Orb visual reference (Image 10, confirmed): blue/violet particle-ribbon sphere, `../../REFERENCE IMAGERY/nuH9ArfS….jpeg`. Original design inspired by it, not a copy.

## Implementation (Phase 2)
- **Tokens** live in one place, `src/app/globals.css`. A `data-space` attribute (personal or agency) switches the palette, and the system setting switches light and dark. Shades not in the confirmed palette are marked "derived". The main one is a darker orange (`#B44A0F`) for readable orange text on cream.
- **Orb** (`src/components/Orb.tsx`): an original canvas drawing of a dark glass sphere with a particle rim and translucent twisting ribbons. Blue and violet are the base; the warm inner wisps follow the workspace (red for personal, orange for agency). Each of the 7 states sets its own speed, brightness and halo colour: idle, listening, thinking, executing, awaiting approval (amber), complete (soft green) and error (red, slight tremor). It slows down when reduced motion is on.
- **Navigation:** sidebar for modules, top bar for the workspace switcher, command bar (⌘K / Ctrl+K) and account. On mobile the sidebar becomes a drawer.
- **Widgets:** drag to reorder, or use the up and down buttons (keyboard-accessible). The order is stored per browser for now.

## Open
OS product names and logos, assistant names, motion details, client portal colours.
