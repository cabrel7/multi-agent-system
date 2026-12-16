# Lessons learned (bugs, causes, fixes)

Most rows apply to any front end; those about the Artifact environment apply to Prototype mode only. Add new rows after every project. The first lesson of the ORA project is process-level: every site came out alike because the work started from the previous site. Start from the diversity protocol.

Each row is a real failure from the ORA project. Use as a pre-publish checklist.

| Symptom reported | Root cause | Fix |
|---|---|---|
| Pinned horizontal scene "frozen on a line, empty space below" | `overflow-x:hidden` on both `html` and `body` makes body a scroll container, so `position:sticky` never sticks | Use `overflow-x:clip` on html and body (and on sections if needed). Never `hidden/auto` on an ancestor of a sticky element |
| Sections empty on desktop, fine on phone | Reveal used `clip-path` on the element watched by IntersectionObserver; Chrome desktop never reported it intersecting | Put the clip on a child (`.it .bgc`), observe the parent; add a scroll-based fallback that adds `.in` to visible elements |
| Horizontal scrollbar on mobile | Grid item `min-width:auto` grew to fit a nowrap flex row (day tabs) inside it | `min-width:0` on grid children; `overflow-x:clip` on html/body; check fixed-width pieces |
| Mobile menu "shifts", dropdown in a straight line | Desktop `.mega.m6{grid-template-columns:repeat(6,1fr)}` (specificity 0,2,0) beat the mobile `.mega{...}` override | Override with equal or higher specificity (or `!important`) inside the media query; on mobile show 2 columns without thumbnails |
| Fixed mobile nav confined to header | `backdrop-filter`, `transform` or `translate` on header create a containing block for fixed children | Remove backdrop-filter on mobile; hide the header on scroll with `top`, not transform |
| Click on a button does nothing | Router depended on `hashchange`, which may not fire in the viewer | Delegated click handler for `a[href^="#"]` that sets the hash and calls `route()`; keep `hashchange` too; guard against double render |
| `hidden` sections still visible | `.hero{display:flex}` beats the UA `[hidden]` rule | `[hidden]{display:none!important}` |
| Looks like a template | Same composition in every section | Vary compositions (see SKILL.md), keep a composition log while building |
| "Colors dominate, not the photos" | Flat color panels, heavy gradients | Photos full-bleed, brand color only as 20-45% tint |
| "Shapes look childish" | Arches, ovals, capsules, organic masks | Rectangles with tiny radius; vary aspect ratios and offsets |
| "Less text" misread | Removed content instead of shortening it | Short but real content in every section |
| Menu too long | 5-6 top-level items with sub-menus | 4 items + CTA, one rich dropdown, secondary links in a thin row |
| Edit published but nothing new | File patched but not published | Always publish with the same `url`; after patching run lint and publish |
| Photo links unusable | Container cannot reach the image host; published pages block remote images | Ask for uploads or for the domain to be allowed; embed as data URIs |
| Section reveal never plays after filter | Fallback re-added `.in` instantly | Mark elements with `data-h` while a staggered reveal is pending and exclude them from the fallback |
| Reels / rails hard to use on desktop | Horizontal scroll only | Arrows, mouse drag with `pointer` events, autoplay with pause on hover/touch |

## Mechanics worth remembering
- Parallax on children of a sticky element does not move (the parent rect is constant): drive it from scroll progress of the tall wrapper (`-top/(height-viewport)`).
- Autoplay panels: start when >= 50% visible (IntersectionObserver), pause on scroll, hover or focus, resume 1.5 s after scrolling stops, stop for good on click/tap; add a progress bar that restarts via CSS class so the user sees the timing.
- `details` animation: fade/slide the answer with a keyframe; add `::details-content` transition as progressive enhancement.
- Dialogs for lightbox: `dialog.showModal()`, backdrop blur, arrows, video support via data-URI `<video controls autoplay loop playsinline>`.
- Use `svh` units for full-height sections and add `env(safe-area-inset-*)` padding.
- `scrollTo({top:0,behavior:'instant'})` when switching pages (html has smooth scrolling).
- Keep apostrophes typographic (U+2019) inside JS strings to avoid quote breakage.
- Embedded images: ~2.3 MB for ten photos; reuse the same data URI only through the JS array, not by pasting it multiple times in the source.

## Pre-publish checklist
1. `python scripts/lint.py site.html` shows no ERROR.
2. No two adjacent sections share a composition; images differ between neighbours.
3. Menu: <= 4 items + CTA; mobile overlay tested mentally at 390 px.
4. Every placeholder is visible and listed; nothing invented.
5. Routes: each menu link has a target; view names do not collide with ids; logo goes home.
6. Reduced-motion rules exist; contrast on tinted photos is readable (shade gradient present).
7. Published with the same URL; hand-off message lists unseen animations and what to test.
