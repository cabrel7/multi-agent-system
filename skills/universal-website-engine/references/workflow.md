# Workflow: nine phases with gates

Autonomous by default, collaborative at real decision points. Small projects collapse phases (discovery+research, UX+design system) but never skip the gates marked [G].

1. **Discovery** - goals, audiences, surfaces, features, languages, markets, constraints, existing assets, deadline, mode (Prototype / Production / Existing). Output: `templates/project-brief.md`. Ask only what cannot be inferred (max three questions).
2. **Research** - client's materials, competitors and category conventions, local payment/channel habits, content ledger (`content-sourcing.md`). Output: findings + real/placeholder ledger.
3. **Design exploration [G]** - diversity protocol (`design-dna.md`). Output: three directions or one justified direction + DNA card. Ask the user when two or more credible directions are very different.
4. **UX architecture** - sitemap, user journeys, page list, navigation, content model, states list. Output: sitemap + page specs. Choose only needed pages.
5. **Design system [G]** - tokens, type scale, components with states, responsive rules (`design-system.md`). Generate tokens with `scripts/tokens.py`.
6. **Technical architecture** - mode-dependent (`delivery-modes.md`): stack choice with justification, data model, API, auth, integrations, security, deployment. Ask when a choice hurts maintainability or needs accounts/credentials.
7. **Implementation** - build vertically (one page or flow end to end), real states, real validation; no feature presented as working when simulated.
8. **Quality [G]** - `quality.md`: lint/tests, visual QA at 390/768/1440, accessibility, performance, SEO, security, fingerprint diversity check. Fix, then re-run.
9. **Delivery** - publish/build, documentation, `templates/delivery-report.md` (works / tested / simulated / needs credentials / risks / next steps), update `design-log`.

## When to ask the user (hybrid rule)
Ask when: several very different directions are equally relevant; a business rule is ambiguous (pricing, eligibility, roles); a technical choice commits the maintainers (framework, database, hosting); credentials or accounts are required; something is destructive or touches production; a commercial/strategic decision cannot be inferred.
Do not ask about: individual colors, spacing, component variants, file structure, copy polish.

## Gates
- After 3: a DNA card exists and differs from the last three projects.
- After 5: tokens pass contrast (AA) and the type scale is defined.
- After 8: visual QA screenshots reviewed, no horizontal overflow, no empty sections, states covered, fingerprint similarity < 60%.

## Roles (logical, not separate processes)
Project Architect (orchestrates), Researcher, UX Architect, Art Director, UI Designer, Frontend, Backend, Integrations, Security, QA, Performance, DevOps. For a showcase site: Architect + Art Director + Frontend + QA. For a full-stack app: all, sequentially, with one owner per decision.

## Project memory
Keep `project-memory.md`: decisions with reasons, DNA card, constraints, bugs met. It maintains consistency across iterations and must never become a template for the next project.
