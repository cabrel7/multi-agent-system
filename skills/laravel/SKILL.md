---
managed-by: claude-system-v5
name: laravel
description: Utiliser quand tu implémentes controllers, models, migrations, services, validations, policies, jobs ou tests Laravel (PHP 8.2+).
---

# Laravel (PHP 8.2+)

## Service Layer
Controller (reçoit, appelle Service, retourne — 0 logique, ≤20 lignes/méthode) · Service (logique,
injecté) · Form Request (validation, 1/action) · API Resource (tout JSON, jamais `->toArray()` brut).

## Models
- `$fillable` explicite (jamais `$guarded=[]`) · `$casts` pour les types · scopes pour requêtes fréquentes

## Migrations
- `foreignId()->constrained()->onDelete(...)` · `down()` fonctionnel · index sur FK et colonnes filtrées · `timestamps()`

## Validation
```php
public function rules(): array {
  return ['email'=>['required','email','max:255'],'name'=>['required','string','min:2','max:100']];
}
```

## Sécurité
- Policies + `$this->authorize()` avant toute mutation · rate limiting · bcrypt cost ≥ 12
- `declare(strict_types=1)` · `new JsonResponse($data,$code)` (pas `response()->json()`)

## Tests (Pest/PHPUnit)
```php
it('crée un post authentifié', function () {
  $user = User::factory()->create();
  $this->actingAs($user, 'api')->postJson('/api/posts', ['title'=>'T','content'=>'C'])
       ->assertCreated()->assertJsonStructure(['id','title']);
  $this->assertDatabaseHas('posts', ['title'=>'T','user_id'=>$user->id]);
});
```
Couvrir 200/201/401/403/404/422 · RefreshDatabase · factories.

## Nommage
UserController (sing.) · UserService · StoreUserRequest · UserResource · UserCreated (event, passé)
· SendWelcomeEmail (job, impératif).
