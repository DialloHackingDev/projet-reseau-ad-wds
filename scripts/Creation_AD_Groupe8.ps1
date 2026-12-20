<#
.SYNOPSIS
    TP Windows Server 2022 - Groupe 8 (WDS) - Université de Labé
    Création de l'arborescence Active Directory du domaine groupe8.local :
    unités d'organisation, groupes de sécurité et utilisateurs.

.DESCRIPTION
    A exécuter sur SRV-G8 (contrôleur de domaine) dans PowerShell en administrateur.
    Le script peut être relancé sans erreur : chaque objet existant est ignoré.

.EXAMPLE
    .\Creation_AD_Groupe8.ps1
    (le mot de passe initial des utilisateurs est demandé au clavier)
#>

Import-Module ActiveDirectory

# ---------- Paramètres ----------
$Domaine   = "groupe8.local"
$DN        = (Get-ADDomain).DistinguishedName          # DC=groupe8,DC=local
$OURacine  = "GROUPE 8"
$CheminRacine = "OU=$OURacine,$DN"

# Mot de passe initial saisi à l'exécution (aucun mot de passe écrit dans le script)
$MotDePasse = Read-Host "Mot de passe initial des utilisateurs" -AsSecureString

# Services (une OU + un groupe de sécurité global par service)
$Services = @("GRH", "DIRECTION", "IT")

# Utilisateurs : Prénom, Nom, identifiant, service
$Utilisateurs = @(
    @{ Prenom = "Amadou";    Nom = "DIALLO"; Login = "amadou.diallo";    Service = "GRH"       },
    @{ Prenom = "Moussa";    Nom = "CAMARA"; Login = "moussa.camara";    Service = "DIRECTION" },
    @{ Prenom = "Fatoumata"; Nom = "KONDE";  Login = "fatoumata.konde";  Service = "IT"        }
)

# ---------- 1. OU racine ----------
if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$OURacine'" -SearchBase $DN -SearchScope OneLevel)) {
    New-ADOrganizationalUnit -Name $OURacine -Path $DN -ProtectedFromAccidentalDeletion $true
    Write-Host "[OK] OU créée : $OURacine" -ForegroundColor Green
} else {
    Write-Host "[--] OU déjà présente : $OURacine" -ForegroundColor Yellow
}

# ---------- 2. OU de service + groupes ----------
foreach ($s in $Services) {
    $cheminOU = "OU=$s,$CheminRacine"

    if (-not (Get-ADOrganizationalUnit -Filter "Name -eq '$s'" -SearchBase $CheminRacine -SearchScope OneLevel)) {
        New-ADOrganizationalUnit -Name $s -Path $CheminRacine -ProtectedFromAccidentalDeletion $true
        Write-Host "[OK] OU créée : $s" -ForegroundColor Green
    } else {
        Write-Host "[--] OU déjà présente : $s" -ForegroundColor Yellow
    }

    if (-not (Get-ADGroup -Filter "Name -eq '$s'" -SearchBase $cheminOU -ErrorAction SilentlyContinue)) {
        New-ADGroup -Name $s -SamAccountName $s -GroupScope Global -GroupCategory Security `
                    -Path $cheminOU -Description "Groupe du service $s"
        Write-Host "[OK] Groupe créé : $s" -ForegroundColor Green
    } else {
        Write-Host "[--] Groupe déjà présent : $s" -ForegroundColor Yellow
    }
}

# ---------- 3. Utilisateurs ----------
foreach ($u in $Utilisateurs) {
    $cheminOU   = "OU=$($u.Service),$CheminRacine"
    $nomComplet = "$($u.Prenom) $($u.Nom)"

    if (-not (Get-ADUser -Filter "SamAccountName -eq '$($u.Login)'" -ErrorAction SilentlyContinue)) {
        New-ADUser -Name $nomComplet `
                   -GivenName $u.Prenom -Surname $u.Nom -DisplayName $nomComplet `
                   -SamAccountName $u.Login `
                   -UserPrincipalName "$($u.Login)@$Domaine" `
                   -Path $cheminOU `
                   -AccountPassword $MotDePasse `
                   -Enabled $true `
                   -PasswordNeverExpires $true `
                   -ChangePasswordAtLogon $false
        Write-Host "[OK] Utilisateur créé : $($u.Login)" -ForegroundColor Green
    } else {
        Write-Host "[--] Utilisateur déjà présent : $($u.Login)" -ForegroundColor Yellow
    }

    # Ajout au groupe de son service
    Add-ADGroupMember -Identity $u.Service -Members $u.Login -ErrorAction SilentlyContinue
}

# ---------- 4. Vérification ----------
Write-Host "`n=== Résultat ===" -ForegroundColor Cyan
Get-ADOrganizationalUnit -Filter * -SearchBase $CheminRacine |
    Select-Object Name, DistinguishedName | Format-Table -AutoSize
foreach ($s in $Services) {
    Write-Host "Membres du groupe $s :" -ForegroundColor Cyan
    Get-ADGroupMember -Identity $s | Select-Object Name, SamAccountName | Format-Table -AutoSize
}
