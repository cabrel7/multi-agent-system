# Cinematic, 3D and WebGL design

Directions that use this file: `cinematic-film`, `3d-product-showcase`, `shader-atmospheric`, `neo-futurist` (flagged `heavy` in directions.json; `pick_directions.py` offers them only when the brief says 3d / cinematic / webgl / film / video / shader / configurator / immersive, or with `--allow-heavy`).

## 1. What belongs here
- **Cinematic**: video-led storytelling, graded footage, letterbox bars, film grain, vignette, title cards, chapters as scenes, scroll-scrubbed video, dolly-zoom stills, cross-dissolves.
- **3D**: WebGL objects (Three.js), CSS 3D transforms, product viewers and configurators, scroll-driven cameras, hotspots.
- **Generative**: fragment-shader backgrounds, particle fields, pointer-reactive gradients.
- **Depth without WebGL**: layered parallax with `perspective` and `translateZ`.

## 2. Choosing the technique (cheapest that delivers the idea)
| Technique | Cost | Use when | Prototype mode | Production mode |
|---|---|---|---|---|
| Depth layers (CSS perspective) | low | editorial/portfolio depth | yes | yes |
| CSS 3D (tilt, flip, cube) | low | cards, product tiles | yes | yes |
| Video hero loop (muted, playsinline, poster) | medium | ambience, venues | short clip embedded (<2.5 MB) | hosted MP4/WebM + poster |
| Scroll-scrubbed video (`currentTime`) | medium | product/film story | tiny clip only | yes, all-intra encode |
| Canvas image sequence (webp frames) | medium-high | Apple-style product reveals | ~30-40 small frames | hosted frames + preload |
| Three.js, procedural geometry | medium | abstract hero, brand object | yes (cdnjs r128) | yes |
| Three.js + GLB model | high | real product | only if GLB < 3 MB as data URI; else Production | R3F/Three + Draco/Meshopt + KTX2 |
| Fragment shader background | medium | atmospheric studios | yes (raw WebGL) | yes (OGL/Three) |
| GSAP ScrollTrigger timelines | low-medium | pinned scenes, sequencing | yes (cdnjs 3.12.5) | yes |
| Spline / Rive / Lottie / model-viewer | medium | quick 3D/animation embeds | blocked hosts | yes |

## 3. Budgets and rules (non-negotiable)
- Content is real HTML first; 3D/video is decoration. Text, prices and CTAs must work without WebGL.
- **Fallbacks**: WebGL unavailable -> static poster or gradient; `prefers-reduced-motion` -> still frame or slow loop; slow connection or `saveData` -> poster only; always offer a visible "Lite mode" switch for low-bandwidth audiences (many African mobile networks).
- **Performance**: target 60 fps; cap device pixel ratio at 1.5-2; render at 0.5-0.75 scale for shaders; pause the loop when off-screen (IntersectionObserver) and when the tab is hidden; no post-processing on mobile; fewer than 100k triangles for hero scenes; hero poster < 300 KB and shown first (LCP); lazy-load the canvas after first paint; hero video under 2.5 MB (720p, no audio, 6-10 s loop).
- **Scroll**: at most one pinned scene per page; no scroll hijacking of the whole page; keep native scrolling and keyboard access.
- **Audio**: never autoplay sound; opt-in toggle only.
- **Accessibility**: canvas `aria-hidden="true"` when decorative; provide controls to pause motion; keep contrast on text over moving backgrounds (shade gradient under text).
- **Disclosure**: you usually cannot see WebGL render in your environment; say so, and ask the user to test on desktop and a mid-range phone.

## 4. Cinematic design language
- Typography: condensed caps for titles (Bebas Neue, Anton), wide-tracked small labels (0.3-0.4em), subtitle-style captions, large numerals for chapters (I, II, III).
- Frame: letterbox bars (7-10vh) or 2.39:1 crops, vignette, grain at 6-8% opacity, restrained palette (amber, teal/orange, monochrome with one accent).
- Structure: cold open (hero loop + title card), chapters as full-screen scenes (one idea each), a climax (the product or place revealed), end card with a single CTA.
- Transitions: cross-dissolve, match-cut with `clip-path`, slow dolly (scale 1.0 -> 1.12 over 8-12 s), text reveals with masks.
- Footage: grade consistently (same LUT/CSS filter); no ungraded stock mixed with real footage; captions for muted playback.

## 5. 3D design language
- Stage: neutral studio backdrop or dark void, soft key light + rim light, contact shadow; one hero object; camera moves are slow and tied to scroll.
- Callouts: hotspots with short labels (spec, material, price), not paragraphs.
- Configurator: chips for colour/material/size update the model or render and the price; end with reserve / WhatsApp / quote handoff; never fake stock or price.
- Procedural objects (torus knot, icosahedron, noise-displaced sphere, particle fields) are acceptable for abstract brands; real products need real models or renders.

## 6. Snippets
### a) Three.js hero with scroll and pointer (no assets, cdnjs r128)
```html
<canvas id="gl" aria-hidden="true"></canvas>
<script src="https://cdnjs.cloudflare.com/ajax/libs/three.js/r128/three.min.js"></script>
<script>
(function(){
 var c=document.getElementById('gl'),reduce=matchMedia('(prefers-reduced-motion: reduce)').matches,ok=false;
 try{var t=document.createElement('canvas');ok=!!(window.WebGLRenderingContext&&(t.getContext('webgl')||t.getContext('experimental-webgl')))}catch(e){}
 if(!ok||!window.THREE){document.body.classList.add('no-webgl');return}
 var r=new THREE.WebGLRenderer({canvas:c,antialias:true,alpha:true});r.setPixelRatio(Math.min(devicePixelRatio,1.75));
 var s=new THREE.Scene(),cam=new THREE.PerspectiveCamera(40,1,.1,100);cam.position.set(0,0,6);
 s.add(new THREE.AmbientLight(0xffffff,.5));var d=new THREE.DirectionalLight(0xffffff,1.1);d.position.set(3,4,5);s.add(d);
 var m=new THREE.Mesh(new THREE.TorusKnotGeometry(1.2,.38,220,32),new THREE.MeshStandardMaterial({color:0x7c5cff,metalness:.7,roughness:.25}));s.add(m);
 function size(){var w=c.clientWidth,h=c.clientHeight;r.setSize(w,h,false);cam.aspect=w/h;cam.updateProjectionMatrix()}size();addEventListener('resize',size);
 var p=0,vis=true,mx=0,my=0;new IntersectionObserver(function(e){vis=e[0].isIntersecting}).observe(c);
 addEventListener('scroll',function(){p=Math.min(1,scrollY/innerHeight)},{passive:true});
 addEventListener('pointermove',function(e){mx=e.clientX/innerWidth-.5;my=e.clientY/innerHeight-.5});
 (function loop(t){requestAnimationFrame(loop);if(!vis)return;m.rotation.y=reduce?.6:t*.0003+p*3+mx*.6;m.rotation.x=.3+p*1.5+my*.4;cam.position.z=6-p*1.5;r.render(s,cam)})(0);
})();
</script>
```
CSS: `#gl{position:fixed;inset:0;width:100%;height:100%}` and `.no-webgl #gl{background:radial-gradient(...)}`.

### b) Fragment-shader background (raw WebGL, no library)
```js
var gl=c.getContext('webgl');
var vs='attribute vec2 p;void main(){gl_Position=vec4(p,0.,1.);}';
var fs='precision mediump float;uniform vec2 r;uniform float t;void main(){vec2 u=gl_FragCoord.xy/r;float v=sin(u.x*6.+t)+sin(u.y*5.-t*.8)+sin((u.x+u.y)*4.+t*.5);vec3 col=.5+.5*cos(vec3(0.,2.,4.)+v+t*.3);gl_FragColor=vec4(mix(vec3(.05,.04,.1),col,.55),1.);}';
function sh(type,src){var s=gl.createShader(type);gl.shaderSource(s,src);gl.compileShader(s);return s}
var pr=gl.createProgram();gl.attachShader(pr,sh(gl.VERTEX_SHADER,vs));gl.attachShader(pr,sh(gl.FRAGMENT_SHADER,fs));gl.linkProgram(pr);gl.useProgram(pr);
var b=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,b);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array([-1,-1,3,-1,-1,3]),gl.STATIC_DRAW);
var l=gl.getAttribLocation(pr,'p');gl.enableVertexAttribArray(l);gl.vertexAttribPointer(l,2,gl.FLOAT,false,0,0);
var ur=gl.getUniformLocation(pr,'r'),ut=gl.getUniformLocation(pr,'t');
function frame(ms){c.width=c.clientWidth*.75|0;c.height=c.clientHeight*.75|0;gl.viewport(0,0,c.width,c.height);gl.uniform2f(ur,c.width,c.height);gl.uniform1f(ut,ms*.001);gl.drawArrays(gl.TRIANGLES,0,3);requestAnimationFrame(frame)}requestAnimationFrame(frame);
```
### c) Scroll-scrubbed video
Encode all-intra so every frame is seekable: `ffmpeg -i in.mp4 -an -vf scale=1280:-2 -c:v libx264 -g 1 -crf 27 -movflags +faststart scrub.mp4`.
```js
var v=document.querySelector('video.scrub'),wrap=document.querySelector('.scrub-wrap'); v.pause();
addEventListener('scroll',function(){var r=wrap.getBoundingClientRect(),p=Math.min(1,Math.max(0,-r.top/(r.height-innerHeight)));if(v.duration)v.currentTime=p*v.duration},{passive:true});
```
(wrap = tall container, e.g. 300svh, with a sticky 100svh child holding the video.)
### d) Image sequence on canvas
```js
var N=90,imgs=[],cv=document.getElementById('seq'),x=cv.getContext('2d');
for(var i=1;i<=N;i++){var im=new Image();im.src='frames/'+String(i).padStart(4,'0')+'.webp';imgs.push(im)}
function draw(p){var im=imgs[Math.min(N-1,Math.floor(p*N))];if(im.complete&&im.naturalWidth){cv.width=im.naturalWidth;cv.height=im.naturalHeight;x.drawImage(im,0,0)}}
```
Preload progressively, show the first frame as poster, 1280 px wide webp at q70 (~40-60 KB each).
### e) GSAP ScrollTrigger pinned scene
```html
<script src="https://cdnjs.cloudflare.com/ajax/libs/gsap/3.12.5/gsap.min.js"></script>
<script src="https://cdnjs.cloudflare.com/ajax/libs/gsap/3.12.5/ScrollTrigger.min.js"></script>
<script>gsap.registerPlugin(ScrollTrigger);
gsap.timeline({scrollTrigger:{trigger:'.scene',start:'top top',end:'+=300%',scrub:true,pin:true}}).to('.layer-a',{scale:1.4,opacity:0}).from('.layer-b',{yPercent:30,opacity:0},'<');</script>
```
Pin the scene wrapper, not the body; keep `overflow-x:clip` (never hidden) on html and body.
### f) Depth layers with perspective
```css
.depth{perspective:1000px;transform-style:preserve-3d}
.depth .l1{transform:translateZ(-200px) scale(1.25)}.depth .l2{transform:translateZ(0)}.depth .l3{transform:translateZ(120px) scale(.9)}
```
```js
addEventListener('pointermove',function(e){d.style.transform='rotateY('+((e.clientX/innerWidth-.5)*8)+'deg) rotateX('+(-(e.clientY/innerHeight-.5)*6)+'deg)'});
```
### g) Letterbox, grain, vignette
```css
.cine::before,.cine::after{content:"";position:fixed;left:0;right:0;height:7vh;background:#000;z-index:20}.cine::before{top:0}.cine::after{bottom:0}
.vig{position:fixed;inset:0;pointer-events:none;box-shadow:inset 0 0 22vmin rgba(0,0,0,.75)}
.grain{position:fixed;inset:0;pointer-events:none;opacity:.07;background-image:url("data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='160' height='160'><filter id='n'><feTurbulence type='fractalNoise' baseFrequency='.9' numOctaves='2'/></filter><rect width='100%' height='100%' filter='url(%23n)'/></svg>")}
```

## 7. Mode specifics
- **Prototype (single HTML / Artifact)**: scripts only from cdnjs/jsdelivr (pin exact versions at least two weeks old; Three r128 and GSAP 3.12.5 on cdnjs are known good); no remote models, videos or textures; embed small assets as data URIs; keep the page < 16 MB; keep an eye on mobile memory; run `lint_prototype.py` (checks reduced-motion, fallback, off-screen pause, script hosts).
- **Production**: React Three Fiber + drei (React) or Three.js modules; optimise GLB with gltf-transform (Draco or Meshopt, textures to webp/KTX2, < 3 MB for heroes); lazy-load the canvas via dynamic import; SSR-safe; preload poster and fonts; Lighthouse and WebPageTest budgets; analytics for load and FPS on real devices; test with Playwright using software GL flags when needed.
- **Existing project**: add 3D/video as an enhancement layer; never remove the original content path.

## 8. Where not to use it
Government and health flows, banking journeys, accessibility-critical forms, and audiences with expensive or slow data unless a lite mode and fallbacks exist. In those cases keep cinematic feeling through photography, typography and pacing only.
