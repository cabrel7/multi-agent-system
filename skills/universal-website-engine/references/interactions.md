# Interaction and effect library

These are TOOLS, not an identity. A pattern gives behaviour; the direction and composition decide how it looks. Match the motion level of the direction (none/low for civic, health, finance). The reference mechanics live in `examples/ora-wellness/reference-site.html`.

# Pattern library

Helpers assumed: `clamp(v)=Math.min(1,Math.max(0,v))`, `prog(el)=clamp(-rect.top/(rect.height-innerHeight))` (progress through a tall wrapper that contains a sticky 100svh child), `bg(key,tint,opacity,cls,noShade)` (photo + tint + shade layer). Call all scroll code from one rAF-throttled `tick()`.

## A. Already implemented in examples/ora-wellness/reference-site.html (read the code there)
1. **Ken Burns hero**: `.hero>.bgc{animation:kb 22s ease-out both}` (`from{scale:1.18}`), words with staggered `up` keyframes, bar of facts at the bottom.
2. **Mask text reveal** `.mk>span{translate:0 110%}` -> `.mk.in>span{translate:0 0}`.
3. **Expanding panels** (`#acc`): flex 1 -> 6 on hover/tap, vertical label when collapsed, autoplay every 5 s with lime progress bar, pause on scroll/hover, stop on click.
4. **Hover-follow preview** on schedule rows (fixed `.pv` div follows the cursor; disabled on touch).
5. **Editorial collage** (`#gl`): three columns with different `data-speed` parallax, clip reveals from different directions.
6. **Pinned horizontal exhibition** (`CP.ex` + `galx`): sticky 100svh stage, track `translate = -progress*(scrollWidth-vw)`, per-frame inner parallax via `--tx`, giant outlined ghost text moving slower, museum captions.
7. **Reels slider** (`CP.rl` + `rsl`): 9:16 tiles, arrows, autoplay 4 s, mouse drag, real `<video>` when `VIDS[i]` exists, otherwise a slow pan animation on the photo.
8. **Filter mosaic** (`CP.mo` + `mflt`): CSS columns masonry, chips, staggered re-reveal.
9. **Lightbox** with arrows and video support (`.lbk` elements).
10. **Mega menu**: thumbnails for the offer + one thin row of secondary links; mobile = full-screen circular reveal, 2 columns.
11. **FAQ**: `details` with keyframe fade, rows revealed in cascade.
12. **Hash router with pages and views**: see `route()`, `render()`, `setView()`.

## B. Used in earlier iterations (snippets)
13. **Scroll-filled words with inline photos** (manifesto)
```js
// wrapper height 240svh, sticky child with <p> of <span class="w"> and <span class="ii"> (inline photo, width 0)
var q=prog(sec);spans.forEach(function(w,i){var v=clamp(q*1.2*spans.length-i);
 if(w.className==='ii'){w.style.width=2.2*v+'em';w.style.opacity=v}else w.style.opacity=.15+.85*v});
// background: 3 stacked .bgc, opacities cl((q-.3)/.2) and cl((q-.65)/.2), pic --z=1+.16*q
```
14. **Curtain story**: N full-screen layers in a sticky stage, tall wrapper `height:calc(N*100svh)`.
```js
var p=prog(story)*(N-.5);layers.forEach(function(l,i){var t=i?clamp((p-i+.4)/.4):1,nt=i<N-1?clamp((p-i-1+.4)/.4):0;
 if(i)l.style.clipPath='inset('+(1-t)*100+'% 0 0 0)';l.style.scale=1-.05*nt;l.querySelector('.dim').style.opacity=.5*nt;
 l.querySelector('.pic').style.setProperty('--z',1+(i?.16*(1-t):0))});
```
Use once at most; keep text per layer different in structure if possible.
15. **Sticky card stack**: `.dc{position:sticky;top:calc(10svh + var(--i)*22px);height:74svh;transform-origin:50% 0}`; shrink each card by the progress of later cards.
```js
cards.forEach(function(c,i){var s=0;for(var j=i+1;j<n;j++)s+=clamp(1-(cards[j].getBoundingClientRect().top-(vh*.1+j*22))/(vh*.6));
 c.style.scale=1-.05*s;c.style.filter='brightness('+(1-.3*s)+')'})
```
16. **Expanding rectangle reveal** (photo opens from a small centered rectangle while zooming out): `.cA{clip-path:inset(26% 30%)}`; `a=clamp(p/.4)`; `clipPath='inset('+26*(1-a)+'% '+30*(1-a)+'%)'`; `pic --z=1.45-.45*a`; then crossfade a second photo and fade in the menu.
17. **Body color fade by section**: `body{transition:background-color 1.4s}`; `IntersectionObserver` with `rootMargin:'-50% 0px -50% 0px'` sets `body.style.backgroundColor=el.dataset.bg`. Keep the palette within 2-3 dark tones.

## C. Extra patterns for other mockups (same style)
18. **Split scrollytelling**: grid 2 columns; left = steps (`min-height:90svh`), right = `position:sticky;top:0;height:100svh` stack of photo layers. An IntersectionObserver on steps (`rootMargin:'-45% 0px -45% 0px'`) toggles `.on` on the matching layer (opacity crossfade 1 s). Good for process, rooms, services.
19. **Before / after slider**: two stacked photos; the top one `clip-path:inset(0 calc(100% - var(--x)) 0 0)`; `<input type=range min=0 max=100>` sets `--x` on `input`. Use for renovation, aesthetics, dentistry, design (needs two real photos).
20. **Count-up stats** (only with real numbers): on reveal, `requestAnimationFrame` from 0 to `data-n` over 1.4 s with ease-out, format with `toLocaleString('fr-FR')`.
21. **Testimonial slider** (only real quotes): scroll-snap row, big serif quote, name and source, autoplay 6 s like the reels slider.
22. **Pricing toggle**: container `data-mode="m|y"`; buttons set it; CSS `[data-mode=m] .y{display:none}`; show the saving only if the client actually offers it.
23. **Magnetic buttons and custom cursor**: on `mousemove` over `.pill`, `translate = (dx*.2, dy*.2)`; a fixed 12px circle follows the pointer (`pointer-events:none`, `mix-blend-mode:difference`), grows over links; disable on touch.
24. **Horizontal timeline / history**: reuse the exhibition mechanic with year labels and one fact per frame (real history only).
25. **Branch/location selector**: tabs swap a photo, address, hours, phone and a Maps link (`https://www.google.com/maps/search/?api=1&query=...`). Do not embed an iframe map.
26. **Booking widget mock**: strip of the next 7 days (`new Date()`), time chips, discipline select, button building `wa.me/<number>?text=<day, time, service>`. Honest label: "Créneaux d'exemple".
27. **Page transition curtain**: fixed `.pt` overlay `translate:0 100%` -> `0 0` (0.5 s), render the new view while covered, then slide away. Disable under reduced motion.
28. **Lookbook hotspots**: absolutely positioned dots (percent coordinates) on a photo; click opens a card (product/room/dish name, price placeholder).
29. **Video hero**: `<video autoplay muted loop playsinline>` over the photo with the photo as fallback; pause on `prefers-reduced-motion`; keep clips <= 10 s, 720p, no audio, < 2.5 MB each when embedded.
30. **Sticky mobile booking bar**: fixed bottom bar with the CTA and phone, `padding-bottom:env(safe-area-inset-bottom)`, appears after the hero (IntersectionObserver on the hero).
31. **Phone frame + bottom tab bar** (app mockups): `.phone{width:360px;height:740px;border-radius:44px;border:10px solid #111;overflow:hidden;position:relative}` with a status bar, scrollable content and a 4-tab bottom bar; show 3 screens side by side on desktop, one with swipe on mobile. Mock data only.
32. **Marquee ticker**: duplicate the text twice in one inline-block and animate `translate:-50% 0` linearly; use for categories ("Café · Gym · Padel ...") or press logos (real ones only).
33. **Sticky section index**: small fixed counter ("03 / 08") updated by scroll position for long scenes.
34. **Image-led hover list**: large serif list items; hovering reveals the associated photo as a background layer behind the list (cross-fade), on touch show the photo inline. Good for services, menu categories, case studies.
35. **Duotone image tiles**: `filter:saturate(.75)` at rest, `saturate(1.1)` + `scale(1.06)` on hover for mosaics.

## Composition log (fill while building)
| Section | Composition | Image key / crop | Effect | Theme |
|---|---|---|---|---|
Reject a plan if two neighbouring rows repeat composition or image.
