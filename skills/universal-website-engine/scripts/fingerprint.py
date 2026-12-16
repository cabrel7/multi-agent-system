#!/usr/bin/env python3
"""Design fingerprint and anti-repetition check.
  python fingerprint.py site.html > site.fp.json
  python fingerprint.py site.html --compare old1.fp.json old2.fp.json
Similarity above ~60% with a recent project means: change at least three axes (palette family, type class,
hero composition, nav pattern, section order, radius, dark/light) before delivering."""
import argparse, colorsys, difflib, json, re, statistics, sys
from collections import Counter

GENERIC = {"inherit", "sans-serif", "serif", "monospace", "system-ui", "ui-sans-serif", "ui-monospace", "georgia", "arial", "helvetica", "times new roman", "segoe ui", "menlo"}
ROLES = ["hero", "nav", "about", "feature", "service", "pricing", "tarif", "faq", "contact", "gallery", "mosaic", "testimonial", "avis", "cta", "planning", "schedule", "team", "coach", "footer", "story", "stats", "logos", "menu", "event", "agenda", "product", "catalog", "form", "split", "grid", "dashboard", "sidebar"]

def hexn(h):
    h = h.lstrip("#").lower()
    return "#" + "".join(c * 2 for c in h) if len(h) == 3 else "#" + h[:6]

def lum(h):
    r, g, b = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return .2126 * r + .7152 * g + .0722 * b

def fp(src):
    css = " ".join(re.findall(r"<style[^>]*>(.*?)</style>", src, re.S))
    fonts = Counter()
    for m in re.finditer(r"font-family\s*:\s*([^;}]+)", css):
        f = m.group(1).split(",")[0].strip().strip("'\"").lower()
        if f and f not in GENERIC and not f.startswith("var("): fonts[f] += 1
    for m in re.finditer(r"family=([A-Za-z0-9+]+)", src): fonts[m.group(1).replace("+", " ").lower()] += 1
    cols = Counter(hexn(c) for c in re.findall(r"#[0-9a-fA-F]{6}\b|#[0-9a-fA-F]{3}\b", css))
    rad = [int(x) for x in re.findall(r"border-radius\s*:\s*(\d+)px", css)]
    body = re.sub(r"<script.*?</script>|<style.*?</style>", "", src, flags=re.S)
    seq = []
    for m in re.finditer(r"<(section|header|footer|nav|aside)\b([^>]*)>", body):
        tag, attrs = m.group(1), m.group(2).lower()
        role = next((r for r in ROLES if r in attrs), tag)
        seq.append(role)
    first = re.search(r"<section\b[^>]*>(.*?)</section>", body, re.S)
    h = first.group(1).lower() if first else ""
    hero = "media" if ("<video" in h or "<img" in h or "background-image" in h or "bgc" in h) else ("split" if re.search(r"split|grid|col", h[:400]) else "typographic")
    nav = "mega" if "mega" in src else "sidebar" if "sidebar" in src else "burger" if re.search(r"burger|menu</button>|id=\"mb\"", src) else "bar"
    top = [c for c, _ in cols.most_common(8)]
    bgs = re.findall(r"(?:body|html)\s*\{[^}]*background(?:-color)?\s*:\s*(#[0-9a-fA-F]{3,6})", css)
    ref = hexn(bgs[0]) if bgs else (top[0] if top else "#ffffff")
    return {"fonts": [f for f, _ in fonts.most_common(4)], "palette": top[:6], "radius_median": statistics.median(rad) if rad else 0,
            "sections": seq[:24], "hero": hero, "nav": nav, "dark": lum(ref) < .35}

def dist(a, b):
    return sum((int(a[i:i + 2], 16) - int(b[i:i + 2], 16)) ** 2 for i in (1, 3, 5)) ** .5 / 441

def compare(a, b):
    fj = len(set(a["fonts"]) & set(b["fonts"])) / max(1, len(set(a["fonts"]) | set(b["fonts"])))
    pj = 0.0
    if a["palette"] and b["palette"]:
        pj = sum(1 - min(dist(c, d) for d in b["palette"]) for c in a["palette"][:4]) / len(a["palette"][:4])
        pj = max(0.0, (pj - .6) / .4)
    sq = difflib.SequenceMatcher(None, a["sections"], b["sections"]).ratio()
    ra = abs(a["radius_median"] - b["radius_median"]) < 4
    parts = {"fonts": fj, "palette": pj, "sections": sq, "radius": 1.0 if ra else 0.0, "dark/light": 1.0 if a["dark"] == b["dark"] else 0.0,
             "hero": 1.0 if a["hero"] == b["hero"] else 0.0, "nav": 1.0 if a["nav"] == b["nav"] else 0.0}
    w = {"fonts": .2, "palette": .2, "sections": .25, "radius": .05, "dark/light": .1, "hero": .1, "nav": .1}
    return round(100 * sum(parts[k] * w[k] for k in parts)), {k: round(v, 2) for k, v in parts.items()}

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("html")
    ap.add_argument("--compare", nargs="*", default=[])
    a = ap.parse_args()
    me = fp(open(a.html, encoding="utf-8").read())
    if not a.compare:
        print(json.dumps(me, indent=1)); return
    worst = 0
    for p in a.compare:
        s, parts = compare(me, json.load(open(p, encoding="utf-8")))
        worst = max(worst, s)
        same = [k for k, v in parts.items() if v >= .8]
        print("%s: %d%% similar. Shared: %s" % (p, s, ", ".join(same) or "nothing notable"))
    if worst >= 60:
        print("TOO SIMILAR: change at least three axes (palette family, type class, hero, nav, section order, radius, light/dark).")
        sys.exit(1)

if __name__ == "__main__":
    main()
