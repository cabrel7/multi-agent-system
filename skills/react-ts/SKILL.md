---
managed-by: claude-system-v5
name: react-ts
description: Utiliser quand tu implémentes des composants React avec TypeScript, Tailwind, TanStack Query, Zustand, React Hook Form + Zod, ou Framer Motion.
---

# React + TypeScript

> **Design** : les règles de design (hiérarchie, états, WCAG, anti-patterns IA) sont dans
> `~/.claude/skills/ui-ux/SKILL.md` — lis-le d'abord. Ce fichier ne couvre que le React.

## Typage
- Props en `interface` explicite (PascalCase) · zéro `any` (→ `unknown` + type guard)
- Return type explicite sur fonctions exportées · events typés · pas de `!` sans commentaire

## Composants
- Un composant/fichier · > 150 lignes → découper · props destructurées
- Zéro logique métier dans le composant → custom hook

## Hooks
- useEffect : cleanup si subscription/timer/listener, toutes les deps · pas d'API dans un composant → TanStack Query
- useState > 3 champs liés → useReducer · state dérivé → useMemo (pas useEffect)

## State
- UI local → useState/useReducer · serveur → TanStack Query (pas dupliqué dans Zustand)
- UI global → Zustand (slices nommées)

## Formulaires (RHF + Zod)
- Schéma Zod exporté séparément · `resolver: zodResolver(schema)` · messages FR · `mode: 'onBlur'`

## Design d'implémentation (renvoie à ui-ux)
- États loading/error/empty via composants dédiés (`<Skeleton/>`, `<ErrorState/>`, `<EmptyState/>`)
- Tokens Tailwind (couleurs/espacement du thème), jamais de valeur en dur
- Animations : Framer Motion, ≤ 300ms, `AnimatePresence` pour entrée/sortie, respecte `prefers-reduced-motion`
- Focus visible, `aria-*` sur composants custom, cibles ≥ 44px

## Anti-patterns interdits
`as any` · appel API dans un composant · mutation directe du state · index comme key ·
console.log non gardé · useEffect pour du state dérivé · + tous les anti-patterns UI de ui-ux §7

## Pattern données serveur
```tsx
export function UserCard({ userId }: { userId: string }) {
  const { data, isLoading, isError } = useUser(userId)
  if (isLoading) return <Skeleton />
  if (isError || !data) return <ErrorState onRetry={...} />
  return <article className="...">{data.name}</article>
}
```
