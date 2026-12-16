# Design DNA and the diversity protocol

## Why sites end up looking alike
Same starting file, same palette logic ("premium = dark + serif + cards"), same section order, same hero. Fixing colors and copy does not change identity. Identity comes from combinations of axes. This skill separates three levels and forces a decision at each one.

## The three levels
1. **Archetype** (what the project IS): institutional, e-commerce, SaaS, marketplace... decides pages, flows, components, states, trust signals. See `archetypes.md`.
2. **Direction** (how it FEELS): palette logic, type pairing, shape language, density, imagery, motion. See `design-library/directions.json` (20 directions) and invent new ones when the project asks.
3. **Composition** (how it is ORGANISED): hero, navigation, section layouts, card systems, data presentation. See `compositions.md`.
The levels are independent: two e-commerce sites can use boutique-minimal vs playful-commerce; the same direction can carry different compositions.

## Design DNA card (write it before building; store it in `design-dna.json`)
Fields: `project`, `archetype`, `direction` (id or "custom"), `concept` (one sentence), `palette` (bg, surface, text, muted, accent, accent2 + the rule that produced them), `type` (display, body, mono, scale ratio, case, tracking), `shape` (radius, border, shadow), `density`, `grid`, `hero` (composition id), `nav` (pattern), `imagery`, `motion` (level + signature), `signature_moment` (the one memorable interaction or layout), `section_sequence`, `avoid`.
See `templates/design-dna.json`.

## Diversity protocol (mandatory at the start of every project)
1. **Read the history** (`design-log.md`, or a memory store if the environment has one, or ask the user for their last 3 sites). Never reuse a previous project's design automatically; the ORA example is one direction among 20.
2. **Run** `python scripts/pick_directions.py --archetype <type> --keywords "<mood words>" --seed "<project name>" --history design-log.json` (add `--surface app` for application UIs, `--wildcard` for one unexpected candidate). It returns three directions that fit the archetype and differ on dark/light, type class, radius, density and motion, and it penalises recently used ones.
3. **Show the choice**: in Prototype mode run `scripts/direction_board.py --ids a,b,c --out board.html` and publish it so the user sees palette, type, shape and a mini hero for each; otherwise describe them with the `templates/design-proposal.md` format. Hybrid rule: if one direction is clearly right, pick it and say why; if two or three are credible and very different, ask once.
4. **Customize**: bring the client's brand colors/logo into the palette (a direction's colors are a starting recipe, not a fixed palette); adjust type, radius, density. Write the DNA card.
5. **Compose**: choose compositions for each section from `compositions.md`, avoiding the hero and nav patterns of the last three projects and any two neighbouring sections with the same composition.
6. **Build, then fingerprint**: `python scripts/fingerprint.py site.html > site.fp.json` and compare with earlier projects' fingerprints (`--compare old.fp.json ...`). At 60% or more similarity change at least three axes before delivering.
7. **Log it**: append one line to `design-log.md` (date, client, archetype, direction, accent hex, fonts, hero, nav, signature) and keep the fingerprint.

## Rules of the Creative Engine
- The project dictates the design; a template or earlier project never does.
- "Premium" is not a style. Luxury can be bright and typographic (editorial), a bank can be warm (corporate-trust + organic accents), a gov portal can be handsome without decoration (civic-accessible).
- Do not default to: dark mode, serif display type, full-bleed photo heroes, three-card rows, rounded cards with soft shadows. If you use one of these, justify it in the DNA card.
- Vary at least three of: light/dark, type class, radius, density, hero composition, nav pattern, grid, imagery treatment.
- Brand constraints win: existing logo, colors, tone, and regulatory needs override the direction.
- Typography carries identity: choose a real pairing (display + body, optionally mono) from the direction or justify another; set a scale and tracking; avoid system fonts as the final look.
- Imagery is a decision: documentary, product cut-outs, UI screenshots, illustration, abstract mesh, none. Never fill with generic stock if the client has real material.
- Motion level follows the audience: none/low for civic, health, finance; medium for product and commerce; high only for studios, events, entertainment.
- Every direction has an "avoid" list in the JSON; read it.

## Inventing a new direction
When no direction fits, derive one: pick a real-world reference domain (e.g. maritime charts, newspaper classifieds, lab notebooks, transit maps), extract palette, type, shape and layout rules from it, express them in the same JSON fields, then add it to the library with an `id`. Check it differs from the nearest existing direction on at least three axes.

## History file format (`design-log.json`)
`[{"date":"2026-12-14","client":"ORA Wellness","direction":"dark-immersive","archetype":"hospitality-local","accent":"#D6F03A","fonts":["Cormorant Garamond","Inter"],"hero":"full-bleed media","nav":"mega"}]` plus a human-readable `design-log.md` mirror.
