# Budget de ressources

Le cluster est partagé avec une application existante, dont la capacité maximale doit rester garantie. Règle : la
plateforme tient dans le reste, avec 10 % de marge.

Tous les pods réunis ne peuvent pas dépasser 10661 Mi et 3 CPU (`system-reserved` de k3s). Le reste du serveur est
réservé aux sites en production, qui tournent hors de k3s.

| | Mémoire (limits, Mi) | CPU (requests, m) |
|---|---|---|
| Plafond des pods | 10661 | 3000 |
| Application existante, au maximum | -7168 | -2000 |
| Pods système (mémoire mesurée, CPU réservé) | -224 | -200 |
| **Reste** | **3269** | **800** |
| Utilisable avec 10 % de marge | 2942 | 720 |
| **Plafond de la plateforme (quotas)** | **2368** | **400** |

La mémoire est comptée en limits : l'application existante doit pouvoir utiliser tout son maximum.

Avec l'ancien plafond (7589 Mi), il ne restait que 197 Mi : ni Argo CD ni Flux ne tenaient. Il a été relevé avant
l'installation, avec un seul redémarrage de k3s. Prometheus et Grafana ont été écartés : le serveur et les sites sont
déjà surveillés par Beszel et Uptime Kuma.

**À surveiller (29 décembre 2026)** : l'application existante a depuis un espace de plus, pour des sites PHP, avec un quota de 2560 Mi et
500m. Il est vide et n'est pas compté ci-dessus. S'il se remplissait, il manquerait 1659 Mi et 100m, et son maximum ne serait plus garanti.
