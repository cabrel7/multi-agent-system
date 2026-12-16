---
name: universal-website-engine
description: Design and build any kind of website or web app with a genuinely different visual identity each time - institutional, government portal, university, bank/fintech, SaaS, dashboard, e-commerce, marketplace, restaurant/hotel/fitness, real estate, portfolio, media, nonprofit, event. Use this skill whenever the user asks for a website, redesign, landing page, web app, dashboard, mockup, prototype or "maquette", or complains that their sites all look the same. It runs a diversity protocol (project archetype, art direction picked from a 20-direction library, composition choices, design DNA card, fingerprint anti-repetition check), then builds in Prototype mode (single-file HTML for client demos), Production mode (full-stack with stack selection, security and tests) or Existing-project mode (audit and redesign), with visual QA and an honest delivery report.
---

# Universal website engine

Goal: any type of site, with a design that comes from the project, never from the previous project. The project dictates design, architecture and technology; a template never does.

## Three levels (decide each one separately)
1. **Archetype** - what the project is (`references/archetypes.md`): pages, flows, components, states, trust signals.
2. **Direction** - how it feels (`design-library/directions.json`, 20 directions + invent new ones): palette logic, type, shape, density, imagery, motion.
3. **Composition** - how it is organised (`references/compositions.md`): hero, navigation, section layouts, cards, data views.
Details and the anti-repetition protocol: `references/design-dna.md`.

## Modes (state the mode in your first message)
- **Prototype** - interactive demo/proposal, single HTML file, simulated data (published as an Artifact in Claude). Constraints in `references/delivery-modes.md` section 1.
- **Production** - real frontend + backend + data + auth + deployment, tests, security (`delivery-modes.md` section 2).
- **Existing project** - detect stack, audit, redesign or extend without breaking anything (`delivery-modes.md` section 3).
Never apply the Artifact constraints to Production work, and never present a prototype as production.

## Workflow (hybrid: autonomous, ask only at real decisions)
Phases and gates are in `references/workflow.md`: discovery, research, design exploration, UX architecture, design system, technical architecture, implementation, quality, delivery.
Ask the user only when: very different directions are equally credible; a business rule is ambiguous; a technical choice commits maintainers; credentials or production are involved; a strategic decision cannot be inferred. Never ask about individual colors, spacing or file layout. Maximum three questions at a time.

## Diversity protocol (mandatory at the start of every project)
1. Read the design history (`design-log`, a memory store, or ask for the last three sites). Do not reuse a previous project's design.
2. `python scripts/pick_directions.py --archetype <type> --keywords "<moods>" --seed "<project>" [--surface app] [--history design-log.json] [--wildcard]` -> three distinct directions.
3. Show them: `python scripts/direction_board.py --ids a,b,c --out board.html` (publish it) or use `templates/design-proposal.md`. Pick one yourself when it is clearly right and say why.
4. Customize with the client's brand; write the DNA card (`templates/design-dna.json`); generate tokens with `python scripts/tokens.py --direction <id> --set accent=#... --html`.
5. Choose compositions per section; no two neighbouring sections alike; hero and nav different from the last three projects.
6. After building: `python scripts/fingerprint.py site.html > site.fp.json`, compare with earlier fingerprints; at 60% or more change at least three axes.
7. Log the project (date, client, archetype, direction, accent, fonts, hero, nav, signature).

Browse the full visual catalogue first when the user wants to see options: `design-library/direction-board.html`.

## Creative rules
- "Premium" is not a style. Do not default to dark mode, serif display, full-bleed photo heroes, three-card rows or soft rounded cards; if you use one, justify it.
- Vary at least three of: light/dark, type class, radius, density, hero, nav, grid, imagery, motion.
- Brand and regulatory constraints override the direction. Real content beats stock; never invent testimonials, statistics, prices, coaches or ratings; show placeholders visibly.
- Motion level follows the audience (none/low for civic, health, finance; high only for studios, events, entertainment). Respect `prefers-reduced-motion`.
- Typography carries identity: a real pairing, a scale, tracking and case decided in the DNA card.
- Content is short but specific; one signature moment per site, not per section.
- Design for mobile first (390 / 768 / 1440), including the local context: low bandwidth, WhatsApp and mobile-money habits where relevant, the client's language.

## Cinematic, 3D and WebGL
Directions `cinematic-film`, `3d-product-showcase`, `shader-atmospheric` and `neo-futurist` are flagged `heavy`: the picker proposes them only when the brief mentions 3d / cinematic / webgl / film / video / shader / configurator / immersive, or with `--allow-heavy`. Before using them read `references/cinematic-3d.md` (technique choice, performance budgets, fallbacks, lite mode, recipes with code for Three.js, shaders, scroll-scrubbed video, image sequences, GSAP, depth layers, letterbox/grain) and ask early for real assets (video, GLB models, renders). Content must work without WebGL; offer a lite mode for low-bandwidth audiences; disclose that you could not watch the render. A working demo is in `starter/cinematic-3d-demo.html`.

## Building blocks
- `starter/base.css` + `starter/behaviors.js`: neutral primitives driven by tokens (no identity). Use what you need.
- `references/design-system.md`: tokens, scale, contrast, component states.
- `references/interactions.md`: effect library (parallax, curtain, exhibition, sliders, filters, lightbox, mega menu, scroll-filled text, and more). Tools, not identity.
- `examples/ora-wellness/`: one finished prototype (dark-immersive) showing mechanics. An example, never a starting template.

## Quality (verifiable)
`references/quality.md`: visual QA at three widths (`scripts/visual_qa.py` with Playwright, then look at the screenshots), accessibility, performance, SEO, security, state coverage (loading, error, empty, permission), diversity fingerprint. Prototype mode also runs `scripts/lint_prototype.py` (known pitfalls: sticky vs overflow, IntersectionObserver with clip-path, grid min-width, router, remote assets). If a check could not be run, say so; never claim responsive or tested without evidence.

## Content and research
`references/content-sourcing.md`: mine the client's materials (screenshots, socials, site), keep a real/expired/placeholder ledger, flag licences and visible third-party logos. Ask early for real photos and short videos; stock is a flagged stopgap.

## Delivery
End every project with `templates/delivery-report.md`: works (and how verified) / tested / simulated / needs credentials / risks / not done / next steps, plus the DNA summary and fingerprint result. Prototype: published URL (update the same URL on iterations; patching a file is not delivery). Production: repository, README, environment, deployment steps.

## Lessons
`references/lessons-learned.md` records real bugs and their causes (e.g. `overflow-x:hidden` on html+body breaks `position:sticky`; observing an element that carries `clip-path`; grid items without `min-width:0`; router relying on `hashchange` only). Add a row after every project.

## Files
- `references/`: design-dna, archetypes, compositions, workflow, design-system, delivery-modes, quality, cinematic-3d, content-sourcing, interactions, lessons-learned
- `design-library/directions.json`: machine-readable art directions (20)
- `design-library/direction-board.html`: visual catalogue of all directions (open or publish it; regenerate with `python scripts/direction_board.py --all --out design-library/direction-board.html` after adding a direction)
- `scripts/`: pick_directions, direction_board, tokens, fingerprint, detect_stack, visual_qa, embed_assets, lint_prototype
- `starter/`: base.css, behaviors.js, cinematic-3d-demo.html
- `templates/`: project-brief, design-proposal, design-dna.json, delivery-report, design-log
- `examples/ora-wellness/`: reference prototype
