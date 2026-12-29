# Labo k3s sur le PC

Trois VM du panel cloud-hybrid (sur un PC Windows, Hyper-V) réunies en un cluster k3s : 1 serveur et 2 agents.

| VM | Rôle |
|---|---|
| `labo-1` | serveur k3s, et machine d'où l'on lance Ansible |
| `labo-2`, `labo-3` | agents |

> **État : installé pour la première fois le 29 décembre 2026**, 3 nœuds `Ready`. Le retrait (`retirer-k3s.yml`) n'a pas encore été essayé.

## 1. Créer les VM

Dans le panel : 3 VM **Ubuntu 24.04**, 2 vCPU, 4 Go de RAM, 20 Go de disque. Pas de réseau privé : les VM d'un même
propriétaire se voient déjà. Il faut 16 Go de mémoire libre sur le PC (12 pour les VM, 4 pour Windows).

Dans la suite, remplacer `IP1`, `IP2`, `IP3` par leurs adresses `10.77.0.x`.

## 2. Autoriser labo-1 à joindre les deux autres

Depuis ton ordinateur (PowerShell ou Terminal), celui dont la clé SSH est dans le panel. Répondre `yes` à la première connexion :

```sh
ssh cloud@IP1 "ssh-keygen -q -t ed25519 -N '' -C labo-1 -f .ssh/id_ed25519"
ssh cloud@IP1 "cat .ssh/id_ed25519.pub" | ssh cloud@IP2 "tr -d '\r' >> .ssh/authorized_keys"
ssh cloud@IP1 "cat .ssh/id_ed25519.pub" | ssh cloud@IP3 "tr -d '\r' >> .ssh/authorized_keys"
```

Résultat attendu : aucun message d'erreur. Cette clé n'ouvre que le labo ; ta clé personnelle ne quitte pas ton ordinateur.

## 3. Copier le playbook

```sh
scp -r -P PORT UTILISATEUR@SERVEUR:src/plateforme-gitops/labo-pc/ansible labo-ansible
scp -r labo-ansible cloud@IP1:
ssh cloud@IP1
```

Résultat attendu : l'invite devient `cloud@hcp-…:~$`. Tout ce qui suit se tape dans cette VM.

## 4. Vérifier, puis installer k3s

```sh
sudo apt update && sudo apt install -y ansible-core
chmod -R go-w ~/labo-ansible   # sinon Ansible ignore son fichier de réglages
cd ~/labo-ansible
ls inventory.yml               # absent : cp inventory.example.yml inventory.yml, puis y mettre les vrais noms et adresses
ansible all -m ping
ansible all -a "df -h /"
```

Résultat attendu : trois fois `"ping": "pong"`, puis des disques d'environ 20 Go. Ensuite :

```sh
ansible-playbook k3s.yml
```

Résultat attendu, à la fin : trois lignes `Ready` en version `v1.37.3+k3s1`, et `failed=0` partout. On peut relancer la
commande sans risque. Pour revoir l'état plus tard :

```sh
sudo k3s kubectl get nodes
sudo k3s kubectl get pods -A
```

## Au quotidien

Arrêter et démarrer les 3 VM depuis le panel. Le cluster repart seul.

## Revenir en arrière

| Pour annuler | Où | Comment |
|---|---|---|
| k3s seulement | labo-1, dans `~/labo-ansible` | `ansible-playbook retirer-k3s.yml` |
| Tout | panel | supprimer les 3 VM |

## En cas de problème

| Symptôme | Piste |
|---|---|
| `Permission denied (publickey)` sur IP1 | La clé de cet ordinateur n'était pas dans le panel à la création : page **Options** de la VM, **Clés SSH**, **Ajouter** |
| `ping` échoue sur un agent | Refaire l'étape 2 |
| `This is not the expected lab VM` | L'inventaire ne correspond pas à la machine : rien n'a été modifié |

## Choix

- **k3s v1.37.3+k3s1** : la version du cluster de production. SUSE certifie k3s 1.35 à 1.37 pour
  [Rancher 2.16.1](https://www.suse.com/suse-rancher/support-matrix/all-supported-versions/rancher-v2-16-1/), serveur et clusters importés.
  La version stable communautaire est la 2.16.0 : elle n'a pas de page de matrice, mais
  [ses notes](https://github.com/rancher/rancher/releases/tag/v2.16.0) annoncent Kubernetes 1.37 et son chart Helm accepte tout ce qui précède 1.38.
- **Réseau des pods en VXLAN** (réglage par défaut de k3s) : le commutateur du panel ne laisse passer que les adresses des VM.
- **Traefik et ServiceLB désactivés**, comme en production : la démo se comporte de la même façon des deux côtés.
- **Limite connue** : le panel interdit aux VM de joindre Tailscale. À régler avant d'y brancher Rancher.
