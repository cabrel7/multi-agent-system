# Design system engine

Create a system per project from the Design DNA. Tokens first, components second, pages last.

## Tokens (generate with `python scripts/tokens.py --direction <id> --set accent=#... [--html]`)
- Color: `--bg --surface --text --muted --accent --accent2`, plus semantic `--success --warning --danger --info` (keep them consistent across directions), and `--focus` (visible, 3:1 against adjacent colors).
- Type: `--font-display --font-body --font-mono`, fluid scale `--step-m1 ... --step-5` from a ratio (1.2 humanist, 1.25 grotesk/geometric, 1.333 serif, 1.5 display), `--tracking`, `--text-case`, `--display-weight`. Line height 1.1-1.2 for display, 1.5-1.65 for body; measure 55-75 characters.
- Space: base unit `--space` (compact 5-6px, comfortable 8px, airy 12px) with a 4/8 progression; section padding 6-14vh depending on density.
- Shape: `--radius --border --shadow`. Radius, border and shadow are part of identity: one consistent language.
- Motion: durations 150/300/600 ms, one easing curve per direction, reduced-motion fallback for everything non-essential.
- Breakpoints: 390 (mobile), 768 (tablet), 1024, 1440. Design mobile first; verify at those widths.

## Contrast and accessibility rules
- Body text 4.5:1, large text 3:1, UI components 3:1. Check accent-on-bg and text-on-accent pairs; tinted photos need a shade gradient under text.
- Touch targets >= 44px; visible `:focus-visible`; semantic landmarks; labels for inputs; alt text for informative images; `prefers-reduced-motion`.
- Contrast ratio: (L1 + .05) / (L2 + .05) with relative luminance of sRGB channels.

## Components checklist (define states for each)
Button (default, hover, focus, active, disabled, loading), link, input/select/textarea (default, focus, filled, error, disabled, help), checkbox/radio/switch, tabs, accordion, modal/drawer, toast/alert, card variants, table (sort, empty, loading), pagination, breadcrumbs, badge/chip, avatar, tooltip, skeleton, empty state, error state, navigation (desktop + mobile), footer.
Per archetype add: product card, price card, stepper, calculator, filter bar, cart/drawer, schedule row, KPI card, chart wrapper, document row.

## Starter files (neutral, no identity)
- `starter/base.css` - reset, fluid type from tokens, container/grid/stack helpers, button/card/input primitives driven by variables, focus and reduced-motion rules.
- `starter/behaviors.js` - reveal-on-scroll with fallback, mobile nav toggle, accordion, tabs, simple lightbox, optional hash router. Use only what the project needs; never copy a previous project's CSS or section markup wholesale.

## Design system spec document
`templates/design-system-spec.md`-style summary: concept, tokens table, type specimen, component inventory with states, composition rules, motion rules, accessibility notes, do/don't. Keep it to one page for showcase sites; longer for apps.
