---
managed-by: claude-system-v5
name: seo-technique
description: Utiliser pour rendre un site marketing (SPA Vue/React pré-rendue) indexable — pré-rendu statique, HTML lisible sans JS, title/canonical/hreflang/Open Graph, sitemap et robots, JSON-LD, liens internes, cache et redirections nginx, consentement de mesure, Search Console, audit post-déploiement.
---

# SEO technique — site marketing en SPA

> v1 installé 2026-12-02 (rédigé 2026-11-30). Généraliste : aucun nom de produit, prix, domaine ni mot-clé propre à un projet.

## 1. Pourquoi une SPA nue est invisible

- Une SPA livre un shell `<div id="app">` vide. Titre, texte, H1, prix et JSON-LD n'existent qu'après exécution JS. Les crawlers exécutent mal ou tardivement le JS, et les aperçus de réseaux sociaux ne l'exécutent pas.
- Règle : chaque page indexable sort en HTML complet au build (SSG / pré-rendu) : `<title>`, meta, H1, texte, FAQ visible, JSON-LD.
- Seules les routes marketing sont pré-rendues. Les routes applicatives (authentification, stockage local, API navigateur) ne doivent PAS passer dans le pré-rendu : liste blanche explicite, jamais un filtre « toutes les routes statiques ».

## 2. Pièges du pré-rendu (bootstrap)

- **Une seule bibliothèque de head.** Deux versions majeures coexistant (dépendance transitive + import direct) = head vide sans erreur. Migrer tout le head d'un coup, jamais en hybride.
- **Accès DOM au niveau module ou dans un guard global** (`document`, `window`, `localStorage`, `navigator`) : crash du build ou page vide. Garder `import.meta.env.SSR` ou déplacer dans `onMounted`.
- **Données variables figées au build** (prix, stock, dates) : interdit. Le build ne fait pas de requête réseau pour ces données ; elles se remplissent côté client, ou viennent d'une source versionnée relue à chaque build.
- **Attribut de langue** : le générateur peut écrire `lang="en"` par défaut. Forcer `htmlAttrs.lang` et vérifier dans le HTML brut (pas dans le DOM après JS).
- **Contenu caché sans JS** : une animation d'apparition qui part de `opacity: 0` rend le texte invisible au HTML statique. Le contenu doit être lisible par défaut ; l'animation ne masque qu'après montage.

## 3. Vérifier le HTML sans JS (Googlebot UA)

Remplacer `SITE` et `PAGE`. Écrire les sorties dans un dossier de travail, pas dans le dépôt.

```bash
UA="Mozilla/5.0 (compatible; Googlebot/2.1; +http://www.google.com/bot.html)"
curl -sS -A "$UA" "https://SITE/PAGE" -o page.html
grep -o '<html[^>]*>' page.html                 # lang="fr" attendu
grep -o '<title>[^<]*' page.html                # un seul title, unique par page
grep -c '<h1' page.html                         # exactement 1
grep -o 'rel="canonical"[^>]*' page.html        # URL absolue, un seul host
grep -c 'application/ld+json' page.html         # >= 1, JSON valide
```

Statut et redirections (sans télécharger le corps) :

```bash
curl -sSI -A "$UA" "https://SITE/PAGE" | head -n 1        # 200
curl -sSI -A "$UA" "https://SITE/ancienne-url" | grep -i '^location' # une seule redirection, pas de chaîne
curl -sSI "https://SITE/page-inexistante" | head -n 1     # 404 réel, pas 200
```

Un seul host canonique : `curl -sSI http://SITE/` et la variante `www` doivent renvoyer un 301 unique vers l'hôte retenu.

## 4. Balises par page

- `<title>` unique par page, `meta description` unique (ordre de grandeur 120 à 160 caractères).
- `canonical` absolu en `https`, un seul host, sans paramètres de suivi.
- **hreflang** : seulement si des versions linguistiques réelles existent, avec une page par langue. Une seule langue = pas de hreflang. Un hreflang pointant vers une URL inexistante est pire que l'absence.
- **meta keywords** : inutile pour les moteurs, ne pas l'ajouter.
- `robots` : `index,follow` sur les pages publiques ; `noindex` sur les pages privées ET hors sitemap. Une page bloquée dans `robots.txt` ne peut pas recevoir son `noindex` : ne pas combiner les deux.
- **Open Graph / Twitter** : `og:title`, `og:description`, `og:url`, `og:type`, `og:locale`, `og:image` absolu, `og:image:width` et `og:image:height`, `og:image:alt`, `twitter:card=summary_large_image`.
- `og:image` : 1200x630, format paysage. Une image carrée donne une prévisualisation tronquée. Poids raisonnable (quelques centaines de Ko, pas plusieurs Mo).

## 5. Sitemap et robots.txt

- `sitemap.xml` : uniquement des URLs qui répondent 200, indexables, sans redirection ni `noindex`. URLs absolues.
- `lastmod` = date de la dernière modification réelle du contenu. Une date figée ou une date du jour sont également fausses. Si la génération est manuelle, documenter la procédure de mise à jour.
- `robots.txt` : chaque `Disallow` doit correspondre à une route réelle du routeur, pas à une liste générique copiée d'ailleurs. Ligne `Sitemap:` absolue.
- Vérifier avant mise en ligne : chaque URL du sitemap donne 200 ; aucune ne redirige ; aucune n'est `noindex`.

## 6. Données structurées (JSON-LD)

- Types usuels : `Organization`, `WebSite`, `SoftwareApplication`, `FAQPage`, `Product` (avec offres).
- **FAQPage** : seulement les questions réellement visibles sur la même page. Construire le JSON-LD depuis le même tableau que le rendu visible pour qu'ils ne divergent jamais.
- **Prix** : une seule source (fichier de constantes) pour l'affichage ET le JSON-LD. `priceValidUntil` calculé au build (par exemple fin de l'année suivante) et non figé dans le code : une date passée fait disparaître le prix des résultats.
- **INTERDIT** : `aggregateRating`, `review`, notes, nombres d'avis inventés. Si Search Console signale des avertissements « extraits de produits » (`aggregateRating` ou `review` manquants), ne rien inventer. Ajouter une section d'avis réels quand ils existent ; sinon, ne pas déclarer le type `Product` sur les pages qui ne vendent pas un produit identifié.
- Écriture du JSON-LD : `innerHTML` (les versions récentes de la bibliothèque head ne gèrent plus `children`).
- Valider chaque bloc : JSON parseable, types attendus, valeurs identiques au texte visible.

## 7. Liens internes et maillage

- Chaque page cible a au moins 3 liens entrants depuis des pages du site (menu, pied de page, corps). Le vérifier par un test automatique qui compte les liens.
- Ancres descriptives (« logiciel de stock », pas « en savoir plus » ni « cliquez ici »). Éviter la même ancre pointant vers des pages différentes.
- Aucun lien vers une route inexistante ou redirigée. Vérifier après chaque ajout de page.

## 8. Cache et redirections (nginx)

- Fichiers non hashés (service worker, script d'enregistrement, manifest) : `Cache-Control: no-cache`. Un `immutable` d'un an fait que les navigateurs gardent l'ancien service worker après déploiement.
- **Piège réel** : un `add_header` placé dans un `location` supprime TOUS les `add_header` du niveau supérieur pour ce `location`. Les en-têtes de sécurité disparaissent alors silencieusement sur les pages HTML. Redéclarer l'ensemble des en-têtes dans chaque `location` qui en ajoute un, puis vérifier avec `curl -sSI`.
- Redirection `www` vers l'apex (ou l'inverse) : placer le `server` de redirection AVANT la règle générique qui capte les sous-domaines, sinon le 301 n'est jamais atteint.
- Redirection d'une ancienne URL : un seul 301 vers la cible finale, testé avec `curl -sSI`.
- 404 réel : `error_page 404 /404.html` avec une page statique. Sans cela, une SPA renvoie 200 pour toute URL inconnue (soft 404).
- Configuration nginx hors dépôt : la consigner dans le dépôt ou dans une note de déploiement versionnée, sinon elle dérive sans trace.
- Ordre de déploiement : si la configuration dépend des fichiers livrés (nouvelles routes, fallback), déployer dans l'ordre qui évite une fenêtre en 404 ou en page cassée ; le rollback suit l'ordre inverse. Écrire cet ordre avant la mise en prod.

## 9. Consentement et mesure d'audience

- Le tag de mesure (ex. gestionnaire de balises) n'est chargé qu'après acceptation explicite, par injection JS au clic. Aucun script de mesure dans le HTML statique.
- Refuser doit être aussi simple qu'accepter (même niveau visuel, pas de bouton caché).
- CSP : autoriser le domaine du tag dans `script-src` et `connect-src`. Viser la suppression de `unsafe-inline` (hashes ou nonces) plutôt que de l'élargir.
- Page de confidentialité factuelle : ne lister que ce que le code fait (champs collectés, outils de mesure, conditionnement au consentement). Ne pas inventer d'hébergeur, de durée de conservation ni de base légale : les marquer « à compléter par l'éditeur ».

## 10. Search Console et mesure

- Propriété de type « domaine » (vérification DNS TXT) pour couvrir http, https, www et sous-domaines.
- Soumettre le sitemap ; demander l'indexation des nouvelles URLs via l'outil d'inspection après déploiement.
- Mesurer avec Search Console (impressions, clics, position, requêtes, pages). Comparer avant et après chaque vague de publication.
- **Ne pas scraper les résultats** de Bing ou DuckDuckGo avec un navigateur automatisé : anti-bots, résultats faux. Ne rien affirmer sur un classement sans export.

## 11. Pièges connus

1. **Head vide sans erreur** : deux bibliothèques de head coexistent après une mise à jour. Le HTML pré-rendu n'a plus de title ni de canonical, et personne ne le voit en dev. Parade : test qui lit le HTML pré-rendu.
2. **Prix ou date figés dans le JSON-LD** : le rich result disparaît, ou affiche un prix périmé. Parade : source unique, `priceValidUntil` calculé, test de cohérence entre affichage et JSON-LD.
3. **En-têtes nginx annulés** par un `add_header` dans un `location` : headers de sécurité absents sur les HTML, et service worker figé sur `immutable`. Parade : `curl -sSI` sur une page, un asset et le service worker après chaque changement de configuration.

## 12. Checklist post-déploiement

- [ ] HTML sans JS (UA Googlebot) : H1 unique, title, meta, canonical, JSON-LD présents.
- [ ] `lang` correct dans le HTML brut.
- [ ] `curl -sSI` : 200 sur chaque page indexable ; 301 unique sur les anciennes URLs ; 404 réel sur une URL inconnue.
- [ ] Redirection `www` ou apex : une seule étape, un seul host.
- [ ] `sitemap.xml` : chaque URL en 200, aucune redirigée, aucune `noindex`, `lastmod` renseigné.
- [ ] `robots.txt` : `Sitemap:` présent, `Disallow` = routes réelles.
- [ ] Open Graph : og-image accessible en 200, dimensions et alt présents.
- [ ] JSON-LD : parseable ; FAQ identique au visible ; prix identiques à la source ; aucun `aggregateRating` ni `review` sans avis réels.
- [ ] Chaque page nouvelle : au moins 3 liens entrants (test ou comptage).
- [ ] Service worker et manifest en `no-cache` (vérifier l'en-tête).
- [ ] Tag de mesure absent du HTML statique ; chargé seulement après acceptation.
- [ ] Search Console : sitemap soumis, nouvelles URLs inspectées.
- [ ] Console navigateur sans erreur sur les pages marketing.

Commandes de vérification : voir section 3. Ne jamais déclarer « vérifié » sans sortie brute collée.
