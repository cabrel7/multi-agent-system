# Project archetypes

Classify first (a project can be hybrid: e.g. institutional + member portal + admin). For each archetype: users and goal, pages, key flows, components, critical states, trust signals, 3+ direction candidates that are really different, and what not to do. Choose only the pages the project needs.

## institutional (ministry, agency, foundation, standards body)
- Users/goal: citizens, partners, press; find information and official documents fast.
- Pages: home, about/mission, structure, services/programmes, news, documents/publications, events, contact, legal. Search is central.
- Flows: find a document, subscribe to updates, contact a department, download a report.
- Components: search, filters, document list with metadata, breadcrumbs, news cards, contact forms, accessibility statement.
- States: no search results, loading documents, form errors, language switch.
- Trust: official identity, dates, authorship, legal pages.
- Directions: swiss-institutional, academic-heritage, civic-accessible, corporate-trust. Avoid: dark immersive, experimental.

## civic-portal (public services, e-government)
- Users/goal: complete a task (apply, pay, track); low digital literacy must succeed.
- Pages: services index, service pages with steps, eligibility, forms, status tracking, help, account.
- Flows: multi-step forms with save/resume, document upload, payment, status lookup.
- Components: stepper, form patterns with inline help, summary/check-your-answers, status chips, notification banners.
- States: validation errors, session timeout, offline, partial save, permission denied.
- Directions: civic-accessible, swiss-institutional, warm-community. Plain language, WCAG AA minimum, no decoration.

## education (university, school, academy)
- Users: prospects, parents, students, staff. Goal: compare programmes, apply, find campus life.
- Pages: programmes (filter), admissions, fees, calendar, faculty, research/news, campus, student portal, contact.
- Flows: programme search, apply/enquire, book a visit, fee lookup.
- Components: programme cards with filters, intake calendar, staff profiles, testimonials (real), FAQ.
- Directions: academic-heritage, swiss-institutional, warm-community, light-product (EdTech).

## healthcare (clinic, hospital, pharmacy, telehealth)
- Users: patients and carers; reassurance and quick appointments.
- Pages: services/specialties, doctors, appointment, insurance/payment, patient info, emergency, location.
- Flows: book appointment, find a doctor, pre-visit forms, results portal.
- Trust: credentials, privacy notice, emergency numbers, opening hours.
- Directions: corporate-trust, civic-accessible, organic-natural, warm-community. Avoid: neon, playful stickers, invented testimonials.

## corporate / B2B (consultancy, industrial, logistics, professional services)
- Users: buyers and partners; credibility and lead generation.
- Pages: solutions, industries, case studies, about/leadership, insights, careers, contact/quote.
- Flows: request a quote/demo, download a whitepaper, filter case studies.
- Components: solution rows, logo wall (real), case-study cards, stats (real), lead form.
- Directions: corporate-trust, swiss-institutional, academic-heritage, dark-tech (tech B2B).

## fintech / banking / insurance
- Users: consumers or businesses; trust, clarity, conversion.
- Pages: products, pricing/rates, calculators, security, help centre, onboarding, regulation/legal.
- Flows: open account, get a quote, compare plans, KYC upload, transfer simulation.
- Components: calculators, comparison tables, rate cards, secure-form patterns, step progress, disclosures.
- States: verification pending, failed payment, limits reached, maintenance.
- Directions: corporate-trust, swiss-institutional, light-product, dark-tech, neo-futurist (crypto). Regulatory text is content, not decoration.

## saas (marketing site and product)
- Pages: home, product/features, use cases, pricing, integrations, customers, docs/resources, login/signup.
- Flows: start trial, book demo, pricing toggle, onboarding checklist.
- Components: UI frames, feature tabs, pricing cards, comparison, logos (real), changelog.
- Directions: light-product, dark-tech, neo-futurist, neo-brutalist, corporate-trust.

## dashboard / internal tool / ERP / CRM
- Use direction `data-dense` or light-product/dark-tech with `--surface app`.
- Screens: auth, onboarding, overview, list+detail, forms, settings, roles/permissions, notifications, billing, activity log, global search.
- Components: sidebar, command palette, tables (sort, filter, bulk actions, pagination, sticky header), charts, status chips, drawers, toasts, empty states.
- States per screen: loading skeleton, empty, error, no permission, offline, partial data.
- Do not add hero sections or marketing gloss.

## ecommerce-brand (single brand store)
- Pages: home, collection (PLP), product (PDP), cart/drawer, checkout, account, orders, story, contact.
- Flows: browse, filter, variant select, add to cart, checkout (guest), order tracking, returns.
- Components: product cards (hover swap), filters, size guide, reviews (real), shipping/returns info, payment badges, cart drawer.
- Local payments matter (mobile money, cash on delivery, WhatsApp order) in African markets.
- Directions: boutique-minimal, editorial-luxury, playful-commerce, organic-natural, neo-brutalist, dark-immersive.

## marketplace (multi-vendor, classifieds, bookings)
- Extra actors: sellers/hosts, admin. Pages: home with search, results, listing detail, seller profile, onboarding for sellers, messaging, dashboard, admin moderation.
- Flows: search -> filter -> compare -> contact/book; seller listing creation; dispute/report.
- Components: search-first header, result cards, map/list toggle, trust signals (verification, reviews), seller dashboard.
- Directions: playful-commerce, light-product, boutique-minimal (curated), corporate-trust (B2B), neo-brutalist (youth).

## hospitality-local (restaurant, hotel, fitness, spa, venue)
- Pages: offer pages, menu/rooms/classes, schedule/booking, team, gallery, events, pricing, FAQ, contact/map.
- Flows: reserve/book (WhatsApp or form), see schedule, find address/hours.
- Directions: editorial-luxury, dark-immersive, craft-heritage, organic-natural, neo-brutalist (bars). The ORA example lives here (dark-immersive).

## real-estate
- Pages: projects/listings, listing detail (gallery, plans, map link), financing, agents, news, contact.
- Components: filter bar, gallery with lightbox, floor plans, enquiry form, mortgage calculator (clearly an estimate).
- Directions: editorial-luxury, swiss-institutional, boutique-minimal, corporate-trust, dark-immersive.

## portfolio / studio / personal brand
- Pages: work index, case studies, about, services, contact. Directions: experimental-studio, neo-brutalist, editorial-luxury, boutique-minimal, dark-tech.
- The work is the content: real projects only; one strong signature interaction.

## media / blog / magazine
- Pages: front page, article, category, author, search, newsletter, archive. Components: article typography, reading progress, related, share, paywall states.
- Directions: academic-heritage, swiss-institutional, editorial-luxury, experimental-studio. Typography and reading comfort first.

## community / nonprofit / church / association
- Pages: mission, programmes, stories, events, get involved, donate, transparency, contact.
- Flows: donate (mobile money/card/bank), volunteer, register for an event.
- Directions: warm-community, organic-natural, civic-accessible, craft-heritage. Persistent primary action; real stories only.

## event / festival / conference
- Pages: programme, speakers/artists, tickets, venue/travel, sponsors, FAQ. Components: countdown, day tabs, lineup grid, ticket table.
- Directions: dark-immersive, experimental-studio, neo-futurist, playful-commerce, neo-brutalist.

## Hybrid projects
List each audience and surface (marketing, member portal, admin, API). Pick one direction family for brand surfaces and a compatible app direction (e.g. editorial marketing + data-dense admin) sharing tokens (logo, accent, type) but not density.

## product-showcase / launch (cinematic or 3D)
- Users/goal: understand and desire one product or experience; pre-order, book, or enquire.
- Pages: launch page (scenes), specs, configurator, gallery, where to buy/book, FAQ, press kit.
- Flows: configure -> price -> reserve/pre-order (or WhatsApp/quote handoff); watch the film -> enquire.
- Components: 3D/render stage, hotspots, spec table, scene chapters, sticky buy/reserve bar, lite-mode switch.
- States: model loading (poster), WebGL unavailable, low-bandwidth lite mode, reduced motion.
- Directions: 3d-product-showcase, cinematic-film, neo-futurist, shader-atmospheric, dark-immersive. Read `cinematic-3d.md` first.
- Candidates in other archetypes: automotive, resorts/lodges, spirits and luxury launches, gadgets/hardware, furniture and sneakers, architecture developments, entertainment/games, AI/aerospace, events.
