# Preuves

Mesures du 25 décembre 2026, sur la démo uniquement. Pendant chaque essai, une requête par seconde environ partait vers
https://demo.claverie.tech. Le rechargement du tunnel et l'alerte ont été mesurés le 26 décembre depuis le serveur, à 8 requêtes par
seconde (2 pour l'alerte), car la connexion du poste perdait des requêtes, même vers un site témoin.

| Essai | Résultat |
|---|---|
| Modifier la version et pousser | En ligne après **58 s**, 46 requêtes, 0 échec |
| Revenir en arrière avec `git revert` | En ligne après **87 s**, 73 requêtes, 0 échec |
| Pousser un faux mot de passe sur une branche | [Sentinelle CI échoue](https://github.com/dimitricl/plateforme-gitops/actions/runs/51689452749) ; tests, image et déploiement ne démarrent pas |
| Pousser un test en échec et un manifeste modifié sur `main` | [La CI s'arrête aux tests](https://github.com/dimitricl/plateforme-gitops/actions/runs/51692354834) ; branche `production` et cluster inchangés |
| Recharger le tunnel, 2 pods | **0 perdue sur 318** pendant le rechargement (1194 au total), 0,06 s au plus lent ; les deux anciens pods s'arrêtent avec le code 0 |
| Ne changer que la documentation | [Contrôles faits, image et déploiement sautés](https://github.com/dimitricl/plateforme-gitops/actions/runs/51864772547) ; `production` inchangée |
| Supprimer `production` ou la réécrire de force | Refusé par GitHub (essayé sur une branche jetable soumise à la même règle) ; la CI y pousse toujours |
| Déployer un pod qui ne devient jamais prêt | Les 2 anciens pods continuent de servir ; **alerte 4 min 13 s** après le push, une seule ; message de retour à la normale 1 min 14 s après le `git revert` ; 1558 requêtes, 0 échec |
| Arrêter les 3 VM du labo (29 décembre) | Démo publique : **208 requêtes sur 208** en 7 min 20 s ; aucune alerte ; Argo CD affiche toujours `demo-labo` en « Healthy », d'après son dernier état connu |
| Arrêter une seule VM du labo (29 décembre) | La copie de l'autre VM répond toujours ; pod perdu marqué pour suppression après **5 min 01 s** (délai par défaut de Kubernetes), remplaçant démarré **15 s** plus tard sur une autre VM ; l'ancien disparaît au retour de la VM. Une première création a été refusée pendant 5 s : le webhook de Rancher ne répondait pas |
| Supprimer un pod | De nouveau 2 pods prêts après **3,5 s**, 231 requêtes, 0 échec |

## Délai de mise en ligne

| | Avant | Après |
|---|---|---|
| Du `git push` à la mise en ligne | 96 à 188 s | 51, 58, 83 et 87 s |
| CI, jusqu'à la branche `production` | 53 à 67 s | 38 à 59 s |
| Attente d'Argo CD | 61 à 118 s | 2 à 28 s |

- Argo CD lit Git toutes les 15 s au lieu de 60. Son cache de révision a la même durée : un commit peut attendre deux
  cycles.
- La CI enchaîne Sentinelle et les tests dans un seul job, et construit l'image sans installer buildx. Un test en échec
  [bloque toujours l'image et le déploiement](https://github.com/dimitricl/plateforme-gitops/actions/runs/51850828905).
- Le reste dépend de GitHub : à 87 s, la préparation de la machine et l'envoi de l'image ont pris 25 s.

## Ajout d'un projet

Une page d'état ([dépôt](https://github.com/dimitricl/gitops-etat)) a été le premier projet ajouté avec `scripts/new-project`, depuis le modèle.
Elle a été retirée le 29 décembre, car elle faisait double emploi :

- en ligne dans le cluster 88 s après le lancement de la CI, sans correction à la main des 7 fichiers ;
- démo : 1911 requêtes, aucune perdue, pendant l'ajout et le rechargement du tunnel ;
- la première CI a échoué sur un téléchargement de schémas chez GitHub : rien n'a été déployé, la relance a suffi.

## Consommation réelle

| | Mémoire | CPU |
|---|---|---|
| Plateforme et démo, au repos (2 tunnels, alertes) | 241 Mi | 37m |
| Plafond imposé par les quotas | 2368 Mi | 400m réservés |
| Reste garanti pour l'application existante | 8067 Mi, pour 7168 nécessaires | 2400m, pour 2000m nécessaires |

## Isolation vérifiée

- Depuis la démo : Internet, DNS, API Kubernetes, Argo CD, SSH du serveur et réseaux de l'application existante sont tous
  bloqués.
- Depuis Argo CD : GitHub et l'API Kubernetes seulement.
- Le tunnel ne connaît que `demo.claverie.tech`, et répond 404 au reste. Aucun Service n'est exposé hors du cluster.
- Les sites déjà en production ont répondu de la même façon après chaque étape.

## Problèmes trouvés en route

| Problème | Correction |
|---|---|
| Argo CD suivait `main` : un manifeste modifié était appliqué même si la CI échouait | Il suit la branche `production`, que seule la CI met à jour |
| La démo ignorait SIGTERM : chaque pod mettait 30 s à s'arrêter | Arrêt propre sur SIGTERM |
| La validation a échoué sur un téléchargement passager | Trois essais avant l'échec |
| Avec un seul tunnel, 1 requête perdue sur 40 pendant un rechargement | Deux tunnels, remplacés un par un |
| Un job qui cherchait la nouvelle version sur le site échouait [à tort](https://github.com/dimitricl/plateforme-gitops/actions/runs/51863387312) : Cloudflare impose un test de navigateur aux machines de GitHub (403) | Job retiré. Argo CD alerte lui-même quand un déploiement bloque |
| Un premier essai de suppression de pod a eu lieu pendant un déploiement, donc sans valeur | Refait sur un état stable |
