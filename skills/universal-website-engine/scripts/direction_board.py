#!/usr/bin/env python3
"""Render a visual board comparing art directions (palette, type, shape, mini hero) as one HTML file.
  python direction_board.py --ids swiss-institutional,dark-tech --out board.html
  python direction_board.py --all --out board.html
Publish or open the file so the user can SEE the directions before choosing."""
import argparse, html, json, os

LIB = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "design-library", "directions.json")
SINGLE = {"Archivo Black", "Anton", "Italiana", "Bebas Neue", "Instrument Serif"}
DENS = {"compact": "10px", "dense": "12px", "comfortable": "20px", "medium": "20px", "airy": "34px", "variable": "26px"}

def fonts_link(ds):
    fams = set()
    for d in ds:
        for k in ("display", "body", "mono"):
            f = d["type"].get(k)
            if f: fams.add(f)
    parts = []
    for f in sorted(fams):
        q = f.replace(" ", "+")
        parts.append("family=%s%s" % (q, "" if f in SINGLE else ":wght@400;700"))
    return "https://fonts.googleapis.com/css2?%s&display=swap" % "&".join(parts)

def card(d):
    p, t, s, l = d["palette"], d["type"], d["shape"], d["layout"]
    case = {"upper": "uppercase", "sentence": "none"}.get(t["case"], "none")
    w = 400 if t["display"] in SINGLE else t["display_weight"]
    style = ("--bg:%s;--su:%s;--tx:%s;--mu:%s;--ac:%s;--a2:%s;--fd:'%s';--fb:'%s';--r:%spx;--bd:%s;--sh:%s;--tr:%s;--w:%s;--case:%s;--pad:%s"
             % (p["bg"], p["surface"], p["text"], p["muted"], p["accent"], p["accent2"], t["display"], t["body"], s["radius"],
                s["border"] if s["border"] != "none" else "0 solid transparent", s["shadow"], t["tracking"], w, case, DENS.get(l["density"], "20px")))
    sw = "".join('<i style="background:%s" title="%s"></i>' % (p[k], k) for k in ("bg", "surface", "text", "muted", "accent", "accent2"))
    e = html.escape
    return """<article class="c"><div class="m" style="%s">
<div class="nv"><b>Brand</b><span>Products</span><span>About</span><span>Contact</span><u>Get started</u></div>
<h3>%s</h3><p>Body copy in %s. A calm paragraph that shows reading rhythm, contrast and line length.</p>
<div class="bt"><a class="b1">Primary action</a><a class="b2">Secondary</a></div>
<div class="cs"><div class="cd"><b>Card title</b><span>Supporting text for the card.</span></div><div class="cd"><b>12 480</b><span>Numeric style</span></div></div></div>
<div class="mt"><h4>%s</h4><div class="sw">%s</div>
<p><b>Mood</b> %s</p><p><b>Type</b> %s / %s</p><p><b>Hero</b> %s</p><p><b>Nav</b> %s</p><p><b>Imagery</b> %s</p><p><b>Motion</b> %s: %s</p><p><b>Avoid</b> %s</p><p class="id">%s</p></div></article>""" % (
        e(style, quote=True), e(d["hero"][0].split(" with ")[0].capitalize()), e(t["body"]), e(d["name"]), sw, e(", ".join(d["mood"])), e(t["display"]), e(t["body"]),
        e(d["hero"][0]), e(d["nav"][0]), e(d["imagery"]), e(d["motion"]["level"]), e(d["motion"]["signature"]), e(", ".join(d["avoid"])), e(d["id"]))

CSS = """*{box-sizing:border-box}body{margin:0;background:#16181d;color:#e9e9ee;font:15px/1.5 system-ui,sans-serif;padding:32px 5vw}
h1{font:600 28px system-ui;margin:0 0 6px}.sub{opacity:.65;margin:0 0 28px}.g{display:grid;grid-template-columns:repeat(auto-fill,minmax(340px,1fr));gap:28px}
.c{background:#20232a;border-radius:10px;overflow:hidden}.m{background:var(--bg);color:var(--tx);padding:var(--pad);font-family:var(--fb);min-height:330px}
.nv{display:flex;gap:14px;align-items:center;font-size:12px;color:var(--mu);margin-bottom:var(--pad)}.nv b{margin-right:auto;color:var(--tx);font-family:var(--fd);font-size:15px}.nv u{text-decoration:none;background:var(--ac);color:var(--bg);padding:6px 10px;border-radius:var(--r)}
.m h3{font:var(--w) 30px/1.05 var(--fd);letter-spacing:var(--tr);text-transform:var(--case);margin:0 0 10px}.m p{margin:0 0 14px;font-size:13px;color:var(--mu);max-width:34ch}
.bt{display:flex;gap:8px;margin-bottom:var(--pad)}.b1,.b2{padding:9px 14px;font-size:12px;border-radius:var(--r);border:var(--bd);cursor:default}.b1{background:var(--ac);color:var(--bg);border-color:var(--ac)}.b2{background:transparent;color:var(--tx)}
.cs{display:grid;grid-template-columns:1fr 1fr;gap:10px}.cd{background:var(--su);border:var(--bd);border-radius:var(--r);box-shadow:var(--sh);padding:12px;font-size:12px}.cd b{display:block;font-family:var(--fd);font-size:15px;margin-bottom:4px}.cd span{color:var(--mu)}
.mt{padding:16px 18px}.mt h4{margin:0 0 10px;font-size:16px}.sw{display:flex;gap:4px;margin-bottom:10px}.sw i{width:30px;height:20px;border-radius:3px;border:1px solid rgba(255,255,255,.2)}.mt p{margin:0 0 5px;font-size:12.5px;opacity:.85}.mt b{opacity:.6;margin-right:6px;font-weight:500}.id{opacity:.4!important;font-family:monospace}"""

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ids", default="")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--out", required=True)
    ap.add_argument("--title", default="Art direction board")
    a = ap.parse_args()
    D = json.load(open(LIB, encoding="utf-8"))
    if not a.all:
        ids = [i.strip() for i in a.ids.split(",") if i.strip()]
        by = {d["id"]: d for d in D}
        missing = [i for i in ids if i not in by]
        if missing: raise SystemExit("unknown ids: %s" % missing)
        D = [by[i] for i in ids]
    page = '<!doctype html><html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>%s</title><link rel="stylesheet" href="%s"><style>%s</style></head><body><h1>%s</h1><p class="sub">Same content, different identities. Palette, type, shape and density come from each direction.</p><div class="g">%s</div></body></html>' % (
        html.escape(a.title), fonts_link(D), CSS, html.escape(a.title), "".join(card(d) for d in D))
    open(a.out, "w", encoding="utf-8").write(page)
    print("wrote %s (%d directions)" % (a.out, len(D)))

if __name__ == "__main__":
    main()
