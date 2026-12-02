# Lightroom Preset Proof
[![Release](https://img.shields.io/github/v/release/MoebiuS451/lightroom-preset-proof?label=release)](https://github.com/MoebiuS451/lightroom-preset-proof/releases/latest)
[![Downloads](https://img.shields.io/github/downloads/MoebiuS451/lightroom-preset-proof/total?label=downloads)](https://github.com/MoebiuS451/lightroom-preset-proof/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Open Source](https://img.shields.io/badge/Open%20Source-yes-brightgreen.svg)](https://github.com/MoebiuS451/lightroom-preset-proof)
[![Lightroom Classic](https://img.shields.io/badge/Lightroom%20Classic-16.0%2B-31a8ff.svg)](#install)
[![Adaptive presets](https://img.shields.io/badge/adaptive%20presets-AI%20masks-8a5cf6.svg)](#adaptive-presets-and-the-reference-render)
[![Platform](https://img.shields.io/badge/tested%20on-Windows-0078d4.svg)](#install)
[![Interface](https://img.shields.io/badge/interface-EN%20%7C%20FR-555.svg)](#what-it-does)
[![Privacy](https://img.shields.io/badge/privacy-no%20network%2C%20no%20telemetry-2f7d4f.svg)](#privacy)

*One photo × every preset × every strength, in one export.* A Lightroom Classic export plug-in, by Olivier BERTHIER.

English | [Français](README.fr.md)

![One aerial photo through nine Develop presets, Caravaggio at 100 % and 200 % side by side](https://raw.githubusercontent.com/MoebiuS451/lightroom-preset-proof/master/docs/preview.jpg)

*One aerial photo, nine of the renders of a single export: black and white, painterly, cinematic, and the same preset at two strengths (Caravaggio, middle row).*

## Why

Choosing a preset means trying it on your own photos, one click at a time, and the adaptive presets (Sky, Subject, Portrait, Landscape) make it slow: Lightroom recomputes an AI mask for each image, which can take from a few seconds to two minutes. This plug-in does the whole round in one go: pick the photos, tick dozens of presets and one or more strengths, click **Export**, and come back to a folder of JPEGs ready to compare side by side, named after the preset and the strength.

## What it does

- **The matrix.** Every selected photo is rendered once per preset and per strength (50, 100, 150, 200 %, through the presets' native *Amount* setting).
- **Adaptive presets** (AI masks for sky, subject, portrait, landscape, Lens Blur) are detected and their masks recomputed on each image. Their files start with `Adaptive-` so they sort together, after a reference render of the image they started from (`Adaptive-0-Origin`).
- **A clean start for every preset.** Each preset starts from the same point, never from the previous preset. By default: neutral color and tone, with your crop, perspective, lens corrections and retouches kept. See [Starting point](#starting-point-of-each-preset).
- **Partial presets marked.** A preset that only sets a few groups (grain, a curve, a sky mask) is marked with ◐; hovering it shows what it sets.
- **Your photos are never changed.** The work happens on one temporary virtual copy per photo; the original and its edit stay as they are.
- JPEG (long edge 1920 to 3840 px, or native size) or DNG. Interface in English or French, following Lightroom's language. No network access.

## Install

Requirements: Lightroom Classic 16.0 or later. Tested on Windows; the plug-in has no Windows-only code, but macOS is untested.

1. Download **`LightroomPresetProof-<version>.zip`** from the [latest release](https://github.com/MoebiuS451/lightroom-preset-proof/releases/latest) (direct link to the current version: [LightroomPresetProof-0.1.3.15.zip](https://github.com/MoebiuS451/lightroom-preset-proof/releases/download/v0.1.3.15/LightroomPresetProof-0.1.3.15.zip)), and extract it.
2. Put the extracted **`LightroomPresetProof.lrdevplugin`** folder anywhere you like, ideally next to your other Lightroom plug-ins (DxO, Topaz and co). Lightroom uses it in place: do not move it afterwards.
3. In Lightroom Classic: *File > Plug-in Manager*, **Add**, go and find the `LightroomPresetProof.lrdevplugin` folder, select it, then **Add Plug-in**.
4. **Lightroom Preset Proof** is listed as *Installed and running*: click **Done**.

**Update**: replace the folder with the new one, then in *File > Plug-in Manager* select the plug-in and click **Reload Plug-in**. **Uninstall**: *File > Plug-in Manager*, select the plug-in, **Remove**.

## How to use

**Start small**: a first run with one or two photos and about ten presets shows how fast your machine goes, adaptive presets included, before you launch big batches (100 presets × 3 strengths × 5 photos is 1,500 renders).

1. In the Library, select one or more photos. They must be visible in the current grid. Virtual copies are accepted.
2. *File > Export*, then choose **Preset Proof** in the *Export To* list at the top of the window.
3. Set the sections:
   - **Develop presets**: tick presets or whole folders (*All* / *None*); the search field filters by name or folder.
   - **Strengths and output**: one or more strengths; JPEG (quality, long edge or native size) or DNG. A preset without native strength is exported at 100 % only.
   - **Destination**: the output folder, an optional dated subfolder, and what to do when a file already exists.
   - **Starting point of each preset**: see below. The default suits most uses.
4. Click **Export**. Lightroom briefly switches to the Develop module to prepare the work copies, then comes back; a progress bar runs at the top left. Count a few seconds per render for a classic preset, up to two minutes for a heavy adaptive one (*Adaptive: Landscape*).
5. At the end, a message gives the count of renders and the steps to remove the work copies (below).

### Starting point of each preset

A preset only holds the setting groups that were ticked when it was created (Lightroom's *New Develop Preset* dialog). Whatever it does not hold comes from the starting point:

| Mode | What each preset does | What for |
|---|---|---|
| **Neutral rendering, structure kept** (default) | Color and tone start from Lightroom defaults; the photo's structure ticked below is kept | Compare full looks on your framing |
| **My current edit** | The photo's whole edit is kept; the preset is applied on top | Try adaptive presets (Sky, Subject...) on a photo you already graded |
| **Lightroom defaults** | *Develop > Reset*: everything goes back to defaults, crop included | Special cases |

What is reset or kept, with the names of the *New Develop Preset* dialog:

| Group | Neutral rendering | My current edit |
|---|---|---|
| Auto Settings, Treatment & Profile, Basic, Curve, Color Mixer, Color Grading, Calibration | reset | kept |
| Detail: Sharpening, Luminance and Color Noise Reduction | reset | kept |
| Effects (Post-Crop Vignetting, Grain, Glow), Lens Blur, Masking (your masks) | reset | kept |
| ☑ Crop and straighten | kept | kept |
| ☑ Transform (Upright, Manual Transform) | kept | kept |
| ☑ Lens Corrections (chromatic aberration, profile, manual distortion and vignetting) | kept | kept |
| ☑ Remove (Reflections, People, Blemishes, Dust) | kept | kept |
| ☑ Detail: Denoise, Raw Details, Super Resolution | kept | kept |
| ☑ High Dynamic Range (HDR Mode, SDR Settings) | kept | kept |
| Process Version | kept | kept |

The ☑ rows are checkboxes, ticked by default; unticked, they are reset too. Kept items are applied again after each preset, so a preset cannot change your crop or perspective. Each mode and checkbox is explained in a tooltip.

### Adaptive presets and the reference render

When at least one adaptive preset is ticked, the plug-in also renders each photo once without any preset, exactly as every preset finds it: `<photo>-Adaptive-0-Origin-...`, first among the adaptive files. Compare each adaptive render with it to see what the AI mask changed. The option is at the bottom of the *Starting point* section, ticked by default.

### Partial presets

A preset that sets neither *Treatment & Profile*, *Basic* nor *Auto Settings* is **partial**, marked ◐ after its name; hovering it lists the groups it sets (for instance "Effects, Color Grading"). With *Neutral rendering* it is applied on a neutral base; with *My current edit* it adds to your own grading, and the run's summary says so. Among the presets shipped with Lightroom Classic 16.0, 94 out of 456 are partial (the Curve, Grain and Optics families, the adaptive ones...).

### After an export: remove the work copies

The Lightroom SDK cannot delete a virtual copy, so the plug-in names its work copies `temp-export` for you to remove them:

1. In the Library, *Library Filter > Attribute > Kind*: virtual copies only.
2. *Text*: *Copy Name* contains `temp-export`.
3. Select all, then *Photo > Remove Photos*. Removing a virtual copy never removes its master photo.

![The Library Filter set to Copy Name contains "temp-export": only the four work copies are shown](https://raw.githubusercontent.com/MoebiuS451/lightroom-preset-proof/master/docs/remove-work-copies.jpg)

The next export refuses a selection that still holds `temp-export` copies.

## File names

| Output | Pattern |
|---|---|
| JPEG, long edge | `<photo>-<preset>-w<NNN>-<edge>.jpg` |
| JPEG, native size (or long edge larger than the photo) | `<photo>-<preset>-w<NNN>-native.jpg` |
| DNG | `<photo>-<preset>-w<NNN>.dng` |
| Adaptive preset | `<photo>-Adaptive-<preset>-w<NNN>-...` |
| Reference, no preset (with adaptive presets) | `<photo>-Adaptive-0-Origin-...` |

The strength is always three digits: `w050`, `w100`, `w150`, `w200`.

## Known limitations

- Work copies must be removed by hand (above): the SDK cannot delete them.
- JPEG is 8 bits per component (a Lightroom limit).
- "Minimal" metadata is Lightroom's *Copyright only* option, plus location removal.
- The DNG option "export the original without edits" is planned, not rendered yet.

## Coming next

A Rust version for LightCraft will follow.

## Privacy

No telemetry, no network call, no upload of photos or presets. Logs and a JSON manifest of each run stay in `Documents\Lightroom Preset Proof\logs`.

## Development

Architecture, design choices and tests: [docs/DEVELOPER.md](https://github.com/MoebiuS451/lightroom-preset-proof/blob/master/docs/DEVELOPER.md). Version history: [CHANGELOG.md](https://github.com/MoebiuS451/lightroom-preset-proof/blob/master/CHANGELOG.md). Photos in this page: Olivier BERTHIER.

Author: Olivier BERTHIER Msc (MoebiuS451). MIT licence: see [LICENSE](LICENSE).
