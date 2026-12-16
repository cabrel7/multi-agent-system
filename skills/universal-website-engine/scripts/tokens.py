#!/usr/bin/env python3
"""Generate design tokens (CSS variables) from a direction, with optional overrides.
  python tokens.py --direction swiss-institutional --set accent=#005eb8 --set display="Instrument Sans" > tokens.css
  python tokens.py --direction dark-tech --html     # also print the Google Fonts <link>
Keys for --set: bg surface text muted accent accent2 display body mono radius border shadow density"""
import argparse, json, os, sys
LIB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "design-library", "directions.json")
SINGLE = {"Archivo Black", "Anton", "Italiana", "Bebas Neue", "Instrument Serif"}
SPACE = {"compact": 6, "dense": 5, "comfortable": 8, "medium": 8, "airy": 12, "variable": 9}
RATIO = {"serif": 1.333, "display": 1.5, "grotesk": 1.25, "geometric": 1.25, "humanist": 1.2, "rounded": 1.25, "mono": 1.2}
FALL = {"serif": "Georgia, 'Times New Roman', serif", "mono": "ui-monospace, Menlo, monospace"}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--direction", required=True)
    ap.add_argument("--set", action="append", default=[])
    ap.add_argument("--html", action="store_true")
    a = ap.parse_args()
    d = {x["id"]: x for x in json.load(open(LIB, encoding="utf-8"))}.get(a.direction)
    if not d: sys.exit("unknown direction")
    ov = dict(s.split("=", 1) for s in a.set)
    p, t, s, l = d["palette"], d["type"], d["shape"], d["layout"]
    val = lambda k, dflt: ov.get(k, dflt)
    disp, body, mono = val("display", t["display"]), val("body", t["body"]), val("mono", t.get("mono") or "")
    fb = lambda f, c: "'%s', %s" % (f, FALL.get(c, "system-ui, sans-serif"))
    r = RATIO.get(t["class"], 1.25)
    steps = []
    for n in range(-1, 6):
        mn, mx = 1.0 * r ** (n * .75), 1.125 * r ** n
        steps.append("  --step-%s:clamp(%.3frem,%.3frem + %.2fvw,%.3frem);" % (n if n >= 0 else "m1", mn, mn * .8, (mx - mn) * 2.2 + .15 * n, mx))
    css = [":root{",
        "  --bg:%s;--surface:%s;--text:%s;--muted:%s;--accent:%s;--accent2:%s;" % tuple(val(k, p[k]) for k in ("bg", "surface", "text", "muted", "accent", "accent2")),
        "  --font-display:%s;--font-body:%s;%s" % (fb(disp, t["class"]), fb(body, "sans"), ("--font-mono:%s;" % fb(mono, "mono")) if mono else ""),
        "  --display-weight:%s;--tracking:%s;--text-case:%s;" % (t["display_weight"], t["tracking"], "uppercase" if t["case"] == "upper" else "none"),
        "  --radius:%spx;--border:%s;--shadow:%s;" % (val("radius", s["radius"]), val("border", s["border"]), val("shadow", s["shadow"])),
        "  --space:%spx;--ratio:%s;" % (SPACE.get(val("density", l["density"]), 8), r)] + steps + ["}"]
    print("\n".join(css))
    if a.html:
        q = "&".join("family=%s%s" % (f.replace(" ", "+"), "" if f in SINGLE else ":wght@400;700") for f in {disp, body, mono} if f)
        print('\n<link rel="stylesheet" href="https://fonts.googleapis.com/css2?%s&display=swap">' % q)

if __name__ == "__main__":
    main()
