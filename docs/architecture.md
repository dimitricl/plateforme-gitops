# Architecture

```mermaid
flowchart LR
  dev[git push] --> gh[GitHub]
  subgraph ci [GitHub Actions]
    scan[Sentinelle CI] --> tests[Tests + kubeconform] --> image[Image ARM64 et x86] --> tag[Branche production]
  end
  gh --> scan
  image --> ghcr[(GHCR)]
  subgraph k3s [k3s, serveur ARM64]
    argo[Argo CD] --> demo[Démo et état, x2 chacun]
    argo --> cfd[cloudflared]
    ss[Sealed Secrets] -->|identifiants du tunnel| cfd
    cfd --> demo
  end
  subgraph labo [Labo, 3 VM x86 sur un PC, non public]
    demo2[Démo x2]
  end
  rancher[Rancher, VM à part] -.->|affiche et gère| labo
  argo -->|compte limité à l'espace demo| demo2
  argo -->|lit toutes les 15 s| gh
  demo -.->|télécharge l'image| ghcr
  demo2 -.-> ghcr
  user[Visiteur] --> cf[Cloudflare] --> cfd
```

## Choix

| Choix | Raison |
|---|---|
| Argo CD suit `production`, pas `main` | Seul un commit qui a passé toute la CI est déployé, manifestes compris |
| Le cluster lit Git, GitHub n'atteint jamais le serveur | Aucun identifiant du serveur chez GitHub, aucun port ouvert |
| Ansible pose le socle, Argo CD déploie les applications | Les définitions de ressources (CRD) et les droits demandent un administrateur ; un `git push` ne doit pas pouvoir les élargir |
| Argo CD en mode « namespace » | Aucun ClusterRole : il ne voit que `argocd`, `cloudflared` et les espaces des sites |
| Labo relié par un compte limité à `demo` | Le jeton d'Argo CD ne donne rien d'autre sur le labo ; il n'est pas dans Git |
| Rancher ne gère que le labo | Il prend tous les droits sur un cluster importé et y ajoute un webhook dont dépend la création des pods |
| Droits de Sealed Secrets réécrits | Ceux d'origine permettent de lire tous les Secrets du cluster |
| Pas de Traefik | Le tunnel va directement vers le Service de chaque site |
| Deux tunnels, remplacés un par un | L'autre garde le site en ligne ; le quota de 2 pods interdit d'en lancer un troisième |
| Documentation seule : ni image, ni déploiement | La comparaison se fait avec la version déployée : un commit dont le déploiement a échoué n'est pas oublié |
| Alertes envoyées par Argo CD, pas par la CI | Cloudflare bloque les machines de GitHub ; Argo CD voit l'état réel des pods |
| `prune` désactivé | Une suppression dans Git ne supprime rien dans le cluster tant que ce n'est pas voulu |

## Isolation

- Chaque espace de noms a un quota, des limites par défaut, et refuse NodePort et LoadBalancer.
- Le trafic réseau est fermé par défaut. Les sites ne peuvent rien appeler, et seul le tunnel peut les appeler.
- Aucun accès vers les autres espaces de noms ni vers les réseaux privés, sauf l'API Kubernetes pour Argo CD et
  Sealed Secrets, et l'API du labo pour Argo CD.
- Tous les pods tournent sans root, sans droits supplémentaires.
