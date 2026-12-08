
# Mode « maquette de présentation » (Artifact, fichier HTML unique)

Extrait du skill `premium-site-mockup` (projet ORA Wellness), conservé tel quel pour le mode maquette. Les règles de design génériques sont dans `../SKILL.md` ; ce fichier ajoute le flux et les contraintes propres à une maquette publiée comme Artifact.

Produces a pitch-ready prototype of a business website: dark/light rhythm, full-bleed photography with low-opacity brand tints, one distinct composition per section, real content from the client's own channels, several interior pages, and a short menu. Everything lives in one HTML file that is published as an Artifact and updated in place at the same URL.

Start from `assets/reference-site.html` (the finished ORA Wellness site with images stripped). Do not rewrite the engine (router, components, effects); replace the content data and adapt the patterns. `references/file-map.md` says where each thing lives.

## Workflow

1. **Frame the brief (one question at most).** Category, language (write client-facing copy in the client's language; ORA = French), purpose (pitch to a prospect vs. final site). Default to: pitch mockup, mobile + desktop, WhatsApp as the booking channel when the market uses it.
2. **Research the client before designing.** Search the web for an official site, socials, rating, address. Treat user-supplied screenshots (Instagram grids, menus, posters) as the main source: extract offers, prices, schedules, coach names, phone numbers, events, taglines, house rules. Follow `references/content-sourcing.md` and keep a content ledger: real / expired / placeholder.
3. **Estimate the palette from the screenshots** (dominant colors per sub-brand, plus a dark neutral and a cream). State clearly that it is estimated. Fonts: one editorial serif for titles, one clean sans for text. Brand colors are used as tints over photos (20-45% opacity), not as flat backgrounds.
4. **Choose the structure for the category.** Read `references/category-playbooks.md`. Decide the sitemap, a top menu of at most four items plus one CTA, and the home section order. No two adjacent sections may share the same composition.
5. **Get the photos.** Ask early for real photos (and short MP4 clips). The container cannot reach arbitrary sites and a published page cannot load remote images (see Constraints), so ask the user to upload files or to allow the image domain in their network settings. Until then use tonal gradients, never icon drawings or illustrations. Assign each photo to sections so that adjacent sections use different images or crops.
6. **Build.** Copy the reference, replace the data (`K`, `AC`, planning, `EV`, `PG`, `VW`, copy in the HTML sections), then run `scripts/build.py` to embed images. Pick patterns from `references/patterns.md`; apply the design rules below.
7. **Verify.** You usually cannot render the page. Run `scripts/lint.py` (known pitfalls + JS syntax), walk through `references/lessons-learned.md`, and say plainly that animations were not seen. Ask the user to test on desktop and phone and send screenshots when something is off.
8. **Publish and hand off.** Publish with the Artifact tool (publish again with the same `url` to update; patching a file is not delivery until it is published). End with: what was built, what is still a placeholder, what must be confirmed with the client, licence/brand-logo warnings on stock images, and one question about the next step.

## Design rules (each one came from user feedback)

- **Images first, color second.** Photos are full-bleed backgrounds, collage tiles and cards. Color appears only as a low-opacity tint or a thin accent. If a section looks like colored boxes, it is wrong.
- **Simple shapes.** Rectangles with 0-4px radius. Arches, ovals, capsules and organic blobs read as childish; use them only if the brand itself uses them. Variety comes from aspect ratio, size, offset and layout, not from fancy masks.
- **One recipe per section is a bug.** "Photo + dark gradient + big title bottom-left" repeated eight times looks like a template. Rotate compositions: full-bleed hero, typographic block on cream, expanding panels, editorial collage, pinned horizontal exhibition, data table with hover preview, card grid with text below the image, split text/photo, menu columns, accordion, form over photo.
- **Less text, not no text.** Every section keeps real, specific content (an offer, a price, a name, a rule) in short lines. Empty hero-only sections feel unfinished.
- **Follow the category's conventional structure** (see playbooks) and then make each piece better; users read familiar patterns (planning, coaches, pricing, FAQ, contact) as professionalism.
- **Rhythm.** Alternate dark and cream sections, keep most of the page dark if the user asked for premium/dark. Use at most one or two pinned (sticky) sections; long pinned sections are tiring on mobile.
- **Effects must differ**: parallax is only one tool. Also use Ken Burns zoom, mask text reveals, scroll-filled words, curtain wipes, clip reveals in different directions, hover-follow previews, autoplay with progress bar, horizontal scrubbing, sliders, filters, stacked cards, expanding clip reveals.
- **Menu: short.** At most four top-level items + CTA. Primary dropdown = the offer (thumbnail cards + a thin row of secondary links). Mobile = full-screen overlay, two columns, no thumbnails, animated.
- **Interior pages differ from each other** (different component order and variants) and end with a booking CTA and links to sibling pages.
- **Mobile is designed, not adapted**: test the menu, horizontal overflow, tab bars with many pills, 2-column fallbacks.
- **Honesty about unknowns.** Price or hours not known: show "Prix à confirmer / Horaires à confirmer" visibly. Never invent testimonials, ratings, statistics or coach photos. Label sample schedules as examples. Mark expired promos as past editions.

## Constraints of a published Artifact page (all verified the hard way)

- One self-contained .html, < 16 MB. Scripts only from cdnjs / jsdelivr / tailwind CDN / jquery; stylesheets only from Google Fonts. **No remote images, no fetch to other sites**; embed images as `data:` URIs (resize to <= 1600 px, JPEG q ~80, upscale tiny sources to ~1400 px; ten photos ~ 2.3 MB).
- Routing: only a plain `#name` (ASCII letters, digits, hyphens) is safe. `hashchange` alone proved unreliable, so also handle clicks on `a[href^="#"]`. Never reuse a name for both an on-page anchor and a view.
- Add `viewport-fit=cover` and safe-area padding; typographic apostrophes and quotes in visible text (use U+2019 inside JS single-quoted strings so the quote does not break them).
- localStorage works but is per viewer; do not depend on it. Use `Artifact` action `edit` for small changes; for many changes patch the file with a script, run `scripts/lint.py`, then publish with `url`.
- The Artifact "Design" type is a static canvas: use it for static screens only. Scroll effects, sticky scenes and routing need the HTML-page route used here.

## Interaction recipe for feedback rounds

Users react in short, informal French messages. Translate each complaint into a root cause before patching: "nothing displays on PC" -> a reveal that never fires (clip-path on an observed element); "frozen on a line, empty space below" -> `position:sticky` broken by `overflow-x:hidden` on html and body; "mobile menu shifts" -> a desktop grid rule with higher specificity than the mobile override; "nothing happens on click" -> router depends on an event that does not fire. When a bug cannot be reproduced, harden the mechanism (fallback, delegated handler, simpler layout) rather than guess, and say so. Details in `references/lessons-learned.md`.

## Deliverables checklist

- Published Artifact URL (same URL across iterations) and which pages/routes exist.
- Palette used and that it is estimated.
- Placeholder list ("à confirmer"), expired items, items inferred from social posts.
- Photo notes: low-resolution, visible third-party logos, AI-looking images, repeated images, missing videos.
- Optional commercial proposal as a document (problem, solution, pages, options, timeline, investment placeholders, next steps) and a short outreach message.

## Files

- `references/file-map.md` - where to edit in the reference site.
- `references/patterns.md` - pattern library: those in the reference plus extra patterns for other mockups.
- `references/category-playbooks.md` - sitemaps and signature interactions by business category, plus mockup types other than websites.
- `references/content-sourcing.md` - extracting real content from screenshots and social posts, placeholder policy.
- `references/lessons-learned.md` - bugs, causes, fixes; pre-publish checklist.
- `scripts/build.py` - compress and embed images/videos into the template, report sizes, check JS.
- `scripts/lint.py` - static checks for the known pitfalls.
- `assets/reference-site.html` - the ORA reference implementation.
