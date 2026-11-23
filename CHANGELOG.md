# Changelog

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
