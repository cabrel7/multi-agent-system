---
managed-by: claude-system-v5
name: landing-design
description: Utiliser pour concevoir le design d'une landing page ou d'un site vitrine (plan de page, composition des sections, rythme, effets, menu, contenus honnêtes), puis soit présenter une maquette navigable (Artifact HTML unique, multi-pages), soit l'implémenter dans le projet (Nuxt/Vue, Next, React). À utiliser dès qu'on parle de maquette, mockup, prototype, démo de site, proposition ou refonte de site, site « premium / immersif / sobre / éditorial », landing ou page d'accueil, même formulé « on doit faire leur site ». Couvre aussi les ONG/associations (voir playbook).
---

# Landing design (générique)

Méthode de conception, indépendante du projet. Les contraintes propres à un projet (polices, palettes, icônes, vocabulaire, règles de titres) se lisent dans le projet (PROJECT_CONTEXT.md, CLAUDE.md, design system) et PRIMENT sur ce skill. Lis aussi `ui-ux` (hiérarchie, contraste, états) et, pour l'implémentation, `performance` (LCP, CLS, images) et le skill de la stack (`vue3`, `nextjs`, `react-ts`).

## 1. Cadrer (une question au plus)
Public et promesse en une phrase ; action principale (s'inscrire, réserver, contacter) ; langue et ton ; sortie voulue : **A. maquette de présentation** ou **B. implémentation dans le projet**.

## 2. Plan de page
Choisis le plan selon la catégorie (`maquette/references/category-playbooks.md` : salles, spa, restaurant, clinique, boutique, agence, événement, SaaS/application…). Menu : quatre entrées au plus + un bouton d'action. Ordre des sections de l'accueil décidé AVANT de dessiner ; deux sections voisines ne partagent jamais la même composition.

## 3. Règles de composition (valables partout)
- **Images d'abord, couleur ensuite** : photos pleine largeur, cartes, collages ; la couleur de marque en teinte légère ou en accent fin. Une section faite de boîtes colorées est à refaire.
- **Formes simples** (rectangles, rayon 0 à 4 px) ; les arcs, ovales et blobs seulement si la marque les utilise.
- **Une recette par section est un défaut** : alterner hero plein écran, bloc typographique, panneaux, collage, exposition horizontale, tableau, grille de cartes, séparation texte/photo, accordéon, formulaire sur photo.
- **Peu de texte, mais du contenu réel** : une offre, un prix, un nom, une règle, en lignes courtes.
- **Rythme** : alterner sections sombres et claires ; une ou deux sections épinglées au plus (fatigant sur mobile).
- **Effets variés** (catalogue dans `maquette/references/patterns.md`) : zoom lent, révélations de texte, mots qui se remplissent au défilement, rideaux, survol qui suit la souris, curseurs, filtres. Le parallaxe n'est qu'un outil parmi d'autres ; chaque effet respecte `prefers-reduced-motion`.
- **Mobile conçu, pas adapté** : menu plein écran, débordement horizontal, onglets nombreux, repli à 2 colonnes, cibles tactiles ≥ 44 px.
- **Honnêteté** : jamais de faux témoignages, notes, chiffres ou photos d'équipe ; une donnée inconnue s'affiche « à confirmer » ; un exemple est étiqueté comme exemple.
- **Signes de gabarit généré à bannir** (testés comme « look IA » par les utilisateurs) : le même mot de titre coloré ou en italique répété sur chaque titre ; cartes numérotées « 01 02 03 » avec icône et filet ; grilles de cartes blanches identiques avec ombre ; héros centré + deux boutons + bande de statistiques ; icônes décoratives à la place d'images ; dégradés violets, flous « verre » ; sections vides affichées (« Aucun article ») ; statistiques à 0. Les remplacer par : alternances image/texte, rythmes d'échelle, une seule couleur d'accent employée avec parcimonie, contenu réel ou section retirée.
- **Icônes** : strictement fonctionnelles (navigation, contact, réseaux, état) ; la bibliothèque est celle du projet (`PROJECT_CONTEXT.md` / design system) ; jamais en décor de section.
- **Contraintes du projet d'abord** : si le projet impose des règles de titres, d'icônes, de polices ou de couleurs, elles l'emportent sur toute recommandation de ce skill (y compris les effets de style sur les mots de titre).

## 4. Sortie A : maquette de présentation (Artifact)
Fichier HTML unique, images embarquées, publié comme Artifact. Suivre `maquette/MODE-MAQUETTE.md` (flux, contraintes d'un Artifact publié, cycles de retours), avec `maquette/scripts/build.py` (compression et intégration des images) et `maquette/scripts/lint.py` (pièges connus). Partir de `maquette/assets/reference-site.html` sans en réécrire le moteur.

## 5. Sortie B : implémentation dans le projet
1. Lire le design system et 2 ou 3 composants existants du projet (injection d'exemples).
2. Une section = un composant ; le contenu vient de données typées, pas du gabarit ; aucune logique métier dans la page.
3. Couleurs par variables du projet, jamais en dur ; images via le pipeline du projet (formats modernes, dimensions déclarées, `loading` adapté, LCP prioritaire).
4. Effets en CSS (`animation-timeline`/transitions) ou `IntersectionObserver`, sans bibliothèque lourde ; repli sans animation.
5. Vérifier : rendu réel à 390, 768 et 1280 px (captures), un seul `h1`, contraste, clavier, Core Web Vitals ; puis tests de composant et, si pertinent, parcours e2e.

## 6. Livrable
Plan de page justifié ; composition par section ; liste des contenus à confirmer ; ce qui n'a pas pu être vérifié (animations non vues, mesures non faites) dit clairement ; question suivante unique.

## 7. Cycle de retours (les utilisateurs écrivent court et familier)
Traduis chaque plainte en cause racine avant de corriger : « rien ne s'affiche sur PC » → une révélation qui ne se déclenche jamais (clip-path sur un élément observé) ; « ça reste bloqué sur une ligne, vide dessous » → `position:sticky` cassé par `overflow-x:hidden` sur html/body ; « le menu mobile se décale » → une règle desktop plus spécifique que la règle mobile ; « rien au clic » → un routeur qui dépend d'un événement qui ne part pas. Si un bug n'est pas reproductible, durcis le mécanisme (repli, gestionnaire délégué, mise en page plus simple) et dis-le. Détails : `maquette/references/lessons-learned.md`.

## 8. Checklist de livraison
URL de l'Artifact (la même à chaque itération) et pages/routes existantes ; palette utilisée (estimée ou fournie) ; liste des « à confirmer », éléments expirés ou déduits des réseaux ; notes sur les photos (basse résolution, logos tiers visibles, rendu IA, répétitions, licences/attributions) ; ce qui n'a pas été vu ou mesuré ; une question suivante unique.

## Exemples (Brandself, à titre d'illustration)
Landing d'un produit pour professionnels (être trouvé, compris, contacté) : plan « SaaS/application » du playbook ; règles du projet qui priment : titres uniformes (aucun mot coloré ni en italique), polices Fraunces/Figtree, icônes Phosphor uniquement, couleurs en variables des palettes, vouvoiement chaleureux, mobile d'abord (390 px).
