# Lightroom Preset Proof
[![Version](https://img.shields.io/github/v/release/MoebiuS451/lightroom-preset-proof?label=version)](https://github.com/MoebiuS451/lightroom-preset-proof/releases/latest)
[![Téléchargements](https://img.shields.io/github/downloads/MoebiuS451/lightroom-preset-proof/total?label=t%C3%A9l%C3%A9chargements)](https://github.com/MoebiuS451/lightroom-preset-proof/releases)
[![Licence : MIT](https://img.shields.io/badge/Licence-MIT-yellow.svg)](LICENSE)
[![Open source](https://img.shields.io/badge/Open%20source-oui-brightgreen.svg)](https://github.com/MoebiuS451/lightroom-preset-proof)
[![Lightroom Classic](https://img.shields.io/badge/Lightroom%20Classic-16.0%2B-31a8ff.svg)](#installation)
[![Presets adaptatifs](https://img.shields.io/badge/presets%20adaptatifs-masques%20IA-8a5cf6.svg)](#presets-adaptatifs-et-rendu-de-référence)
[![Plateforme](https://img.shields.io/badge/test%C3%A9%20sous-Windows-0078d4.svg)](#installation)
[![Interface](https://img.shields.io/badge/interface-FR%20%7C%20EN-555.svg)](#ce-quil-fait)
[![Confidentialité](https://img.shields.io/badge/confidentialit%C3%A9-ni%20r%C3%A9seau%2C%20ni%20t%C3%A9l%C3%A9m%C3%A9trie-2f7d4f.svg)](#confidentialité)

*Une photo × tous les presets × toutes les intensités, en un seul export.* Un plug-in d'export pour Lightroom Classic, par Olivier BERTHIER.

[English](README.md) | Français

![Une photo aérienne passée dans neuf presets de développement, Caravaggio à 100 % et 200 % côte à côte](https://raw.githubusercontent.com/MoebiuS451/lightroom-preset-proof/master/docs/preview.jpg)

*Une photo aérienne, neuf des rendus d'un seul export : noir et blanc, peinture, cinéma, et le même preset à deux intensités (Caravaggio, rangée du milieu).*

## Pourquoi

Choisir un preset, c'est l'essayer sur ses propres photos, un clic à la fois, et les presets adaptatifs (Ciel, Sujet, Portrait, Paysage) rendent l'exercice lent : Lightroom recalcule un masque IA pour chaque image, de quelques secondes à deux minutes. Ce plug-in fait tout le tour d'un coup : on choisit les photos, on coche des dizaines de presets et une ou plusieurs intensités, on clique sur **Export**, et on retrouve un dossier de JPEG prêts à comparer côte à côte, nommés d'après le preset et l'intensité.

## Ce qu'il fait

- **La matrice.** Chaque photo sélectionnée est rendue une fois par preset et par intensité (50, 100, 150, 200 %, par le réglage natif *Amount* des presets).
- **Presets adaptatifs** (masques IA ciel, sujet, portrait, paysage, flou d'objectif) détectés, leurs masques recalculés sur chaque image. Leurs fichiers commencent par `Adaptive-` pour se regrouper au tri, après un rendu de référence de l'image dont ils partent (`Adaptive-0-Origin`).
- **Un départ propre pour chaque preset.** Chaque preset part du même point, jamais du preset précédent. Par défaut : couleur et tonalité neutres, avec votre recadrage, votre perspective, vos corrections d'objectif et vos retouches conservés. Voir [Point de départ](#point-de-départ-de-chaque-preset).
- **Presets partiels repérés.** Un preset qui ne règle que quelques groupes (grain, une courbe, un masque de ciel) est marqué ◐ ; le survol indique ce qu'il règle.
- **Vos photos ne sont jamais modifiées.** Le travail se fait sur une copie virtuelle temporaire par photo ; l'original et son développement restent intacts.
- JPEG (bord long de 1920 à 3840 px, ou taille native) ou DNG. Interface en français ou en anglais, selon la langue de Lightroom. Aucun accès réseau.

## Installation

Prérequis : Lightroom Classic 16.0 ou plus récent. Testé sous Windows ; le plug-in n'a pas de code propre à Windows, mais macOS n'a pas été testé.

1. Télécharger **`LightroomPresetProof-<version>.zip`** depuis la [dernière version publiée](https://github.com/MoebiuS451/lightroom-preset-proof/releases/latest) (lien direct vers la version actuelle : [LightroomPresetProof-0.1.3.15.zip](https://github.com/MoebiuS451/lightroom-preset-proof/releases/download/v0.1.3.15/LightroomPresetProof-0.1.3.15.zip)), puis l'extraire.
2. Ranger le dossier extrait **`LightroomPresetProof.lrdevplugin`** où vous voulez, idéalement avec vos autres plug-ins Lightroom (DxO, Topaz et compagnie). Lightroom l'utilise sur place : ne plus le déplacer ensuite.
3. Dans Lightroom Classic : *File > Plug-in Manager* (Fichier > Gestionnaire de modules externes), **Add** (Ajouter), aller chercher le dossier `LightroomPresetProof.lrdevplugin`, le sélectionner, puis **Add Plug-in**.
4. **Lightroom Preset Proof** apparaît avec le statut *Installed and running* : cliquer sur **Done** (Terminé).

**Mise à jour** : remplacer le dossier par le nouveau, puis dans *File > Plug-in Manager*, sélectionner le plug-in et cliquer sur **Reload Plug-in**. **Désinstallation** : *File > Plug-in Manager*, sélectionner le plug-in, **Remove**.

## Mode d'emploi

**Commencer petit** : un premier essai avec une ou deux photos et une dizaine de presets montre la vitesse de votre machine, presets adaptatifs compris, avant de lancer de gros ensembles (100 presets × 3 intensités × 5 photos font 1 500 rendus).

1. Dans la Bibliothèque, sélectionner une ou plusieurs photos. Elles doivent être visibles dans la grille courante. Les copies virtuelles sont acceptées.
2. *File > Export* (Fichier > Exporter), puis choisir **Preset Proof** dans la liste *Export To* en haut de la fenêtre.
3. Régler les sections :
   - **Paramètres prédéfinis de développement** : cocher des presets ou des dossiers entiers (*Tout* / *Aucun*) ; le champ de recherche filtre par nom ou par dossier.
   - **Intensités et sortie** : une ou plusieurs intensités ; JPEG (qualité, bord long ou taille native) ou DNG. Un preset sans intensité native n'est exporté qu'à 100 %.
   - **Destination** : dossier de sortie, sous-dossier daté facultatif, et conduite à tenir quand un fichier existe déjà.
   - **Point de départ de chaque preset** : voir ci-dessous. Le réglage par défaut convient à la plupart des usages.
4. Cliquer sur **Export**. Lightroom passe brièvement dans le module Développement pour préparer les copies de travail, puis revient ; une barre de progression tourne en haut à gauche. Compter quelques secondes par rendu pour un preset classique, jusqu'à deux minutes pour un preset adaptatif lourd (*Adaptive: Landscape*).
5. À la fin, un message donne le nombre de rendus et la marche à suivre pour retirer les copies de travail (ci-dessous).

### Point de départ de chaque preset

Un preset ne contient que les groupes de réglages cochés à sa création (boîte *New Develop Preset* de Lightroom). Tout ce qu'il ne contient pas vient du point de départ :

| Mode | Ce que fait chaque preset | Pour quoi faire |
|---|---|---|
| **Rendu neutre, structure conservée** (défaut) | Couleur et tonalité repartent des réglages par défaut de Lightroom ; la structure de la photo cochée ci-dessous est conservée | Comparer des rendus complets sur votre cadrage |
| **Mon développement actuel** | Tout le développement de la photo est conservé ; le preset s'applique par-dessus | Essayer des presets adaptatifs (Ciel, Sujet...) sur une photo déjà étalonnée |
| **Réglages par défaut de Lightroom** | *Développement > Réinitialiser* : tout revient aux réglages par défaut, recadrage compris | Cas particuliers |

Ce qui est remis à zéro ou conservé, avec les noms de la boîte *New Develop Preset* :

| Groupe | Rendu neutre | Mon développement actuel |
|---|---|---|
| Auto Settings, Treatment & Profile, Basic, Curve, Color Mixer, Color Grading, Calibration | remis à zéro | conservés |
| Detail : Sharpening, réduction du bruit de luminance et de couleur | remis à zéro | conservés |
| Effects (Post-Crop Vignetting, Grain, Glow), Lens Blur, Masking (vos masques) | remis à zéro | conservés |
| ☑ Recadrage et redressement | conservé | conservé |
| ☑ Transform (Upright, transformation manuelle) | conservé | conservé |
| ☑ Lens Corrections (aberration chromatique, profil, distorsion et vignetage manuels) | conservé | conservé |
| ☑ Remove (Reflets, Personnes, Imperfections, Poussière) | conservé | conservé |
| ☑ Detail : Denoise, Raw Details, Super Resolution | conservé | conservé |
| ☑ High Dynamic Range (HDR Mode, SDR Settings) | conservé | conservé |
| Process Version | conservée | conservée |

Les lignes ☑ sont des cases cochées par défaut ; décochées, elles sont remises à zéro elles aussi. Les éléments conservés sont réappliqués après chaque preset : un preset ne peut pas modifier votre recadrage ni votre perspective. Chaque mode et chaque case est expliqué dans une bulle d'aide.

### Presets adaptatifs et rendu de référence

Dès qu'un preset adaptatif est coché, le plug-in rend aussi chaque photo une fois sans aucun preset, exactement telle que chaque preset la trouve : `<photo>-Adaptive-0-Origin-...`, en tête des fichiers adaptatifs. Il suffit de comparer chaque rendu adaptatif à celui-ci pour voir ce que le masque IA a changé. L'option se trouve en bas de la section *Point de départ*, cochée par défaut.

### Presets partiels

Un preset qui ne règle ni *Treatment & Profile*, ni *Basic*, ni *Auto Settings* est **partiel**, marqué ◐ après son nom ; le survol liste les groupes qu'il règle (par exemple « Effects, Color Grading »). En *Rendu neutre*, il s'applique sur une base neutre ; en *Mon développement actuel*, il s'ajoute à votre étalonnage, ce que le récapitulatif du lancement signale. Parmi les presets livrés avec Lightroom Classic 16.0, 94 sur 456 sont partiels (familles Curve, Grain, Optics, presets adaptatifs...).

### Après un export : retirer les copies de travail

Le SDK de Lightroom ne permet pas de supprimer une copie virtuelle : le plug-in nomme donc ses copies de travail `temp-export`, pour que vous les retiriez :

1. Dans la Bibliothèque, *Library Filter > Attribute > Kind* : copies virtuelles seulement.
2. *Text* : *Copy Name* contient `temp-export`.
3. Tout sélectionner, puis *Photo > Remove Photos*. Retirer une copie virtuelle ne retire jamais sa photo maîtresse.

![Le filtre de la Bibliothèque réglé sur Copy Name contient « temp-export » : seules les quatre copies de travail s'affichent](https://raw.githubusercontent.com/MoebiuS451/lightroom-preset-proof/master/docs/remove-work-copies.jpg)

L'export suivant refuse une sélection qui contient encore des copies `temp-export`.

## Noms de fichiers

| Sortie | Modèle |
|---|---|
| JPEG, bord long | `<photo>-<preset>-w<NNN>-<bord>.jpg` |
| JPEG, taille native (ou bord long plus grand que la photo) | `<photo>-<preset>-w<NNN>-native.jpg` |
| DNG | `<photo>-<preset>-w<NNN>.dng` |
| Preset adaptatif | `<photo>-Adaptive-<preset>-w<NNN>-...` |
| Référence sans preset (avec des presets adaptatifs) | `<photo>-Adaptive-0-Origin-...` |

L'intensité s'écrit toujours sur trois chiffres : `w050`, `w100`, `w150`, `w200`.

## Limites connues

- Les copies de travail se retirent à la main (ci-dessus) : le SDK ne peut pas les supprimer.
- Le JPEG est en 8 bits par composante (limite de Lightroom).
- Les métadonnées « minimales » correspondent à l'option *Copyright only* de Lightroom, plus le retrait de la localisation.
- L'option DNG « exporter l'original sans retouche » est prévue, pas encore rendue.

## À venir

Une version en Rust pour LightCraft suivra.

## Confidentialité

Aucune télémétrie, aucun appel réseau, aucun envoi de photos ni de presets. Les journaux et un manifeste JSON de chaque lancement restent dans `Documents\Lightroom Preset Proof\logs`.

## Développement

Architecture, choix de conception et tests : [docs/DEVELOPER.md](https://github.com/MoebiuS451/lightroom-preset-proof/blob/master/docs/DEVELOPER.md). Historique des versions : [CHANGELOG.md](https://github.com/MoebiuS451/lightroom-preset-proof/blob/master/CHANGELOG.md). Photos de cette page : Olivier BERTHIER.

Auteur : Olivier BERTHIER Msc (MoebiuS451). Licence MIT : voir [LICENSE](LICENSE).
