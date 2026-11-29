[English](README.md) | Français

# Lightroom Preset Proof

Plug-in d'export pour Lightroom Classic : exporte chaque photo sélectionnée une fois par preset de développement et par intensité choisis (photo × preset × intensité), pour comparer d'un coup d'œil l'effet de dizaines de presets sur ses propres images.

- Sortie en JPEG (bord long imposé ou résolution native) ou en DNG (résolution native).
- Intensité appliquée par le réglage natif *Amount* des presets (50, 100, 150, 200 %).
- Presets adaptatifs (masques IA ciel, sujet, portrait, paysage, flou d'objectif) détectés avant le lancement et recalculés sur chaque image ; leurs fichiers sont préfixés `Adaptive-` pour se regrouper au tri.
- Chaque preset part de la même base neutre : une copie virtuelle de travail par photo, remise à zéro entre deux presets. La photo d'origine et son développement ne sont jamais modifiés.
- Interface en français (et en anglais par défaut).

Anciennement *LR Preset Matrix Export*, renommé en 0.1.3.12. L'identifiant du plug-in a changé : une installation antérieure doit être retirée du Plug-in Manager (*Remove*) et le plug-in ajouté de nouveau ; les préréglages d'export enregistrés sous l'ancien nom ne fonctionnent plus.

État : **0.1.3.12, en cours de développement**. Le moteur de rendu est validé en conditions réelles (build 10 : 2 photos, 116 rendus, sans erreur) ; le mode « original sans retouche » est prévu mais pas encore rendu.

## Installation

Prérequis : Lightroom Classic 16.0 ou plus récent (SDK 15.3 minimum, pour l'intensité native des presets). Le dépôt est public : aucun compte GitHub requis.

1. Télécharger le dépôt : bouton **Code > Download ZIP** sur GitHub, puis extraire l'archive ; ou, dans un terminal :

```
git clone https://github.com/MoebiuS451/lightroom-preset-proof.git
```

2. Copier le dossier `plugin/LightroomPresetProof.lrdevplugin` là où vous rangez vos plug-ins Lightroom (n'importe quel dossier : Lightroom le lit sur place, ne plus le déplacer après l'ajout).
3. Dans Lightroom : *File > Plug-in Manager* (Fichier > Gestionnaire de modules externes), bouton **Add** (Ajouter), puis sélectionner ce dossier `LightroomPresetProof.lrdevplugin`.
4. Vérifier que **Lightroom Preset Proof** apparaît dans la liste avec le statut *Installed and running*, puis fermer le gestionnaire.

### Mise à jour

Remplacer le dossier par la nouvelle version (nouveau ZIP, ou `git pull` dans le dossier cloné, puis nouvelle copie), puis dans *File > Plug-in Manager*, sélectionner le plug-in et cliquer **Reload Plug-in**.

### Désinstallation

*File > Plug-in Manager*, sélectionner le plug-in, **Remove**.

## Mode d'emploi

1. Dans la Bibliothèque, sélectionner une ou plusieurs photos (elles doivent être visibles dans la grille courante). Des copies virtuelles sont acceptées comme sources : leur recadrage et leurs corrections sont hérités.
2. *File > Export* (Fichier > Exporter), puis choisir **Preset Proof** dans la liste *Export To* en haut de la fenêtre.
3. Régler les sections du dialogue :
   - **Presets** : cocher les presets ou des dossiers entiers ; le champ de recherche filtre par nom ou par dossier (*Select matches* / *Clear matches*).
   - **Intensités** : une ou plusieurs parmi 50, 100, 150, 200 %. Un preset sans intensité native n'est exporté qu'à 100 %, avec un avertissement.
   - **Format** : JPEG (qualité, bord long ou natif) ou DNG.
   - **Corrections conservées** : géométrie (Upright, Transform, redressement) et recadrage de la photo, désactivées par défaut.
   - **Destination et collisions** : dossier de sortie ; en cas de fichier existant, remplacer (l'ancien va à la corbeille) ou ignorer.
   - **Métadonnées** : minimales (par défaut), copyright seul, ou toutes.
   - **Options avancées** : base neutre (activée par défaut), dossier des journaux (vide = `Documents\Lightroom Preset Proof\logs`), journal détaillé.
4. Cliquer **Export**. Un récapitulatif annonce le nombre de rendus et de copies virtuelles avant de lancer ; un plan qui produirait deux fois le même fichier, ou un chemin de plus de 259 caractères, est refusé sans rien rendre.
5. Pendant la préparation, Lightroom bascule brièvement dans le module Développement (seul moyen de remettre une copie à zéro par le SDK), puis revient. Les rendus sont séquentiels : compter environ 2 minutes par rendu pour un preset adaptatif lourd (*Adaptive - Landscape*), quelques secondes pour un preset classique.
6. À la fin, un message donne le bilan et le chemin du manifeste JSON (liste des rendus, copies de travail, erreurs), écrit avec le journal dans le dossier des journaux.

### Après un export : retirer les copies de travail

Le SDK de Lightroom ne permet pas de supprimer une copie virtuelle : le plug-in nomme ses copies de travail `temp-export` pour les retirer à la main.

1. Dans la Bibliothèque, *Library Filter > Attribute > Kind* : copies virtuelles seulement.
2. *Text* : *Copy Name* contient `temp-export`.
3. Tout sélectionner, puis *Photo > Remove Photos*. Retirer une copie virtuelle ne retire jamais sa photo maîtresse.

Une sélection qui contient encore des copies `temp-export` est refusée au lancement suivant.

## Noms de fichiers

| Sortie | Modèle |
|---|---|
| JPEG, bord long | `<nom>-<preset>-w<NNN>-<bord>.jpg` |
| JPEG natif, ou bord long non atteint sans agrandissement | `<nom>-<preset>-w<NNN>-native.jpg` |
| DNG | `<nom>-<preset>-w<NNN>.dng` |
| Preset adaptatif | `<nom>-Adaptive-<preset>-w<NNN>-...` |
| DNG, original sans retouche (prévu) | `<nom>-original.<ext>` |

L'intensité s'écrit toujours sur trois chiffres (`w050`, `w100`, `w150`, `w200`).

## Limites connues

- Copies virtuelles non supprimables par le SDK (voir plus haut).
- Lightroom n'exporte le JPEG qu'en 8 bits par composante.
- « Métadonnées minimales » = option *Copyright only* de Lightroom, plus retrait de la localisation.
- La traduction passe par le mécanisme `TranslatedStrings_fr.txt` de Lightroom, pas par des dossiers `.lproj`.

## Confidentialité

Aucune télémétrie, aucun appel réseau, aucun envoi de photos ni de presets.

## Développement

Architecture, choix de conception et tests : [docs/DEVELOPER.md](docs/DEVELOPER.md) (en anglais). Historique des versions : [CHANGELOG.md](CHANGELOG.md).

Auteur : Olivier BERTHIER Msc (MoebiuS451).

Licence MIT : voir le fichier `LICENSE`.
