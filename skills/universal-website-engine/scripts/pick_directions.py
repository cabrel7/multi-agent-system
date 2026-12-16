#!/usr/bin/env python3
"""Pick 3 visually DISTINCT art directions for a project.

  python pick_directions.py --archetype saas --keywords "technical,fast" --seed "Acme" \
      [--surface marketing|app|both] [--history design-log.json] [--wildcard] [--json]

--history: JSON list of earlier projects, each either a direction id or {"direction": "id"}.
Directions used recently are penalised so consecutive projects do not look alike.
The three picks are chosen to differ on several axes (dark/light, type class, radius, density, motion).
"""
import argparse, json, os, random, sys

LIB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "design-library", "directions.json")

def lum(h):
    h = h.lstrip("#"); r, g, b = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return .2126 * r + .7152 * g + .0722 * b

def axes(d):
    r = d["shape"]["radius"]
    return {"dark": lum(d["palette"]["bg"]) < .35, "type": d["type"]["class"],
            "radius": "sharp" if r < 4 else "soft" if r < 16 else "round",
            "density": d["layout"]["density"], "motion": d["motion"]["level"]}

def dist(a, b):
    return sum(1 for k in a if a[k] != b[k])

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--archetype", required=True)
    ap.add_argument("--keywords", default="")
    ap.add_argument("--seed", default="")
    ap.add_argument("--history")
    ap.add_argument("--surface", choices=["marketing", "app", "both"], default="marketing", help="marketing site, application UI, or both")
    ap.add_argument("--n", type=int, default=3)
    ap.add_argument("--allow-heavy", action="store_true", help="allow directions that need video, 3D or WebGL")
    ap.add_argument("--wildcard", action="store_true", help="replace the last pick by an unexpected direction")
    ap.add_argument("--json", action="store_true")
    a = ap.parse_args()
    D = json.load(open(LIB, encoding="utf-8"))
    hist = []
    if a.history and os.path.exists(a.history):
        for h in json.load(open(a.history, encoding="utf-8")):
            hist.append(h["direction"] if isinstance(h, dict) else h)
    recent = hist[-3:]; older = hist[-8:-3]
    rnd = random.Random(a.seed or "default")
    kws = [k.strip().lower() for k in a.keywords.split(",") if k.strip()]
    HEAVY_WORDS = {"3d", "cinematic", "webgl", "film", "video", "shader", "configurator", "immersive"}
    heavy_ok = a.allow_heavy or any(k in HEAVY_WORDS for k in kws)
    sc = {}
    for d in D:
        if a.surface == "marketing" and d.get("surface") == "app": continue
        if d.get("heavy") and not heavy_ok: continue
        s = 0.0
        if a.surface == "app" and d.get("surface") == "app": s += 3
        if a.archetype in d["families"]: s += 4
        if d["families"] and d["families"][0] == a.archetype: s += 2.5
        text = " ".join(d["mood"] + [d["best_for"]]).lower()
        s += sum(1.2 for k in kws if k in text)
        if d.get("heavy") and heavy_ok and any(k in HEAVY_WORDS for k in kws): s += 2.5
        if d["id"] in recent: s -= 6
        elif d["id"] in older: s -= 2
        s += rnd.random() * 1.5
        sc[d["id"]] = s
    byid = {d["id"]: d for d in D if d["id"] in sc}
    ax = {i: axes(byid[i]) for i in byid}
    fit = [i for i in sc if a.archetype in byid[i]["families"]]
    picks = []
    while len(picks) < min(a.n, len(sc)):
        left_fit = [i for i in fit if i not in picks]
        pool = left_fit or [i for i in sc if i not in picks]
        best, bs = None, -1e9
        for i in pool:
            md = min([dist(ax[i], ax[p]) for p in picks] or [0])
            s = sc[i] + 1.8 * md - (4 if picks and md < 3 else 0)
            if s > bs: best, bs = i, s
        picks.append(best)
    if a.wildcard and a.n > 1:
        pool = [i for i in sc if i not in picks and a.archetype not in byid[i]["families"] and i not in recent]
        if pool:
            picks[-1] = max(pool, key=lambda i: min(dist(ax[i], ax[p]) for p in picks[:-1]) + rnd.random())
    out = []
    for n, i in enumerate(picks):
        d = byid[i]
        others = [p for p in picks if p != i]
        diff = sorted({k for o in others for k in ax[i] if ax[i][k] != ax[o][k]})
        out.append({"id": i, "name": d["name"], "wildcard": bool(a.wildcard and n == len(picks) - 1),
                    "fits_archetype": a.archetype in d["families"], "differs_on": diff})
    if a.json:
        print(json.dumps(out, indent=1)); return
    print("# Direction candidates for archetype '%s'\n" % a.archetype)
    for n, o in enumerate(out):
        d = byid[o["id"]]
        print("## %s. %s  (%s)%s" % ("ABC"[n], d["name"], d["id"], "  [WILDCARD]" if o["wildcard"] else ""))
        print("- Mood: %s" % ", ".join(d["mood"]))
        print("- Palette: bg %s, text %s, accent %s, accent2 %s (derive from the client's brand when it exists)" % (d["palette"]["bg"], d["palette"]["text"], d["palette"]["accent"], d["palette"]["accent2"]))
        print("- Type: %s / %s (%s)" % (d["type"]["display"], d["type"]["body"], d["type"]["class"]))
        print("- Shape: radius %spx, %s" % (d["shape"]["radius"], d["shape"]["border"]))
        print("- Layout: %s; density %s" % (d["layout"]["grid"], d["layout"]["density"]))
        print("- Hero options: %s" % " | ".join(d["hero"]))
        print("- Nav options: %s" % " | ".join(d["nav"]))
        print("- Imagery: %s" % d["imagery"])
        print("- Motion: %s - %s" % (d["motion"]["level"], d["motion"]["signature"]))
        print("- Avoid: %s" % ", ".join(d["avoid"]))
        if d.get("heavy"): print("- Needs: %s (see references/cinematic-3d.md: budgets, fallbacks, lite mode)" % ", ".join(d.get("needs", [])))
        print("- Differs from at least one other pick on: %s\n" % (", ".join(o["differs_on"]) or "nothing (check!)"))
    print("Next: python direction_board.py --ids %s --out board.html" % ",".join(picks))

if __name__ == "__main__":
    main()
