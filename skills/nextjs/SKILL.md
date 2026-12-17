---
managed-by: claude-system-v5
name: nextjs
description: Utiliser pour du Next.js (App Router) — Server/Client Components, Server Actions, Route Handlers, data fetching & caching, metadata. Front ET back en TypeScript.
---

# Next.js (App Router)

> Pour la partie React pure (hooks, typage, formulaires) → `react-ts/SKILL.md`.
> Pour le design → `ui-ux/SKILL.md`. Ce fichier couvre le SPÉCIFIQUE Next.

## Server vs Client Components (le cœur)
- Par défaut TOUT est **Server Component** (rendu serveur, 0 JS envoyé, peut être `async`, accès DB direct).
- `'use client'` UNIQUEMENT quand il faut de l'interactivité (state, effects, event handlers, hooks navigateur).
- Frontière la plus BASSE possible : garde les feuilles interactives en client, le reste en server.
- JAMAIS de secret/clé/accès DB dans un composant client (il part au navigateur).

## Fichiers spéciaux (app/)
`layout.tsx` (partagé, persistant) · `page.tsx` · `loading.tsx` (Suspense auto) ·
`error.tsx` ('use client', reset) · `not-found.tsx` · `route.ts` (API).

## Data fetching & cache
```ts
// Server Component : fetch direct, mise en cache contrôlée
const res = await fetch(url, { next: { revalidate: 60 } })   // ISR 60s
const res = await fetch(url, { cache: 'no-store' })          // dynamique
// Invalidation après mutation :
import { revalidatePath, revalidateTag } from 'next/cache'
```

## Server Actions (mutations)
```ts
'use server'
export async function createItem(formData: FormData) {
  const data = schema.parse(Object.fromEntries(formData))  // valider (Zod) TOUJOURS
  await service.create(data)
  revalidatePath('/items')
}
```
Une Server Action valide ses entrées comme un endpoint public (elle EST un endpoint).

## Route Handlers (app/api/.../route.ts)
```ts
export async function POST(req: Request) {
  const body = schema.parse(await req.json())
  return Response.json(await service.create(body), { status: 201 })
}
```

## Metadata (SEO)
```ts
export const metadata: Metadata = { title: '...', description: '...' }
export async function generateMetadata({ params }): Promise<Metadata> { ... }
```

## Env
- Serveur : `process.env.SECRET` (jamais exposé). Client : seulement `NEXT_PUBLIC_*`.
- Ne mets jamais un secret derrière `NEXT_PUBLIC_`.

## Anti-patterns interdits
`'use client'` sur toute la page « par sécurité » · fetch dans un client component pour de la
donnée serveur · secret lu dans un composant client · `useEffect` pour charger des données qu'un
Server Component peut charger · muter sans `revalidatePath/Tag`.
