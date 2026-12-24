# plateforme-gitops

Un `git push` contrôle, construit et déploie un site sur k3s avec Argo CD, sur un serveur ARM64 qui héberge déjà
d'autres sites en production.

Démo : https://demo.claverie.tech

## En 2 minutes

1. **Contrôle** : [Sentinelle CI](https://github.com/dimitricl/sentinelle-ci) cherche secrets, erreurs de Dockerfile et
   dépendances vulnérables. S'il échoue, rien n'est construit.
2. **Tests** : tests unitaires, puis validation des manifestes avec kubeconform.
3. **Image** : construite pour ARM64, publiée sur GHCR avec le SHA du commit comme tag.
4. **Tag** : la CI écrit ce SHA dans [apps/demo/k8s/kustomization.yaml](apps/demo/k8s/kustomization.yaml).
5. **Déploiement** : Argo CD, dans le cluster, lit Git et applique le changement. GitHub n'a aucun accès au serveur.

Revenir en arrière, c'est `git revert`.

## Dépôt

| Dossier | Contenu |
|---|---|
| `ansible/` | Vérification de k3s, espaces de noms, quotas, installation du socle, retrait |
| `clusters/oracle/` | Projets et applications Argo CD (app of apps) |
| `platform/` | Argo CD, Sealed Secrets, cloudflared |
| `apps/demo/` | Code, tests, Dockerfile et manifestes de la démo |
| `docs/` | [Architecture](docs/architecture.md), [exploitation](docs/exploitation.md), [budget](docs/budget.md) |

## Sécurité

- Aucun port public ouvert : la démo passe par un tunnel Cloudflare dédié.
- Argo CD et Sealed Secrets n'ont de droits que sur les espaces de noms du projet.
- Les secrets sont chiffrés avant d'entrer dans Git.
- Actions tierces épinglées par SHA, droits minimaux par job.

## Limites

Un seul serveur, donc pas de haute disponibilité.
