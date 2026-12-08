---
managed-by: claude-system-v5
name: geo-et-visibilite-ia
description: Utiliser pour rendre un site citable par les moteurs de réponse IA (assistants, aperçus générés par les moteurs de recherche) — ce qui est établi, ce qui est une hypothèse non validée, et comment le mesurer sans inventer de statistiques.
---

# GEO et visibilité dans les moteurs à IA

> v1 installé 2026-12-02 (rédigé 2026-11-30). **Hypothèses non validées** : ce skill est court à dessein. Aucune statistique n'est donnée ici, car aucune n'a été mesurée. Relire les points « hypothèse » avant de les utiliser comme règle.

## 1. Principe

Un moteur à IA cite ce qu'il peut lire, comprendre et attribuer avec confiance. Le travail GEO est donc le même que le SEO technique et la rédaction, en plus strict sur la clarté et la précision.

## 2. Établi (base solide, à appliquer)

- **Le contenu doit être lisible sans JavaScript.** Les robots d'exploration récupèrent le HTML ; un contenu rendu uniquement côté client est invisible pour une partie d'entre eux. Voir le skill `seo-technique`, section 2.
- **Les moteurs à IA s'appuient sur le contenu indexé ou exploré** ; il n'existe pas de « raccourci » hors de l'exploration normale. Ce qui n'est pas indexable n'est pas citable.
- **Les réponses directes marchent mieux** : une question client, une réponse de 1 à 3 phrases en tête de section, puis le détail. Une FAQ visible (et non cachée dans un onglet non rendu) répond à ce format.
- **Les données structurées doivent refléter le texte visible.** Un balisage qui dit autre chose que la page nuit à la confiance. Pas d'avis, de notes ou de prix inventés (voir `seo-technique`, section 6).
- **Une page = un sujet clair** avec un titre explicite, une date de mise à jour réelle, et un auteur ou une entité identifiable (raison sociale, contact) quand c'est pertinent.
- **Les affirmations factuelles vérifiables** (fonctions, périmètre, prix, limites) sont plus citables que les formules vagues. Le même principe que la règle de vérité de `redaction-marketing`.

## 3. Hypothèses non validées (ne pas traiter comme règles)

- **Fichier `llms.txt`** (liste d'URLs et de résumés destinée aux modèles) : son utilité pour la citation n'est pas établie. Coût faible ; à tester seulement si l'équipe accepte l'incertitude.
- **Citations tierces** (annuaires, comparateurs, presse spécialisée, pages de profil) : l'hypothèse est qu'un moteur qui cite un produit s'appuie aussi sur ce que disent des tiers. Non mesuré.
- **Format « question / réponse » dans les titres** : l'hypothèse est un gain de citation. Non mesuré ; le format reste utile pour les lecteurs humains.
- **Fraîcheur** : l'hypothèse est qu'une date de mise à jour réelle et récente aide. Non mesuré. Ne jamais modifier une date sans modification réelle du contenu.
- **Textes optimisés « pour les IA »** (phrases-appâts, bourrage de mots-clés, texte caché) : à proscrire. Risque de sanction, pas une hypothèse de gain.

## 4. Mesure

- Il n'existe pas de tableau de bord fiable et public des citations IA pour un site donné. Ne pas affirmer de « part de voix IA » sans méthode.
- Méthode minimale et honnête : une liste fixe de requêtes (formulées comme un client), exécutée à date fixe, avec les réponses archivées (texte intégral, date, outil, pays de l'outil), et le constat brut : cité ou non, dans quelle formulation.
- Répéter dans le temps ; ne rien conclure d'une seule exécution. Les résultats varient d'un jour à l'autre et d'un compte à l'autre.
- Compléter par Search Console (requêtes et pages qui progressent) quand les aperçus IA y apparaissent ; ne pas supposer qu'ils y sont séparés.

## 5. Ce qu'on peut faire sans risque

1. Pages publiques lisibles sans JS, avec un H1 et une réponse courte en tête de chaque section.
2. FAQ visible, réponses vraies, identiques au balisage.
3. Descriptions produit qui disent exactement ce que fait le produit et ce qu'il ne fait pas encore.
4. Une page « à propos » et une page de contact avec des informations réelles (sans inventer d'adresse, d'immatriculation ou de certification).
5. Fiches sur les annuaires et profils que l'entreprise gère déjà, avec les mêmes informations que le site.
6. Mesure par requêtes fixes archivées (section 4).

## 6. À ne pas faire

- Inventer des avis, des notes, des certifications, des chiffres d'usage ou des témoignages pour « nourrir » un moteur.
- Créer des dizaines de pages quasi identiques (ville, variante) pour couvrir des requêtes.
- Publier du texte généré sans relecture factuelle ligne à ligne.
- Affirmer une conformité (fiscale, légale, sécuritaire) non validée par un expert ou un document.
- Cacher du texte pour les robots (écart entre contenu servi aux robots et aux humains).

## 7. Pièges connus

1. **Contenu uniquement rendu côté client** : la page est jolie pour un humain, vide pour un robot qui ne lit pas le JS. Parade : test HTML brut (`seo-technique`, section 3).
2. **Balisage plus riche que le texte** : une FAQ en JSON-LD qui n'existe pas à l'écran. Parade : même source pour le rendu et le balisage.
3. **Statistique ou chiffre repris d'un article sans source** : le texte paraît sérieux et ne résiste pas à une vérification. Parade : aucun chiffre sans lien vers la source et sa date.

## 8. Statut de ce skill

- Sections 1, 2, 5, 6 : pratiques générales cohérentes avec le SEO technique ; à appliquer.
- Section 3 : hypothèses. Ne pas les présenter comme acquises dans un livrable client.
- Section 4 : méthode, pas de résultat. Aucun résultat chiffré ne doit être écrit tant qu'une mesure archivée n'existe pas.

## Checklist

- [ ] Contenu clé présent dans le HTML brut.
- [ ] Réponse directe en tête de chaque section importante.
- [ ] FAQ visible = FAQ balisée.
- [ ] Date de mise à jour réelle.
- [ ] Aucune affirmation non vérifiée, aucun chiffre sans source.
- [ ] Requêtes de mesure définies, date et réponses archivées.
