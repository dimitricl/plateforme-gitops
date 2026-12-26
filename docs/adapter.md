# Adapter à ton serveur

Ce dépôt est écrit pour un serveur précis. Pour un autre, il faut un k3s déjà installé, un domaine chez Cloudflare et une
machine ARM64 (sinon, changer `platforms` et `runs-on` dans la CI). Pour un simple hébergement sans apprendre Kubernetes,
Coolify, Dokku ou Kamal seront plus rapides.

Ces étapes sont déduites du dépôt : elles n'ont pas été rejouées en entier sur un second serveur.

| À changer | Où |
|---|---|
| Alias SSH `oracle` | `ansible/inventory.yml`, `ansible/*.yml` et `~/.ssh/config` |
| Version de k3s | `ansible/roles/k3s_namespaces/defaults/main.yml`, `scripts/validate.sh`, CI |
| Adresse du dépôt Git | `clusters/oracle/` (toutes les lignes `repoURL` et `sourceRepos`) |
| Nom de l'image | `.github/workflows/deploy.yml`, `apps/demo/Dockerfile`, `apps/demo/k8s/` |
| Domaine et tunnel | `platform/cloudflared/config.yaml` |
| Identifiants du tunnel | `platform/cloudflared/sealed-credentials.yaml`, à chiffrer avec la clé du nouveau cluster ([méthode](exploitation.md#chiffrer-un-secret)) |
| Plafonds de mémoire et de processeur | `ansible/roles/k3s_namespaces/defaults/main.yml`, [budget](budget.md) et le maximum dans `scripts/new-project` |
| Alertes Telegram | Le secret décrit dans [Alertes](exploitation.md#alertes) |

Ordre : créer le tunnel, changer ces valeurs, lancer `site.yml`, installer Sealed Secrets, chiffrer les identifiants du
tunnel, pousser pour créer l'image et la branche `production`, puis lancer `platform.yml` en entier.
