# Quality engine

Make quality verifiable. Do not claim "responsive" because media queries exist.

| Domain | Check | Tool |
|---|---|---|
| Visual / responsive | screenshots at 390, 768, 1440; no horizontal overflow, empty or overlapping sections, clipped text | `scripts/visual_qa.py` (Playwright) then LOOK at the images |
| Diversity | fingerprint similarity < 60% with the last projects | `scripts/fingerprint.py` |
| Prototype pitfalls | sticky/overflow, observers, grids, router, remote assets, JS syntax | `scripts/lint_prototype.py` |
| Functional | navigation, forms, filters, cart/checkout, auth flows, error paths | Playwright tests (apps) or manual walkthrough list |
| Accessibility | keyboard path, focus visible, landmarks, labels, contrast, reduced motion | axe-core / Lighthouse when available, plus manual keyboard pass |
| Performance | image sizes and formats, font loading, JS weight, LCP/CLS/INP | Lighthouse; budget: hero image < 300 KB, no layout shift from fonts/images |
| SEO | title/meta per page, headings order, canonical, sitemap, structured data where relevant, indexable routes | Lighthouse + manual |
| Security | auth, permissions, input validation, dependencies, headers | stack tools (npm audit, composer audit, static analysers) + review |
| Backend/data | API contract, validation, migrations, constraints, error codes | API tests, migration dry run |
| Production | build, env config, logs, health check, backup/restore | CI + runbook |

## Visual QA loop
1. Start the site or open the file. 2. `python scripts/visual_qa.py <url|file> --out qa/`. 3. Open the screenshots; compare with the DNA card (palette, type, density, composition). 4. Fix, re-run. 5. Attach before/after notes to the report. If Playwright is unavailable, say "visual QA not run" and list what the user should check.

## State coverage (per important feature)
initial, loading, success, error, empty, disabled, permission denied, offline (when relevant). A screen is not done when only the happy path is pretty.

## Report format (`templates/delivery-report.md`)
Works / Tested (how) / Simulated / Needs credentials or services / Known risks / Not done / Next steps. Never announce a complete delivery while critical features are fictional.
