# plateforme-gitops

Un `git push` contrôle, construit et déploie un site sur k3s avec Argo CD, sur un serveur ARM64 qui héberge déjà
d'autres sites en production.

Démo : https://demo.claverie.tech · État : https://etat.claverie.tech ([dépôt](https://github.com/dimitricl/gitops-etat), ajouté avec la commande ci-dessous)

## En 2 minutes

1. **Contrôle** : [Sentinelle CI](https://github.com/dimitricl/sentinelle-ci) cherche secrets, erreurs de Dockerfile et
   dépendances vulnérables. S'il échoue, rien n'est construit.
2. **Tests** : tests unitaires, puis validation des manifestes avec kubeconform.
3. **Image** (sauf si seule la documentation change) : construite pour ARM64 (serveur) et x86 (labo), publiée sur GHCR avec le SHA du commit comme tag.
4. **Publication** : la CI copie le commit testé, avec ce SHA, dans la branche `production`.
5. **Déploiement** : Argo CD, dans le cluster, suit cette branche et applique le changement. GitHub n'a aucun accès au serveur.

La démo part aussi sur un second cluster, un [labo de trois VM](labo-pc/README.md) vu dans Rancher. Il n'est pas public.

Revenir en arrière, c'est `git revert`.

Mesuré : 51 à 87 s entre le `git push` et la mise en ligne, sans requête perdue ([preuves](docs/preuves.md)).

## Ajouter un site

Un dépôt créé depuis [gitops-modele](https://github.com/dimitricl/gitops-modele), puis `scripts/new-project`
([étapes](docs/exploitation.md#ajouter-un-projet)). Pour un autre serveur : [adapter](docs/adapter.md).

## Dépôt

| Dossier | Contenu |
|---|---|
| `ansible/` | Vérification de k3s, espaces de noms, quotas, installation du socle, retrait |
| `clusters/oracle/` | Projets et applications Argo CD (app of apps) |
| `platform/` | Argo CD, Sealed Secrets, cloudflared |
| `apps/demo/` | Code, tests, Dockerfile et manifestes de la démo |
| `labo-pc/` | Cluster k3s de labo : trois VM sur un PC Windows ([étapes](labo-pc/README.md)) |
| `scripts/` | Validation des manifestes, ajout d'un projet en une commande |
| `docs/` | [Architecture](docs/architecture.md), [exploitation](docs/exploitation.md), [budget](docs/budget.md), [preuves](docs/preuves.md) |

## Sécurité

- Aucun port public ouvert : la démo passe par un tunnel Cloudflare dédié.
- Argo CD et Sealed Secrets n'ont de droits que sur les espaces de noms du projet.
- Les secrets sont chiffrés avant d'entrer dans Git.
- Actions tierces épinglées par SHA, droits minimaux par job.

## Limites

- Un seul serveur public, donc pas de haute disponibilité : le labo a sa copie de la démo, mais ne prend pas le relais.
- La CI ne vérifie pas que le site affiche la nouvelle version : Cloudflare bloque les machines de GitHub
  ([preuves](docs/preuves.md)). C'est Argo CD qui alerte si un déploiement bloque ([alertes](docs/exploitation.md#alertes)).
- `production` ne peut être ni supprimée ni réécrite, mais le propriétaire peut encore y pousser sans passer par la CI
  ([détail](docs/exploitation.md#branche-production)).
