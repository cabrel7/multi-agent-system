#!/usr/bin/env python3
"""Summarise an existing project before touching it (Existing Project mode).  python detect_stack.py <dir>"""
import json, os, sys
root = sys.argv[1] if len(sys.argv) > 1 else "."
def has(*p): return os.path.exists(os.path.join(root, *p))
def read(*p):
    try: return open(os.path.join(root, *p), encoding="utf-8").read()
    except Exception: return ""
out = {"root": os.path.abspath(root), "stack": [], "scripts": {}, "tests": [], "styling": [], "notes": []}
if has("package.json"):
    pk = json.loads(read("package.json") or "{}"); dep = {**pk.get("dependencies", {}), **pk.get("devDependencies", {})}
    for k, n in [("next", "Next.js"), ("nuxt", "Nuxt"), ("react", "React"), ("vue", "Vue"), ("svelte", "Svelte"), ("astro", "Astro"), ("vite", "Vite"), ("express", "Express"), ("@nestjs/core", "NestJS"), ("hono", "Hono"), ("tailwindcss", "Tailwind CSS"), ("sass", "Sass"), ("prisma", "Prisma"), ("drizzle-orm", "Drizzle"), ("vitest", "Vitest"), ("jest", "Jest"), ("@playwright/test", "Playwright"), ("cypress", "Cypress")]:
        if k in dep:
            (out["tests"] if n in ("Vitest", "Jest", "Playwright", "Cypress") else out["styling"] if n in ("Tailwind CSS", "Sass") else out["stack"]).append(n)
    out["scripts"] = pk.get("scripts", {})
if has("composer.json"):
    c = json.loads(read("composer.json") or "{}"); req = c.get("require", {})
    out["stack"].append("PHP" + (" / Laravel" if "laravel/framework" in req else ""))
    if "pestphp/pest" in c.get("require-dev", {}): out["tests"].append("Pest")
    if "phpunit/phpunit" in c.get("require-dev", {}): out["tests"].append("PHPUnit")
if has("requirements.txt") or has("pyproject.toml"): out["stack"].append("Python")
for f, n in [("manage.py", "Django"), ("Dockerfile", "Docker"), ("docker-compose.yml", "Docker Compose"), (".github/workflows", "GitHub Actions"), ("tailwind.config.js", "Tailwind config"), ("prisma/schema.prisma", "Prisma schema")]:
    if has(*f.split("/")): out["notes"].append(n)
for f in ("README.md", ".env.example", "CLAUDE.md", "AGENTS.md"):
    if has(f): out["notes"].append("has " + f)
print(json.dumps(out, indent=1))
print("\nRules: keep the existing stack unless migration is justified; read README/CLAUDE.md first; never overwrite files without approval.")
