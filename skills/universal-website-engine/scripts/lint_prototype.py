#!/usr/bin/env python3
"""Static checks for the pitfalls that broke earlier versions of the site.
Usage: python lint.py site.html
Exit code 1 if an ERROR is found."""
import os, re, shutil, subprocess, sys

def main(path):
    s = open(path, encoding="utf-8").read()
    E, W = [], []
    mb = os.path.getsize(path) / 1048576
    if mb > 16: E.append("file is %.1f MB; published pages are limited to 16 MB" % mb)
    if "/*IMGS*/[]" in s: W.append("no images injected yet (/*IMGS*/ marker still present)")
    # sticky broken by overflow on html/body
    if "position:sticky" in s.replace(" ", ""):
        for sel in ("html", "body"):
            for m in re.finditer(sel + r"\s*\{([^}]*)\}", s):
                if re.search(r"overflow(-x|-y)?:\s*(hidden|auto|scroll)", m.group(1)):
                    E.append("`%s` has overflow hidden/auto/scroll: it breaks position:sticky (use overflow-x:clip)" % sel)
    # clip-path on the element observed for reveal
    if re.search(r"\.it\s*\{[^}]*clip-path", s):
        E.append("clip-path on the observed `.it` element: IntersectionObserver may never fire on desktop Chrome; clip a child instead")
    # fixed nav inside a header that has backdrop-filter or transform
    if re.search(r"nav\s*\{[^}]*position:\s*fixed", s) and re.search(r"header[^{]*\{[^}]*(backdrop-filter|transform|translate:)", s):
        W.append("header uses backdrop-filter/transform while a fixed nav lives inside it (containing-block trap); remove it on mobile and hide the header with `top`")
    if re.search(r"<[a-z][^>]*\shidden[\s>=/]", s) and "[hidden]{display:none!important}" not in s.replace(" ", ""):
        W.append("`hidden` attribute used but no `[hidden]{display:none!important}` rule (display classes override it)")
    if "grid-template-columns" in s and "min-width:0" not in s.replace(" ", ""):
        W.append("grid layouts without `min-width:0` on children: overflow containers inside grid items cause horizontal scroll on mobile")
    if "viewport-fit=cover" not in s: W.append("missing viewport-fit=cover")
    # remote resources
    for m in re.finditer(r"""(?:src=|url\()["']?(https?://[^"')\s>]+)""", s):
        if re.match(r"https://(cdnjs\.cloudflare\.com|cdn\.jsdelivr\.net/npm/|cdn\.tailwindcss\.com|code\.jquery\.com|fonts\.googleapis\.com|fonts\.gstatic\.com)", m.group(1)): continue
        W.append("remote resource (blocked on published pages): " + m.group(1)[:80])
    # route names vs ids
    pg = set(re.findall(r"^\s*([a-z]+):\{t:'", s, re.M))
    ids = set(re.findall(r'id="([^"]+)"', s))
    both = sorted(pg & ids)
    if both: W.append("view names equal to element ids (anchor vs view conflict): %s" % both)
    if "hashchange" in s and "closest('a[href^=\"#\"]')" not in s and 'closest("a[href^=\'#\']")' not in s:
        W.append("router relies on hashchange only; add a delegated click handler")
    if "THREE." in s or "WebGLRenderer" in s or "getContext('webgl" in s or 'getContext("webgl' in s:
        if "prefers-reduced-motion" not in s: W.append("WebGL/3D used without a prefers-reduced-motion fallback")
        if "no-webgl" not in s and "getContext" not in s: W.append("3D without a WebGL-unavailable fallback (static poster or gradient)")
        if "IntersectionObserver" not in s: W.append("3D loop without pausing when off-screen (IntersectionObserver)")
    for m in re.finditer(r"<script[^>]+src=[\"'](https?://[^\"']+)", s):
        if not re.match(r"https://(cdnjs\.cloudflare\.com|cdn\.jsdelivr\.net/npm/|cdn\.tailwindcss\.com|code\.jquery\.com)", m.group(1)): E.append("script host not allowed on published pages: " + m.group(1)[:80])
    node = shutil.which("node")
    if node:
        js = re.findall(r"<script>(.*?)</script>", s, re.S)
        if js:
            open("/tmp/_lint.js", "w", encoding="utf-8").write(js[-1])
            r = subprocess.run([node, "--check", "/tmp/_lint.js"], capture_output=True, text=True)
            if r.returncode: E.append("JS syntax error: " + r.stderr[:300])
    else:
        W.append("node not found: JS syntax not checked")
    for e in E: print("ERROR  ", e)
    for w in W: print("WARNING", w)
    if not E and not W: print("OK: no known pitfall detected")
    sys.exit(1 if E else 0)

if __name__ == "__main__":
    if len(sys.argv) != 2: sys.exit(__doc__)
    main(sys.argv[1])
