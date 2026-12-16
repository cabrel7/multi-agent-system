# Delivery modes

Choose the mode from the request; state it in the first message of a project. Never mix constraints.

| Mode | When | Output | Honesty label |
|---|---|---|---|
| Mockup | static screens, pitch visuals | images/HTML screens | "Mockup" |
| Prototype | interactive demo, client proposal | single-file HTML, simulated data | "Prototype: nothing here is saved or sent" |
| MVP | real features, limited scope | working app, basic hardening | "MVP: works for X, not hardened for Y" |
| Production | real users and data | tested, secured, deployable repo | list of tests, risks, runbook |

## 1. Prototype mode (Artifact / single HTML)
Use when the aim is to show a client or prospect an idea quickly. Constraints inherited from the published-Artifact environment (do not apply them to other modes):
- One self-contained HTML < 16 MB; images and short videos embedded as data URIs (`scripts/embed_assets.py`, ~1600 px JPEG q80); scripts only from cdnjs/jsdelivr/tailwind CDN; stylesheets only from Google Fonts; no remote images, no fetch to other sites; hash routing with plain `#name`.
- Publish with the Artifact tool and update the same URL; patching a file is not delivery.
- Run `scripts/lint_prototype.py`; read `lessons-learned.md` (sticky/overflow, IntersectionObserver + clip-path, grid min-width, specificity, router, hidden attribute).
- Interactive scroll effects live in the HTML page route; the Artifact Design type is for static visuals only.
- Placeholders are visible ("à confirmer"); sample data is labelled.
- `examples/ora-wellness/reference-site.html` shows one finished prototype in the dark-immersive direction. It is an example of the mechanics (router, mega menu, sliders, lightbox), not a starting point.

## 2. Production mode (full stack)
Inspect the environment first (existing repo? hosting? team skills? budget?). Choose the simplest architecture that meets the requirements.
- Selection heuristics: content sites with few interactions -> static/SSG (Astro, Next static, Eleventy) or plain HTML; SEO-sensitive marketing with CMS needs -> Next/Nuxt/Astro + headless CMS or Laravel; rich app with auth and data -> React/Vue/Svelte SPA or Next/Nuxt + API (Laravel, NestJS, Hono, Django/FastAPI); small team in PHP -> Laravel + Blade/Inertia; heavy forms/admin -> Laravel/Filament or Django admin; realtime -> WebSocket service (Laravel Reverb, Socket.IO) or managed (Pusher/Ably).
- Data: PostgreSQL by default; MySQL when the host/team requires; SQLite for prototypes and tiny sites; Redis for cache/queues when needed. Model entities, relations, constraints and indexes before coding; migrations only.
- Security basics: validate on the server, parameterised queries/ORM, hashed passwords (argon2/bcrypt), session or token strategy chosen explicitly, CSRF/CORS, rate limiting on auth, role-based permissions tested, secrets in env, dependency audit, logs without personal data, backups.
- Payments and local channels: for Cameroon/CEMAC use mobile-money aggregators (K-PAY example in the user's own ecosystem, Flutterwave, CinetPay, Campay...) via their documented APIs; webhooks verified; never mark a payment as paid from the client side.
- Structure: separate UI, domain logic, data access; env-based config; README with setup, scripts, env vars, deployment; ADRs for important choices (`templates/` pattern).
- Do not simulate a feature and present it as working. If an integration needs credentials, build against an interface, stub it, and list it in the report.
- Deployment: Docker or a documented VPS recipe (Nginx, process manager, SSL, backups), CI running lint/tests/build.

## 3. Existing project mode
1. Read README/CLAUDE.md/AGENTS.md; run `python scripts/detect_stack.py <dir>`.
2. Audit before changing: routes/pages, components, styling approach, tests, build, known bugs, performance, accessibility, security smells. Write a short audit.
3. Preserve the stack and conventions unless migration is justified and approved. Work in small commits/branches; never overwrite files without approval; never touch production data.
4. Redesign: map existing content and features to the new Design DNA, keep URLs and SEO (redirects), migrate component by component, keep behaviour covered by tests.
5. Report what changed, what was verified, what is left.

## Definitions of done by mode
Prototype: lint clean, published, placeholders listed, unseen animations disclosed. MVP/Production: build passes, tests pass, visual QA at three widths, accessibility and security checks run, report lists simulated vs real.
