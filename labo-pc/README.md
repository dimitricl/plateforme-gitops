# Labo k3s sur le PC

Trois VM Hyper-V sur un PC Windows 11 Pro, réunies en un cluster k3s : 1 serveur et 2 agents.

| VM | Adresse | Rôle |
|---|---|---|
| `labo-k3s-1` | 10.99.0.11 | serveur k3s, et machine d'où l'on lance Ansible |
| `labo-k3s-2` | 10.99.0.12 | agent |
| `labo-k3s-3` | 10.99.0.13 | agent |

Chacune : Ubuntu Server 24.04, 4 Go de mémoire fixe, 2 vCPU, disque de 40 Go qui grossit à l'usage.

Chaque VM a deux cartes réseau : une pour Internet (le « Default Switch » de Hyper-V, qui marche en Ethernet comme en
Wi-Fi), une avec l'adresse fixe ci-dessus, joignable seulement depuis le PC. Rien n'est exposé.

> **État : jamais lancé en réel.** La syntaxe et la logique ont été vérifiées sans Hyper-V ni VM.

## Avant de commencer

- Windows 11 Pro, virtualisation activée dans le BIOS, Hyper-V activé.
- **16 Go de mémoire libre** (12 pour les VM, 4 pour Windows) et 60 Go de disque (125 conseillés).
- Tant que le labo tourne, il reste peu de mémoire pour d'autres VM : l'arrêter quand il ne sert pas.

« **PC** » veut dire PowerShell **en administrateur** (menu Démarrer, taper `powershell`, clic droit, « Exécuter en tant
qu'administrateur »). « **labo-k3s-1** » veut dire dans la VM, après `ssh`.

## 1. Copier ce dossier sur le PC

**PC :**

```powershell
cd $HOME
scp -r -P PORT UTILISATEUR@SERVEUR:src/plateforme-gitops/labo-pc .
cd labo-pc
```

Résultat attendu : `dir` montre `creer-vm.ps1`, `README.md` et le dossier `ansible`.

## 2. Créer les VM

**PC**, dans le dossier `labo-pc` :

```powershell
powershell -ExecutionPolicy Bypass -File .\creer-vm.ps1
```

Le script vérifie tout, demande où stocker les disques, télécharge Ubuntu (environ 3 Go), puis ouvre trois fenêtres. Dans
**chaque** fenêtre, à la question `Continue with autoinstall? (yes|no)`, taper `yes` puis Entrée (le clavier est encore
en anglais, mais ces trois lettres sont au même endroit). La question peut être noyée dans d'autres messages : appuyer sur Entrée
la fait réapparaître.

L'installation continue seule et se termine par un redémarrage. Si une fenêtre demande de retirer le disque
d'installation, appuyer sur Entrée.

Résultat attendu : chaque fenêtre affiche `labo-k3s-1 login:` (2 et 3 pour les autres). Il n'y a **pas de mot de passe** :
on entre seulement par SSH, avec la clé créée par le script dans `C:\Users\VOTRE_NOM\.ssh\mini-cloud-labo`.

Si le script s'arrête sur un message rouge avant « Création de... », aucune VM n'a été créée : corriger, relancer. Après, passer par
`supprimer-vm.ps1` avant de relancer.

## 3. Préparer le serveur du labo

**PC :**

```powershell
$cle = "$HOME\.ssh\mini-cloud-labo"
scp -i $cle -o StrictHostKeyChecking=accept-new $cle labo@10.99.0.11:.ssh/
scp -i $cle -r ansible labo@10.99.0.11:
ssh -i $cle labo@10.99.0.11
```

Résultat attendu : l'invite devient `labo@labo-k3s-1:~$`.

**labo-k3s-1 :**

```sh
chmod 600 ~/.ssh/mini-cloud-labo
chmod -R go-w ~/ansible   # sinon Ansible ignore son fichier de réglages
sudo apt update && sudo apt install -y ansible-core
cd ~/ansible
cp inventory.example.yml inventory.yml
ansible all -m ping
```

Résultat attendu : trois fois `SUCCESS` et `"ping": "pong"`.

## 4. Installer k3s

**labo-k3s-1**, dans `~/ansible` :

```sh
ansible-playbook k3s.yml
```

Résultat attendu, à la fin : trois lignes `Ready` en version `v1.37.3+k3s1`, et `failed=0` partout. On peut relancer la commande
sans risque. Pour revoir l'état plus tard :

```sh
sudo k3s kubectl get nodes
sudo k3s kubectl get pods -A
```

## Au quotidien

**PC**, dans `labo-pc` :

```powershell
powershell -ExecutionPolicy Bypass -File .\arreter-vm.ps1
powershell -ExecutionPolicy Bypass -File .\demarrer-vm.ps1
```

Les VM ne démarrent pas avec Windows. Garder l'ISO à sa place : les VM y sont attachées.

## Revenir en arrière

| Pour annuler | Où | Commande |
|---|---|---|
| k3s seulement | labo-k3s-1, dans `~/ansible` | `ansible-playbook retirer-k3s.yml` |
| Les VM, leurs disques et leur réseau | PC, dans `labo-pc` | `powershell -ExecutionPolicy Bypass -File .\supprimer-vm.ps1` |
| L'ISO | PC | supprimer le dossier `labo-k3s` choisi à la création |
| La clé | PC | supprimer les deux fichiers `mini-cloud-labo` dans `.ssh` |

La suppression demande une confirmation et ne touche qu'aux trois VM du labo. Avant de recréer les VM, oublier leurs anciennes
empreintes, sinon SSH refusera de se connecter : `ssh-keygen -R 10.99.0.11` sur le PC.

## En cas de problème

| Symptôme | Piste |
|---|---|
| Pas de question `autoinstall`, un menu de langue à la place | Le disque de réponses n'a pas été lu : ne pas installer à la main, supprimer et signaler |
| `ssh` ne répond pas sur 10.99.0.11 | L'installation n'est pas finie, ou la VM est arrêtée |
| Une VM n'a pas Internet | Redémarrer le PC : le « Default Switch » se bloque parfois après un changement de réseau |
| `This is not the expected lab VM` | L'inventaire ne correspond pas à la machine : rien n'a été modifié |

## Choix

- **k3s v1.37.3+k3s1** : la version du cluster de production. SUSE certifie k3s 1.35 à 1.37 pour
  [Rancher 2.16.1](https://www.suse.com/suse-rancher/support-matrix/all-supported-versions/rancher-v2-16-1/), serveur et clusters importés.
  La version stable communautaire est la 2.16.0 : elle n'a pas de page de matrice, mais
  [ses notes](https://github.com/rancher/rancher/releases/tag/v2.16.0) annoncent Kubernetes 1.37 et son chart Helm accepte tout ce qui précède 1.38.
- **Pas de réseau NAT dédié** : cloud-hybrid a déjà le sien et refuse de fonctionner avec un second.
- **Traefik et ServiceLB désactivés**, comme en production : la démo se comporte de la même façon des deux côtés.
- **La clé du labo n'a pas de phrase secrète** et se trouve aussi sur `labo-k3s-1` : ne l'utiliser nulle part ailleurs.
