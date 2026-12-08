---
managed-by: claude-system-v5
name: redaction-marketing
description: Utiliser pour écrire ou relire des textes de site marketing, de landing, de pages produit ou métier, de FAQ et de CTA — règle de vérité produit, ton humain, bénéfices client, CTA honnêtes, pas de notes de rédaction publiées, structure de page, recherche de mots-clés sans faux volumes.
---

# Rédaction marketing — règles de vérité et de ton

> v1 installé 2026-12-02 (rédigé 2026-11-30). Généraliste : les exemples sont génériques. Adapter la liste des fonctions à chaque produit en la lisant dans le code.

## 1. Règle de vérité (non négociable)

- Une page ne promet que ce que le produit fait AUJOURD'HUI, prouvé dans le code, les permissions, les plans et l'interface réellement livrée.
- Avant d'écrire une affirmation fonctionnelle : la retrouver dans le code (écran, route, service, test). Si elle n'est pas trouvée, elle n'est pas écrite. Noter dans le message de commit ou la note de revue où elle a été vérifiée.
- **Fonction absente = page non publiée.** Une page dédiée à une fonction non livrée reste bloquée (non indexée, hors sitemap, hors menu) jusqu'à sa livraison. Ne pas publier une « page teaser » qui promet la fonction.
- Une fonction se mentionne seulement une fois livrée. Pas de « bientôt », « en cours de développement », « prochainement » sur une page publique.
- Un moyen de paiement n'est écrit que s'il est encaissable par le produit tel qu'il est. Vérifier le parcours réel : qui saisit quoi, où est la trace, quelle confirmation existe.
- Jamais de « sans carte bancaire », « illimité », « prêt en 10 minutes », « résultats garantis », ni de chiffre de performance sans source vérifiée.

## 2. Ton

- Parler à un client, pas à un jury. « Vous » partout. Phrases courtes, un message par paragraphe.
- **Bénéfice d'abord** : dire tout de suite ce que la personne obtient. Pas de suspense, pas de teaser, pas de « découvrez comment… » sans contenu derrière.
- Le premier paragraphe répond à la question de celui qui a tapé la requête.
- Parler du problème réel avec un exemple concret du quotidien (un chiffre, une situation de caisse, un stock qui ne tombe pas juste), pas avec des adjectifs.
- Pas de jargon (SaaS, module, workflow, multi-tenant, API). Pas de spécifications techniques : formats, Mo, technologies, quotas, conditions de formule. Le lecteur veut savoir si ça marche pour lui.
- Pas de textes longs pour faire du volume. Chaque phrase doit apprendre quelque chose.
- Ne pas répéter mécaniquement le nom de la ville ou du pays ; une mention naturelle suffit.
- Pas de promesse de hausse de chiffre d'affaires ni de « fin des pertes ».

## 3. Réserves de rédaction : interdit sur la page publique

Ces formules sont des notes pour l'éditeur, jamais du texte pour le client :

- « selon votre formule », « selon la configuration », « selon les filtres disponibles », « doit être vérifié », « lorsque ce niveau est configuré », « dans la mesure du possible », « l'agent doit vérifier », « ne pas promettre », « ne pas assimiler ».

**Piège réel** : des notes de rédaction (« Ne pas promettre que… », « doit être vérifié dans votre formule ») se sont retrouvées dans des réponses de FAQ publiées, mot pour mot. Parade : une recherche automatique sur le rendu final de chaque page (et sur le JSON-LD) pour ces formules, avant publication. Un test qui échoue au premier mot interdit.

Si une réserve est réellement nécessaire (ex. une limite de formule), la dire en clair avec le chiffre réel, sur la page tarifs, pas en périphrase sur la page métier.

## 4. Nom interne et vocabulaire

- Un nom interne de plan, de module ou de feature (slug technique, identifiant de base de données) n'apparaît jamais à l'écran ni dans le HTML public. Le site emploie le libellé commercial.
- Vérifier aussi les attributs `alt`, `title`, JSON-LD et le texte des boutons.

## 5. CTA honnête

- Le libellé du bouton décrit l'action réelle :
  - inscription avec essai immédiat → « Créer mon compte » / « Essayer gratuitement » ;
  - demande de démonstration avec activation manuelle → « Demander une démo » et le texte dit qu'un humain reprend contact ;
  - lien vers les tarifs → « Voir les tarifs ».
- Un CTA secondaire pointe vers la page que son libellé annonce. Piège réel : un bouton « Voir les tarifs » qui menait à une autre page produit.
- Une affirmation « essai gratuit de N jours » n'est écrite que si le système crée réellement l'essai et que la durée est vérifiée dans le code.

## 6. Structure d'une page métier ou produit

1. H1 contenant le mot-clé principal, formulé pour le client (ex. « Logiciel de gestion de stock : sachez ce qu'il vous reste »).
2. Premier paragraphe : le problème et la réponse en 3 à 4 phrases.
3. Problème détaillé avec scénario réel du métier.
4. Fonctions réellement livrées, en bénéfices (« vous voyez… », « vous retrouvez… »).
5. Essai ou démonstration, avec le CTA honnête.
6. FAQ : questions que le client pose vraiment ; réponses courtes, vraies, sans réserve.
7. Liens internes : 3 à 5 pages liées, ancres descriptives.
- Minimum de contenu utile (ordre de grandeur 600 mots) : moins = page mince ; plus pour faire du volume = texte creux. Le critère est l'utilité, pas le compte de mots.
- **Une intention par page.** Si deux requêtes demandent deux choses différentes, deux pages.

## 7. Mots-clés

- Source : suggestions de recherche du moteur (autocomplete) avec la langue et le pays cibles, relevées à une date donnée. Noter la date et les paramètres.
- Le relevé donne une demande RELATIVE. Aucun volume, CPC ou difficulté n'est inventé. Un volume chiffré n'existe que s'il vient d'un outil avec sa source.
- Les classements réels viennent de Search Console, pas d'un scraping de SERP.
- Un mot-clé va dans le title, le H1, le premier paragraphe et quelques sous-titres. Jamais répété en boucle.

## 8. Pages locales (ville, région)

- Une page locale n'existe que si le service local existe réellement (présence, installation, formation, livraison dans la zone). Sinon c'est une page de porte d'entrée (doorway) : contenu générique avec un nom de ville changé, risque de sanction.
- Une page locale a un contenu distinct et une utilité réelle ; ne pas générer une page par combinaison ville × fonctionnalité.

## 9. Témoignages, avis, logos

- Aucun faux avis, faux témoignage, faux logo client, faux chiffre, faux cas client.
- Un témoignage est publié avec l'accord écrit de la personne, son nom réel et son accord de publication. Sans cela : pas de témoignage.
- Un logo client n'apparaît que si le client a donné son accord.

## 10. Ajouter une fonction au site

- Une fonction n'est annoncée qu'à sa livraison en production (et non à sa merge ou sa démo).
- Lier le texte à la livraison : une seule source (fichier de contenu) à modifier, et une revue du texte à la mise en production.
- Ne pas laisser le texte d'une fonction future dans le code ou le HTML « pour plus tard ».

## 11. Pièges connus

1. **Notes de rédaction publiées** : des réserves internes se sont retrouvées dans les FAQ publiques. Parade : recherche automatique sur le rendu avant publication.
2. **CTA qui ne dit pas la vérité** : « Essayer » menait à une demande de démo traitée à la main ; « Voir les tarifs » menait ailleurs. Parade : chaque bouton décrit la destination réelle et un test vérifie le lien.
3. **Promesse de paiement ou de fonction non livrée** : une formulation générale (« paiement mobile intégré », « fonctionne sans internet ») est vraie pour une partie seulement du produit. Parade : écrire le périmètre exact (« la caisse continue sans connexion ; la recherche par scan attend le retour du réseau »).

## 12. Checklist avant publication

- [ ] Chaque affirmation fonctionnelle retrouvée dans le code ou l'interface (note de vérification).
- [ ] Aucune fonction non livrée, même au conditionnel.
- [ ] Recherche automatique des réserves de rédaction et des noms internes sur le rendu final (texte, FAQ, JSON-LD, alt, boutons).
- [ ] Aucun « illimité », « sans carte », « garanti », chiffre non sourcé.
- [ ] H1 avec le mot-clé principal, une seule intention par page.
- [ ] Premier paragraphe répond à la question ; bénéfices avant spécifications.
- [ ] CTA : libellé = destination réelle ; CTA secondaire vers la bonne page.
- [ ] FAQ : questions réelles, réponses sans réserve ; identiques au JSON-LD.
- [ ] 3 à 5 liens internes, ancres descriptives.
- [ ] Pas de témoignage, avis ou logo sans accord écrit.
- [ ] Page locale : service réel dans la zone, sinon non publiée.
- [ ] Relecture par une personne qui n'a pas écrit le texte, sur mobile.
