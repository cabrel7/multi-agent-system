#!/usr/bin/env python3
"""Visual QA with Playwright: screenshots at 390/768/1440 plus overflow and empty-section checks.
  python visual_qa.py http://localhost:3000/ [more urls or file paths] --out qa/
Needs: pip install playwright && playwright install chromium. If unavailable, say so in the report; do not claim responsive QA."""
import argparse, os, sys
try:
    from playwright.sync_api import sync_playwright
except Exception:
    sys.exit("Playwright is not installed. Install it, or state plainly that visual QA was not run.")
CHECK = """() => { const vw = innerWidth, out = [];
 if (document.documentElement.scrollWidth > vw + 1) out.push('horizontal overflow: scrollWidth ' + document.documentElement.scrollWidth + ' > ' + vw);
 for (const e of document.querySelectorAll('body *')) { const r = e.getBoundingClientRect(); if (r.width > vw + 2 && getComputedStyle(e).position !== 'fixed' && r.right > vw + 2 && r.width < 5000) { out.push('wider than viewport: ' + e.tagName + '.' + (e.className||'').toString().slice(0,40)); if (out.length > 8) break; } }
 for (const i of document.images) if (!i.alt && !i.getAttribute('role')) { out.push('image without alt: ' + (i.currentSrc||'').slice(0,60)); break; }
 for (const s of document.querySelectorAll('section')) { const r = s.getBoundingClientRect(); if (r.height > 600 && !s.innerText.trim() && !s.querySelector('img,video,canvas,svg,picture')) out.push('empty tall section: ' + (s.id||s.className)); }
 return out; }"""
def main():
    ap = argparse.ArgumentParser(); ap.add_argument("targets", nargs="+"); ap.add_argument("--out", default="qa"); a = ap.parse_args()
    os.makedirs(a.out, exist_ok=True); problems = 0
    with sync_playwright() as p:
        b = p.chromium.launch()
        for t in a.targets:
            url = t if "://" in t else "file://" + os.path.abspath(t)
            for w, h in ((390, 844), (768, 1024), (1440, 900)):
                pg = b.new_page(viewport={"width": w, "height": h}); errs = []
                pg.on("console", lambda m: errs.append(m.text) if m.type == "error" else None)
                pg.goto(url); pg.wait_for_timeout(800)
                name = os.path.join(a.out, "%s_%d.png" % (("page" if len(a.targets) == 1 else str(abs(hash(t)) % 9999)), w))
                pg.screenshot(path=name, full_page=True)
                issues = pg.evaluate(CHECK) + ["console error: " + e[:100] for e in errs[:3]]
                print("%s @%d -> %s" % (t, w, name))
                for i in issues: print("   !", i); problems += 1
                pg.close()
        b.close()
    print("%d problem(s) found. Review the screenshots yourself: automated checks do not judge design quality." % problems)
if __name__ == "__main__":
    main()
