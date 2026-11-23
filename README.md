# LR Preset Matrix Export

Lightroom Classic export plug-in: exports every selected photo once per
selected Develop preset and strength (photo x preset x strength), as JPEG
(long edge or native resolution) or DNG (native resolution).

Author: Olivier BERTHIER Msc

Status: **0.1.3, in progress** — plans the matrix, creates one temporary
virtual copy per photo (Copy Name `temp-export`), applies each preset at its
strength on that copy, renders and names the files. Not yet validated in
Lightroom. The "original, no edits" mode is planned but not rendered.

## After an export

Remove the temporary copies: *Library Filter > Attribute > Kind*: virtual
copies only, *Text*: Copy Name contains `temp-export`, select all,
*Photo > Remove Photos*. Removing a virtual copy never removes its master.

## Installation (development)

1. Lightroom Classic 16.0 or later (SDK 15.3 minimum, for native Amount).
2. *File > Plug-in Manager > Add*, select
   `plugin/LRPresetMatrix.lrdevplugin`.
3. Select photos, *File > Export*, choose **Preset Matrix** in *Export To*.

## File names

| Output | Pattern |
|---|---|
| JPEG, long edge | `<basename>-<preset>-w<NNN>-<edge>.jpg` |
| JPEG, native, or long edge not reached without upscaling | `<basename>-<preset>-w<NNN>-native.jpg` |
| DNG | `<basename>-<preset>-w<NNN>.dng` |
| DNG, original without edits | `<basename>-original.<ext>` |

Strength is always three digits (`w050`, `w100`, `w150`, `w200`).

## Known limitations and deviations from the specification

- **Virtual copies cannot be deleted through the SDK** (no photo removal API
  in `LrCatalog` or `LrPhoto`). The temporary copies are named `temp-export`
  for manual removal (see above).
- Amount support is read from the preset file (`crs:SupportsAmount`); presets
  without it are exported at w100 only, with a warning.
- Localization uses Lightroom's `TranslatedStrings_fr.txt` mechanism, not
  `.lproj` folders.
- Lightroom exports JPEG at 8 bits per component only.
- "Minimal metadata" = Lightroom's *Copyright only* plus location removal.

## Privacy

No telemetry, no network call, no upload of photos or presets.

See [docs/DEVELOPER.md](docs/DEVELOPER.md) for architecture and tests.
