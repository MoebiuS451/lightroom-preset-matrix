English | [Français](README.fr.md)

# Lightroom Preset Proof

Lightroom Classic export plug-in: exports every selected photo once per chosen Develop preset and strength (photo × preset × strength), to compare at a glance what dozens of presets do to your own images.

- Output as JPEG (fixed long edge or native resolution) or DNG (native resolution).
- Strength applied through the presets' native *Amount* setting (50, 100, 150, 200 %).
- Adaptive presets (AI masks for sky, subject, portrait, landscape, lens blur) are detected before the run and recomputed on each image; their files get the prefix `Adaptive-` so they sort together.
- Every preset starts from the same neutral base: one working virtual copy per photo, reset between two presets. The original photo and its develop settings are never changed.
- Interface in English, and in French.

Formerly *LR Preset Matrix Export*, renamed in 0.1.3.12. The plug-in identifier changed: an earlier install must be removed from the Plug-in Manager (*Remove*) and the plug-in added again; export presets saved under the old name no longer work.

Status: **0.1.3.12, in development**. The rendering engine is validated in real use (build 10: 2 photos, 116 renders, no error); the "original, no edits" mode is planned but not rendered yet.

## Installation

Requirements: Lightroom Classic 16.0 or later (SDK 15.3 minimum, for the presets' native strength). The repository is public: no GitHub account needed.

1. Download the repository: **Code > Download ZIP** on GitHub, then extract the archive; or, in a terminal:

```
git clone https://github.com/MoebiuS451/lightroom-preset-proof.git
```

2. Copy the `plugin/LightroomPresetProof.lrdevplugin` folder where you keep your Lightroom plug-ins (any folder: Lightroom reads it in place, so do not move it after adding it).
3. In Lightroom: *File > Plug-in Manager*, **Add**, then select that `LightroomPresetProof.lrdevplugin` folder.
4. Check that **Lightroom Preset Proof** is listed as *Installed and running*, then close the manager.

### Update

Replace the folder with the new version (new ZIP, or `git pull` in the cloned folder, then copy again), then in *File > Plug-in Manager* select the plug-in and click **Reload Plug-in**.

### Uninstall

*File > Plug-in Manager*, select the plug-in, **Remove**.

## How to use

1. In the Library, select one or more photos (they must be visible in the current grid). Virtual copies are accepted as sources: their crop and corrections are inherited.
2. *File > Export*, then choose **Preset Proof** in the *Export To* list at the top of the window.
3. Set the dialog's sections:
   - **Presets**: tick presets or whole folders; the search field filters by name or folder (*Select matches* / *Clear matches*).
   - **Strengths**: one or more of 50, 100, 150, 200 %. A preset without native strength is exported at 100 % only, with a warning.
   - **Format**: JPEG (quality, long edge or native) or DNG.
   - **Kept corrections**: the photo's geometry (Upright, Transform, straightening) and crop, off by default.
   - **Destination and collisions**: output folder; when a file exists, replace it (the old one goes to the Recycle Bin) or skip.
   - **Metadata**: minimal (default), copyright only, or all.
   - **Advanced options**: neutral base (on by default), log folder (empty = `Documents\Lightroom Preset Proof\logs`), detailed log.
4. Click **Export**. A summary gives the number of renders and virtual copies before starting; a plan that would write the same file twice, or a path longer than 259 characters, is refused before anything is rendered.
5. While preparing, Lightroom briefly switches to the Develop module (the only way the SDK can reset a copy), then comes back. Renders run one after the other: count about 2 minutes a render for a heavy adaptive preset (*Adaptive - Landscape*), a few seconds for a classic one.
6. At the end, a message gives the outcome and the path of the JSON manifest (renders, working copies, errors), written with the log in the log folder.

### After an export: remove the working copies

The Lightroom SDK cannot delete a virtual copy: the plug-in names its working copies `temp-export` so you can remove them by hand.

1. In the Library, *Library Filter > Attribute > Kind*: virtual copies only.
2. *Text*: *Copy Name* contains `temp-export`.
3. Select all, then *Photo > Remove Photos*. Removing a virtual copy never removes its master photo.

A selection that still holds `temp-export` copies is refused on the next run.

## File names

| Output | Pattern |
|---|---|
| JPEG, long edge | `<basename>-<preset>-w<NNN>-<edge>.jpg` |
| JPEG, native, or long edge not reached without upscaling | `<basename>-<preset>-w<NNN>-native.jpg` |
| DNG | `<basename>-<preset>-w<NNN>.dng` |
| Adaptive preset | `<basename>-Adaptive-<preset>-w<NNN>-...` |
| DNG, original without edits (planned) | `<basename>-original.<ext>` |

Strength is always three digits (`w050`, `w100`, `w150`, `w200`).

## Known limitations

- Virtual copies cannot be deleted through the SDK (see above).
- Lightroom exports JPEG at 8 bits per component only.
- "Minimal metadata" = Lightroom's *Copyright only* option, plus location removal.
- Localization uses Lightroom's `TranslatedStrings_fr.txt` mechanism, not `.lproj` folders.

## Privacy

No telemetry, no network call, no upload of photos or presets.

## Development

Architecture, design choices and tests: [docs/DEVELOPER.md](docs/DEVELOPER.md). Version history: [CHANGELOG.md](CHANGELOG.md).

Author: Olivier BERTHIER Msc (MoebiuS451).

MIT licence: see the `LICENSE` file.
