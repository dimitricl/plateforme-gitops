# Preuves

Mesures du 25 décembre 2026, sur la démo uniquement. Pendant chaque essai, une requête par seconde environ partait vers
https://demo.claverie.tech.

| Essai | Résultat |
|---|---|
| Modifier le texte et pousser | En ligne après **128 s**, 108 requêtes, 0 échec |
| Revenir en arrière avec `git revert` | En ligne après **133 s**, 112 requêtes, 0 échec |
| Pousser un faux mot de passe sur une branche | [Sentinelle CI échoue](https://github.com/dimitricl/plateforme-gitops/actions/runs/51689452749) ; tests, image et déploiement ne démarrent pas |
| Pousser un test en échec et un manifeste modifié sur `main` | [La CI s'arrête aux tests](https://github.com/dimitricl/plateforme-gitops/actions/runs/51692354834) ; branche `production` et cluster inchangés |
| Supprimer un pod | De nouveau 2 pods prêts après **3,5 s**, 231 requêtes, 0 échec |

Le délai comprend la CI (environ 70 s), la lecture de Git par Argo CD (toutes les 60 s environ) et le remplacement des
pods. Autres mises en ligne de la soirée : 96, 148 et 183 s.

## Consommation réelle

| | Mémoire | CPU |
|---|---|---|
| Plateforme et démo, au repos | 203 Mi | 11m |
| Plafond imposé par les quotas | 2176 Mi | 370m réservés |
| Reste garanti pour l'application existante | 8259 Mi, pour 7168 nécessaires | 2430m, pour 2000m nécessaires |

## Isolation vérifiée

- Depuis la démo : Internet, DNS, API Kubernetes, Argo CD, SSH du serveur et réseaux de l'application existante sont tous
  bloqués.
- Depuis Argo CD : GitHub et l'API Kubernetes seulement.
- Le tunnel ne connaît que `demo.claverie.tech` et répond 404 au reste. Aucun Service n'est exposé hors du cluster.
- Les sites déjà en production ont répondu de la même façon après chaque étape.

## Problèmes trouvés en route

| Problème | Correction |
|---|---|
| Argo CD suivait `main` : un manifeste modifié était appliqué même si la CI échouait | Il suit la branche `production`, que seule la CI met à jour |
| La démo ignorait SIGTERM : chaque pod mettait 30 s à s'arrêter | Arrêt propre sur SIGTERM |
| La validation a échoué sur un téléchargement passager | Trois essais avant l'échec |
| Un premier essai de suppression de pod a eu lieu pendant un déploiement, donc sans valeur | Refait sur un état stable |
