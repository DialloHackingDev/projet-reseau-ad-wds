# Windows Server 2022 : Active Directory, DHCP, NAT & déploiement WDS

Travaux pratiques d'administration réseau réalisés en groupe (**Groupe 8**) à l'**Université de Labé**, Faculté des Sciences et Techniques, Département MIAGE, Licence 3.
Enseignant : Dr Kossi Kuma KATAKPE · Année universitaire 2026.

Le projet met en place l'infrastructure réseau d'une petite entreprise fictive sous Windows Server 2022, entièrement virtualisée avec VMware Workstation. Le service spécifique attribué au groupe est le **déploiement de Windows par le réseau (WDS / PXE)**.

## Objectifs

**Socle commun**
- Installer Windows Server 2022 en machine virtuelle (nom de serveur, IP statique)
- Déployer Active Directory (AD DS) et DNS : domaine `groupe8.local`, unités d'organisation, groupes, utilisateurs, zone de recherche inversée
- Configurer un serveur DHCP (étendue, plage d'exclusion, options)
- Partager l'accès Internet avec le NAT (rôle Accès à distance / RRAS)
- Joindre un client Windows 10 au domaine

**Service spécifique : WDS**
- Installer le rôle Windows Deployment Services
- Configurer le démarrage PXE
- Ajouter une image de démarrage (`boot.wim`) et une image d'installation (`install.wim`)
- Installer un poste vierge par le réseau

## Architecture

![Schéma du réseau](images/01-schema-reseau.png)

Le serveur possède deux cartes réseau : `Ethernet0` (vmnet8, NAT VMware) donne accès à Internet, `Ethernet1` (vmnet1) dessert le réseau interne. Le serveur fait le routage NAT entre les deux.

| Machine | Rôle | Ressources | Réseau | Adresse IP |
|---------|------|------------|--------|------------|
| **SRV-G8** | Contrôleur de domaine, DNS, DHCP, NAT, WDS | 3,5 Go RAM, 4 CPU, disque 50 Go | vmnet8 + vmnet1 | Eth0 : DHCP (NAT) · Eth1 : `192.168.10.5/24` |
| **PC-G81** | Client Windows 10 joint au domaine | 1 Go RAM, 2 CPU | vmnet1 | `192.168.10.40/24` |
| **Client PXE** | Poste installé par WDS | 1 Go RAM, 2 CPU, disque 30 Go | vmnet1 | DHCP (`.50` à `.150`) |

### Plan d'adressage

| Paramètre | Valeur |
|-----------|--------|
| Réseau interne (vmnet1) | `192.168.10.0/24` |
| Réseau externe (vmnet8, NAT) | `192.168.151.0/24` |
| Passerelle et DNS | `192.168.10.5` |
| Étendue DHCP | `192.168.10.50` – `192.168.10.150` |
| Plage d'exclusion | `192.168.10.70` – `192.168.10.90` |
| Zone inversée | `10.168.192.in-addr.arpa` |
| Domaine / NetBIOS | `groupe8.local` / `GROUPE8` |

### Structure Active Directory

```
groupe8.local
└── GROUPE 8
    ├── GRH        → groupe GRH        → amadou.diallo
    ├── DIRECTION  → groupe DIRECTION  → moussa.camara
    └── IT         → groupe IT         → fatoumata.konde
```

## Aperçu

| Active Directory | DHCP |
|:---:|:---:|
| ![OU](images/02-ad-unites-organisation.jpg) | ![DHCP](images/03-dhcp-etendue.jpg) |
| **Client joint au domaine** | **Accès Internet via NAT** |
| ![Domaine](images/04-client-joint-domaine.jpg) | ![NAT](images/05-client-internet-nat.jpg) |
| **WDS : boot PXE (boot.wim)** | **WDS : installation en cours** |
| ![PXE](images/06-wds-pxe-boot-wim.jpg) | ![Install](images/07-wds-installation.jpg) |

## Fonctionnement de WDS

1. Le client démarre en **PXE** et obtient une adresse IP du serveur DHCP.
2. Il télécharge `\Boot\x64\Images\boot.wim` depuis `192.168.10.5`.
3. Il s'authentifie auprès de `SRV-G8.groupe8.local` avec un compte du domaine.
4. Il choisit l'image **Windows 10 Pro** (`install.wim`) et l'installation se déroule.

Configuration retenue : serveur intégré à AD, dossier `E:\RemoteInstall`, option DHCP proxy (DHCP et WDS sur la même machine), réponse à tous les clients connus et inconnus. Les tests sont faits sur le réseau isolé vmnet1 pour ne pas perturber le DHCP de la salle.

## Tests de validation

| Test | Résultat |
|------|----------|
| Ping client → serveur | 4 paquets reçus, 0 % de perte |
| Ping serveur → client | Échec, puis succès après désactivation du pare-feu client |
| Jonction au domaine | Message de bienvenue dans `groupe8.local` |
| Session de domaine | Connexion réussie avec `amadou.diallo` |
| Accès Internet via NAT | Ping vers google.com : 0 % de perte |
| Boot PXE | Adresse DHCP obtenue, `boot.wim` chargé |
| Installation WDS | Windows 10 Pro installé par le réseau |

## Difficultés rencontrées

| Problème | Cause | Solution |
|----------|-------|----------|
| Le serveur ne pingue pas le client | Le pare-feu Windows du client bloque l'ICMP entrant | Désactivation du pare-feu du client |
| Avertissement « le service n'a pas répondu assez vite » (WDS) | Démarrage lent du service sur la VM | Le service a bien démarré, le PXE fonctionne |

## Structure du dépôt

```
.
├── README.md
├── docs/        Rapport complet du TP (.docx)
├── scripts/     Creation_AD_Groupe8.ps1
├── captures/    Captures réseau (DHCP, PXE/TFTP)
└── images/      Schéma réseau et captures d'écran
```

## Script PowerShell

`scripts/Creation_AD_Groupe8.ps1` crée l'OU `GROUPE 8`, les sous-OU `GRH`, `DIRECTION` et `IT`, les trois groupes de sécurité globaux et les trois utilisateurs (chacun ajouté au groupe de son service).

- Le mot de passe initial est **demandé au clavier**, il n'est jamais écrit dans le script.
- Le script est **idempotent** : les objets déjà présents sont ignorés.

Exécution sur `SRV-G8`, dans PowerShell lancé en administrateur :

```powershell
.\Creation_AD_Groupe8.ps1
```

## Machines virtuelles

Les disques virtuels (`.vmdk`) pèsent plusieurs Go et ne sont pas versionnés. Pour reproduire le labo, suivre la section 4 du rapport (`docs/`), ou télécharger les VM ici : *(lien Google Drive / MEGA à ajouter)*.

## Technologies

Windows Server 2022 · Windows 10 · Active Directory · DNS · DHCP · RRAS/NAT · WDS (PXE) · PowerShell · VMware Workstation · Wireshark

## Auteurs

Groupe 8, Licence 3 MIAGE, Université de Labé

- *Prénom NOM*
- *Prénom NOM*
- *Prénom NOM*
- *Prénom NOM*
- *Prénom NOM*
- *Prénom NOM*
