# File map of assets/reference-site.html

One HTML file: `<style>` -> `<body>` markup -> one `<script>` (IIFE). Edit content, keep the engine.

## Markup (ids)
`#hd` header + `#nv` nav (`#mg1` mega-menu thumbnails are built by JS) - `#home` main containing, in order: `#vh` (hero injected for view pages), `#hero`, `#about`, `#disciplines` (expanding panels `#acc`), `#planning` (`#tabs`, `#chips`, `#rows`), `#coachs`, `#lieu` (collage `#gl`), `#carte` (cafe band `#cfh` + menu columns `.cfm` + `#cfp`), `#tarifs`, `#agenda` (`#ag`), `#faq`, `#contact` (form `#fm`) - `#pg` main for rendered interior pages - `<dialog id="lb">` lightbox - footer.

## Script, in order
- `VIDS`, `IMG` (`/*VIDS*/[]`, `/*IMGS*/[]` markers filled by build.py), `K` image keys -> index. Add a key = add a photo slot.
- `bg(key, tintColor, tintOpacity, extraClass, noShade)` builds a full-bleed photo layer (`.bgc > .pic + .tint + .shade`). Class `auto` = vertical parallax driven by `tick()`.
- Home data: `AC` (expanding panels: key, title, text, chips, tint), `TP`/`wk`/`X` (sample planning by day), `EV` (agenda cards), collage figures in the `E('gl')` line, `E('cfp')` photos.
- `tick()`: header state, reveal fallback, auto parallax, `[data-speed]` columns, calls `galx()` for the pinned exhibition.
- Interior pages: `CP` components (`f` facts, `s` split, `l` numbered list, `c` cards, `t` steps, `m` mats, `g` gallery, `h` schedule, `p` price rows, `q` FAQ, `u` menu columns, `ex` exhibition, `rl` reels slider, `mo` filter mosaic), `PG` page definitions (title, variant `v` l/c/g, image key, tint, lead, optional `wa` number, `S` = ordered component calls `[type, theme d|l, ...args]`), `pghero`, `pgnx`, `render`.
- View pages built from home sections: `VW` (title, lead, image, tint, `ids` of home sections to show), `setView`.
- `route()` + delegated click handler + `hashchange`; lightbox (`LG`, `lbs`) works on any `.lbk` element and on video tiles (`data-vi`).

## CSS blocks
Tokens in `:root`; header/nav/mega; `.bgc/.pic/.tint/.shade`; reveal helpers (`.mk`, `.it`, `.fi`); one block per section family; interior page block (`.ph`, `.fx`, `.sp`, `.cd`, `.st`, `.mt`, `.gr`, `.pr`, `.nx`); gallery block (`.ex`, `.rl`, `.msn`); a final mobile `@media (max-width:900px)` and reduced-motion rules. Later blocks intentionally override earlier ones.

## Adapting to a new client
1. Colors: `:root` variables, tints passed to `bg()`, `mix` colors in `AC`/`PG`.
2. Replace `K` keys and photo order; run build.py.
3. Rewrite copy in the HTML sections (hero, philosophy, pillars) and the data arrays above.
4. Replace the WhatsApp number (`wa.me/...`) and address/contact blocks; search the file for the old client's name.
5. Rename or drop `PG` entries and `VW` views to match the sitemap; keep view names distinct from element ids; update the menu markup (`#nv`) and the `mg1` thumbnail list.
6. Run `scripts/lint.py`, publish.
