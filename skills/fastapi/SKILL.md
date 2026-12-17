---
managed-by: claude-system-v5
name: fastapi
description: Utiliser pour du backend FastAPI (Python 3.11+) — routers, Pydantic v2, async, dependency injection, SQLAlchemy/SQLModel, auth JWT, tests pytest.
---

# FastAPI (Python 3.11+)

## Structure (séparation stricte)
```
app/
  main.py            # création app + include_router + middlewares
  routers/           # endpoints fins (1 fichier par domaine)
  services/          # logique métier (aucun objet Request/Response ici)
  schemas/           # Pydantic (validation entrée + response_model)
  models/            # SQLAlchemy/SQLModel
  core/              # config, sécurité, dépendances
  db.py              # session
```

## Router → Service → Schéma (le endpoint reste fin)
```python
@router.post("/items", response_model=ItemOut, status_code=201)
async def create_item(payload: ItemCreate, svc: ItemService = Depends(get_item_service)):
    return await svc.create(payload)          # 0 logique métier dans le endpoint
```

## Pydantic v2 (validation = à la frontière)
```python
class ItemCreate(BaseModel):
    name: str = Field(min_length=2, max_length=100)
    price: int = Field(ge=0)
class ItemOut(BaseModel):
    id: int; name: str
    model_config = ConfigDict(from_attributes=True)   # depuis un modèle ORM
```
`response_model` TOUJOURS : ne jamais renvoyer un modèle ORM brut (fuite de champs).

## Async de bout en bout
`async def` partout + driver DB async (asyncpg/aiomysql, SQLAlchemy async). Ne bloque jamais la
boucle d'événements (pas d'appel synchrone lourd — sinon `run_in_executor` ou une tâche).

## Dependency Injection
`Depends()` pour session DB, user courant, services. Auth :
```python
oauth2 = OAuth2PasswordBearer(tokenUrl="auth/login")
async def current_user(token: str = Depends(oauth2)) -> User: ...   # décode JWT, 401 sinon
```

## Erreurs & statuts
`raise HTTPException(status_code=404, detail="...")` · exception handlers globaux ·
codes corrects 200/201/401/403/404/422 (422 = validation Pydantic automatique).

## Config (pydantic-settings, jamais os.environ éparpillé)
```python
class Settings(BaseSettings):
    database_url: str; jwt_secret: str
    model_config = SettingsConfigDict(env_file=".env")
```

## Tests (pytest + httpx)
```python
@pytest.mark.anyio
async def test_create_item(client: AsyncClient):
    r = await client.post("/items", json={"name": "T", "price": 10})
    assert r.status_code == 201 and r.json()["name"] == "T"
```
Couvrir 200/201/401/403/404/422 · fixtures pour la DB (transaction rollback) · pas d'appel réseau réel.

## Sécurité
CORS explicite (pas `*` en prod) · secrets via settings (jamais en dur) · hash mdp `passlib[bcrypt]` ·
requêtes ORM paramétrées (jamais de SQL concaténé) · rate limiting (slowapi) sur l'auth.

## Anti-patterns interdits
Logique métier dans le router · renvoyer un modèle ORM brut · `def` synchrone bloquant sur une
route async · `os.getenv` dispersé · secret en dur · SQL concaténé.
