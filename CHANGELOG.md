# Changelog

## 0.1.3.16 — 2026-12-02 (build iteration, to test in Lightroom)

- Shown as **MoebiuS Preset Proof** in the Export To menu and the Plug-in Manager (Olivier), so the
  author's plug-ins stay grouped apart from DxO and the others. The plug-in identifier
  (`fr.apex.lightroom.presetproof`) does not change: no reinstall, export presets kept.
- Fixed: the `pm_logDir` field was commented out by the line above it in `OutputSettings.FIELDS`,
  so a custom log folder was not saved with export presets.

## 0.1.3.15 — 2026-12-02 (build iteration, to test in Lightroom)

- **Reference render** (Olivier): with at least one adaptive preset selected, one extra render per
  photo of the starting point without any preset, `<basename>-Adaptive-0-Origin-...`, sorted first
  among the adaptive files, to see which image each adaptive preset started from. Option
  `pm_exportReference`, ticked by default (Starting point section); `JobPlanner` option
  `reference`, job flag `reference`, tested.
- Partial preset marker ◐ moved after the preset name: in front of it, names with and without the
  marker did not line up in the list.
- Tested in Lightroom (build 14, HYPERION): neutral start mode, structure kept (crop, transform,
  HDR...), Adaptive: Sky masks computed on each render.

## 0.1.3.14 — 2026-12-02 (build iteration, to test in Lightroom)

- **Starting point of each preset**, new export dialog section replacing "flat base" and "Preserve
  selected technical corrections", which contradicted each other (a flat base also lost the crop
  unless a second option was ticked). Three modes (`pm_startMode`), each with a tooltip:
  *Neutral rendering, structure kept* (default), *My current edit* (presets added on top, for
  adaptive presets on a graded photo), *Lightroom defaults* (Develop > Reset, crop included).
- Kept from the photo in neutral mode, named after Lightroom's New Develop Preset dialog, all
  ticked by default: Crop and straighten, Transform, Lens Corrections (chromatic aberration,
  profile, manual distortion and vignetting), Remove (retouch areas, reflections), Detail: Denoise /
  Raw Details / Super Resolution, High Dynamic Range. The Process Version is always kept. In "My
  current edit" mode everything is kept. Classic Luminance / Color Noise Reduction and Post-Crop
  Vignetting are part of the look and come from the preset.
- Fixed: the old "AI corrections" option re-applied the photo's mask list after the preset, which
  replaced an adaptive preset's own masks. Masks are never re-applied any more.
- **Partial presets** (`PresetGroups.lua`, pure, tested): a preset setting no Treatment & Profile,
  Basic nor Auto Settings value is marked ◐ in the preset list; its tooltip lists the rendering
  groups it sets. Logged at each run; with "My current edit", a warning in the summary. Checked on
  the presets shipped with LrC 16.0: 94 partial out of 456 (Curve, Grain, Optics families...).
- Export presets saved with the old options start in neutral mode with everything ticked.
- README (EN, FR): starting point and partial presets explained, with the reset / kept table.

## 0.1.3.13 — 2026-12-02 (build iteration, diagnosis, to test in Lightroom)

- Adaptive presets rendered identical to the source on HYPERION (LrC 16.0), with the Subject and
  Sky presets alike. Diagnosis in the log, for every adaptive job: mask summary after the preset and
  after the AI update (`MaskSummary.lua`, pure, tested: corrections, masks, type and subtype, keys
  containing "Digest"), duration of the `updateAISettings` call, and a warning when the masks are
  unchanged. When they are unchanged, they are polled every 0.5 s for up to 10 s in case Lightroom
  computes them after the call returns. Once per run, the mask keys and the full
  `MaskGroupBasedCorrections` (JSON) before and after the update.

## 0.1.3.12 — 2026-11-29 (build iteration, to test in Lightroom)

- Renamed **Lightroom Preset Proof** (was LR Preset Matrix Export): plug-in folder
  `LightroomPresetProof.lrdevplugin`, identifier `fr.apex.lightroom.presetproof`, export service
  "Preset Proof", modules `PresetProofDialog` and `PresetProofEngine`, LOC keys `$$$/PresetProof/`,
  log folder `Documents\Lightroom Preset Proof\logs`, dated subfolder `_PresetProof`, repository
  `lightroom-preset-proof`. Remove the old plug-in from the Plug-in Manager and add this one; old
  export presets no longer work.
- Adaptive presets' file-name prefix is now "Adaptive-" (was "Adaptatif-").
- README: the detailed French README of 2026-11-28 (description, installation, how to use) moves to
  `README.fr.md`; `README.md` is its English version and the reference. Both use the new names.

## 0.1.3.11 — 2026-11-23 (build iteration, to test in Lightroom)

- File names of adaptive presets start with "Adaptatif-" before the preset name
  (`<base>-Adaptatif-<preset>-w<NNN>-...`), so they sort together (Olivier).
- Inventory of the 1,075 presets and profiles shipped with LrC 16.0.1: AI masks
  (`Mask/Image`, subtypes 0 Landscape, 1 Subject, 2 Sky, 3 Portrait) only in the
  five "Adaptive" folders, Lens Blur only in "Adaptive - Blur Background" (51
  presets in all, all detected). Detection also counts a reference to the Adobe
  Adaptive profiles (Adaptive Color / B&W, AI gain map), which are profiles, not
  presets. Auto+ presets (`AutoTone`) adapt to the image but need no AI update:
  not flagged.

## 0.1.3.10 — 2026-11-23 (build iteration, to test in Lightroom)

- "AI Updates Recommended" still shown on the "Adaptive - Blur Background"
  presets (Subtle, Strong, Circle...): Lens Blur is an AI edit with no Mask/Image,
  so they were not seen as adaptive. Detection now counts AI masks plus the
  `crs:LensBlur` block (`PresetStrength.countAIEdits`, tested); a Lens Blur left
  after the reset stops the run like a mask.

## 0.1.3.9 — 2026-11-23 (build iteration, to test in Lightroom)

- Build 8 test: the snapshot never resets the copy (outside or inside a write
  block); the full settings table does, so B&W no longer leaks. But the masks of
  the previous adaptive preset (`MaskGroupBasedCorrections`) stayed and piled up:
  a key missing from the table is left untouched. The reset now sends an empty
  list for every list the previous preset added; masks still present after the
  reset stop the run instead of producing wrong images.

## 0.1.3.8 — 2026-11-23 (build iteration, to test in Lightroom)

- Fix: `applyDevelopSnapshot` inside `withWriteAccessDo` does not reset the work
  copy (build 7 test: still B&W after "Ansel", job 2 failed). Earlier runs only
  looked right when the next preset set the treatment itself. The reset now tries,
  checked each time: snapshot outside a write block, snapshot inside one, then the
  full settings table read at "PM base" time; the first that works is kept and
  logged. Keys left by a preset and absent from the base are logged.

## 0.1.3.7 — 2026-11-23 (build iteration, to test in Lightroom)

- Adaptive presets detected before the run: the preset file is read (as for
  SupportsAmount) and its AI masks counted (`crs:What="Mask/Image"`, present in
  LrC 16.0 Adaptive - Sky / Portrait / Landscape presets, absent from classic
  presets and brush or gradient masks; `PresetStrength.countAIMasks`, tested).
  The AI update runs only for these jobs (`job.adaptive`); the log lists the
  adaptive presets and their mask count.

## 0.1.3.6 — 2026-11-23 (build iteration, to test in Lightroom)

- Fix (build 5 regression): with `updateAISettings = true` passed to
  `applyDevelopPreset` right after the reset, the AI update worked on the
  previous job's state: a B&W preset (job 14) leaked into every following
  adaptive job and presets piled up. Now, per job: reset to "PM base", wait
  until the reset is visible (retry once, else the job fails), preset alone,
  then `photo:updateAISettings()` in its own write block after a 0.2 s pause.
- Log: "PM base" values per photo, and the values after preset + AI per job.

## 0.1.3.5 — 2026-11-23 (build iteration, to test in Lightroom)

- Presets are applied with `updateAISettings = true`: adaptive masks (sky,
  subject...) are recomputed on the work copy, no more "AI Updates Recommended"
  dialog at render (build 4 -> 5).
- Flat base (new option, on by default): each work copy is reset to Lightroom's
  defaults (Develop > Reset, raw defaults included) before its "PM base"
  snapshot, then the kept corrections are applied, so every preset, adaptive
  ones included, starts from the same neutral image instead of the photo's own
  edit. The SDK only resets through `LrDevelopController` in the Develop module:
  the module is shown briefly while the copies are prepared, then restored.
  Before/after values are logged.
- Version shown with its build number (`About.VERSION` = "0.1.3.5").

## 0.1.3 — 2026-11-22 (in progress, not yet tested in Lightroom)

- Step 5 redone: one work copy per source photo instead of one per job.
  0.1.2 needed 146 selection changes and about 10 minutes for
  2 photos x 75 presets x 2 strengths; the SDK cannot suspend screen updates.
- Every work copy has the Copy Name "temp-export". No collection: removing a
  photo from a collection leaves it in the catalog. To remove them: Library
  Filter, Kind = virtual copies, Text: Copy Name contains "temp-export",
  then Photo > Remove Photos (removing a virtual copy never removes its master).
  A selection holding leftover work copies is refused.
- Each work copy stores its starting state in a develop snapshot "PM base".
  Sources may be virtual copies (their settings, crop and transform included,
  are inherited).
- Step 6 and rendering: for each job, sequentially, the work copy is reset to
  "PM base", the preset is applied at its Amount, the kept corrections are
  re-applied (`CorrectionFilter`), then one `LrExportSession` renders it into
  `<destination>\.pm-staging` and the file is moved to its final name
  (`JobRenderer`, `OutputPlacement`). "Ask" for collisions is one question at
  preflight (replace or skip); replaced files go to the recycle bin.
- Check before removal: the work copies must all be "temp-export" virtual
  copies, never a source or a master; result in the final message, the log
  and the manifest.

## 0.1.2 — 2026-11-22

- Milestone 1, step 5: one temporary virtual copy per job, named
  "PM-TMP <preset> w<NNN>", gathered in the collection set "LR Preset Matrix",
  collection "À supprimer — AAAA-MM-JJ HH-MM" (to purge with
  Photo > Remove Photos). The selection is driven for `createVirtualCopies`
  then restored. Copies are created in batches per copy name; a batch never
  holds two sources sharing a master photo.
- Preflight shows the number of virtual copies; the manifest records the
  collection, the copy of each job and the errors.
- No preset applied, nothing rendered yet (steps 6 to 10).

## 0.1.1 — 2026-11-22

- Fix: Lightroom's own renditions are removed from the session
  (`removePhoto`) instead of `skipRender()`, refused once rendering started.
- Fix: metadata reads use `LrTasks.pcall`; standard `pcall` refused the
  yield and every photo was dropped ("No photo selected").
- Preset search field (name or folder, case-insensitive) with
  "Select matches" / "Clear matches".
- Preservable corrections: geometry (Upright, Transform, straightening) and
  crop, off by default.
- Author shown in the Plug-in Manager (About section), manifests and docs.

## 0.1.0 — 2026-11-22

- Milestone 1, steps 1 to 4: plug-in manifest, export dialog sections
  (presets by folder, strengths, JPEG/DNG settings, sizing, destination,
  collisions, advanced options), job matrix planning, preflight summary,
  JSON manifest. No rendering, no catalog write.
- Unit tests for file naming, Amount detection, job planning and JSON.
