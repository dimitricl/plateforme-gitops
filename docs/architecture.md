# Architecture

```mermaid
flowchart LR
  dev[git push] --> gh[GitHub]
  subgraph ci [GitHub Actions]
    scan[Sentinelle CI] --> tests[Tests + kubeconform] --> image[Image ARM64] --> tag[Branche production]
  end
  gh --> scan
  image --> ghcr[(GHCR)]
  subgraph k3s [k3s, serveur ARM64]
    argo[Argo CD] --> demo[Démo x2]
    argo --> cfd[cloudflared]
    ss[Sealed Secrets] -->|identifiants du tunnel| cfd
    cfd --> demo
  end
  argo -->|lit toutes les 60 s| gh
  demo -.->|télécharge l'image| ghcr
  user[Visiteur] --> cf[Cloudflare] --> cfd
```

## Choix

| Choix | Raison |
|---|---|
| Argo CD suit `production`, pas `main` | Seul un commit qui a passé toute la CI est déployé, manifestes compris |
| Le cluster lit Git, GitHub n'atteint jamais le serveur | Aucun identifiant du serveur chez GitHub, aucun port ouvert |
| Ansible pose le socle, Argo CD déploie les applications | Les définitions de ressources (CRD) et les droits demandent un administrateur ; un `git push` ne doit pas pouvoir les élargir |
| Argo CD en mode « namespace » | Aucun ClusterRole : il ne voit que `argocd`, `cloudflared` et `demo` |
| Droits de Sealed Secrets réécrits | Ceux d'origine permettent de lire tous les Secrets du cluster |
| Pas de Traefik | Une seule application : le tunnel va directement vers son Service |
| `prune` désactivé | Une suppression dans Git ne supprime rien dans le cluster tant que ce n'est pas voulu |

## Isolation

- Chaque espace de noms a un quota, des limites par défaut, et refuse NodePort et LoadBalancer.
- Le trafic réseau est fermé par défaut. La démo ne peut rien appeler, et seul le tunnel peut l'appeler.
- Aucun accès vers les autres espaces de noms ni vers les réseaux privés, sauf l'API Kubernetes pour Argo CD et
  Sealed Secrets.
- Tous les pods tournent sans root, sans droits supplémentaires.
