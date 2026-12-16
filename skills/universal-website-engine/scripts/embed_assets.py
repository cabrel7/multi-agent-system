#!/usr/bin/env python3
"""Prototype mode only: embed photos (and short videos) into a single-file HTML as data URIs.
Place the markers /*IMGS*/[] and /*VIDS*/[] where the JS array should go (a `var K={key:0,...}` map is optional).

Usage:
  python build.py --template ../assets/reference-site.html --keys          # list image slots
  python build.py --template T.html --images a.jpg b.jpg ... --out site.html [--videos v1.mp4 ...]

Images are assigned in order to the keys of `var K={...}` in the template
(first image -> first key, etc.). Fewer images than keys: remaining keys repeat from the start.
"""
import argparse, base64, io, json, os, re, shutil, subprocess, sys

def keys_of(html):
    m = re.search(r"var K=\{([^}]*)\}", html)
    if not m:
        return []
    return [p.split(":")[0] for p in m.group(1).split(",")]

def enc_image(path, max_px, quality, upscale_to):
    from PIL import Image, ImageOps
    im = ImageOps.exif_transpose(Image.open(path)).convert("RGB")
    w, h = im.size
    note = ""
    if w < 1000:
        note = "LOW-RES (%dpx wide): will look soft when full-bleed" % w
    if w < upscale_to:
        im = im.resize((upscale_to, round(h * upscale_to / w)), Image.LANCZOS)
    im.thumbnail((max_px, max_px))
    buf = io.BytesIO()
    im.save(buf, "JPEG", quality=quality, optimize=True, progressive=True)
    return "data:image/jpeg;base64," + base64.b64encode(buf.getvalue()).decode(), len(buf.getvalue()), note

def enc_video(path):
    with open(path, "rb") as f:
        raw = f.read()
    return "data:video/mp4;base64," + base64.b64encode(raw).decode(), len(raw)

def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--template", required=True)
    ap.add_argument("--images", nargs="*", default=[])
    ap.add_argument("--videos", nargs="*", default=[])
    ap.add_argument("--out")
    ap.add_argument("--keys", action="store_true", help="print the image slots and exit")
    ap.add_argument("--max-px", type=int, default=1600)
    ap.add_argument("--quality", type=int, default=80)
    ap.add_argument("--upscale-to", type=int, default=1400)
    a = ap.parse_args()
    html = open(a.template, encoding="utf-8").read()
    ks = keys_of(html)
    if a.keys:
        for i, k in enumerate(ks):
            print(i, k)
        return
    if not a.images or not a.out:
        sys.exit("--images and --out are required (or use --keys)")
    if "/*IMGS*/[]" not in html:
        sys.exit("Template has no /*IMGS*/[] marker (already built?).")
    imgs, total = [], 0
    for i, p in enumerate(a.images):
        d, n, note = enc_image(p, a.max_px, a.quality, a.upscale_to)
        imgs.append(d); total += n
        print("%-6s %-28s %5d KB %s" % ((ks[i] if i < len(ks) else "(extra)") if ks else "#%d" % i, os.path.basename(p)[:28], n // 1024, note))
    if ks and len(imgs) < len(ks):
        print("WARNING: %d images for %d slots; slots %s have no photo of their own." % (len(imgs), len(ks), ks[len(imgs):]))
        imgs += [imgs[i % len(imgs)] for i in range(len(ks) - len(imgs))]
    vids = []
    for p in a.videos:
        d, n = enc_video(p)
        vids.append(d); total += n
        print("video  %-28s %5d KB %s" % (os.path.basename(p)[:28], n // 1024, "TOO HEAVY: re-encode (ffmpeg -i in.mp4 -an -vf scale=-2:720 -c:v libx264 -crf 28 -t 10 out.mp4)" if n > 2_500_000 else ""))
    html = html.replace("/*IMGS*/[]", json.dumps(imgs), 1).replace("/*VIDS*/[]", json.dumps(vids), 1)
    open(a.out, "w", encoding="utf-8").write(html)
    mb = os.path.getsize(a.out) / 1048576
    print("output %.1f MB (limit 16 MB)" % mb)
    if mb > 15:
        print("ERROR: too large for a published page; reduce images or videos.")
    node = shutil.which("node")
    if node:
        scripts = re.findall(r"<script>(.*?)</script>", html, re.S)
        open("/tmp/_site.js", "w", encoding="utf-8").write(scripts[-1])
        r = subprocess.run([node, "--check", "/tmp/_site.js"], capture_output=True, text=True)
        print("node --check:", "OK" if r.returncode == 0 else r.stderr[:400])

if __name__ == "__main__":
    main()
