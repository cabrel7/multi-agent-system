---
managed-by: claude-system-v5
name: hono
description: Utiliser pour un backend Hono (TypeScript, edge/Node/Bun) — architecture en couches (routes → services → repositories → resources), validation zod, middlewares, erreurs typées, OpenAPI. Contrat d'API → aussi api-contract si présent.
---

# Hono (TypeScript)

> Framework backend léger (H3-like, multi-runtime). Design en couches IMPOSÉ, comme laravel/nitro.

## Structure imposée
```
src/
  routes/        # handlers fins (OpenAPIHono), 0 logique métier
  services/      # logique métier (ne touchent pas au Context Hono)
  repositories/  # accès données (ORM)
  policies/      # autorisation
  schemas/       # zod (entrée) + resources (sortie)
  middlewares/   # auth, rate-limit, idempotence, logging
  errors/        # catalogue d'erreurs typées
  config.ts      # config typée (pas de process.env dispersé)
```

## Handler type (mince)
```ts
app.post('/items', zValidator('json', createItemSchema), async (c) => {
  const user = c.get('user')                       // injecté par le middleware auth
  await itemPolicy.authorizeCreate(user)
  const data = c.req.valid('json')
  const item = await itemService.create(user, data)
  return c.json(toItemResource(item), 201)
})
```

## Règles
- Validation zod sur CHAQUE route (`@hono/zod-validator`) — jamais confiance au client.
- Erreurs : `throw new HTTPException(422, { message })` ou catalogue typé + `app.onError()` central (log sans PII, masque la stack en prod).
- Middlewares : auth, rate-limit, idempotence (clé `Idempotency-Key`), OTel/logging.
- OpenAPI via `@hono/zod-openapi` + Scalar pour la doc. Config typée, jamais `process.env` dans un handler.
- Jamais d'objet ORM brut renvoyé → toujours une resource.

## Anti-patterns interdits
Logique métier dans un handler · objet ORM brut renvoyé · route sans zod · `process.env` dans un handler · secret exposé côté client.
