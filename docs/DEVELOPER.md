# Developer notes

## Layout

```
plugin/LightroomPresetProof.lrdevplugin/
  Info.lua                  plug-in manifest
  ExportServiceProvider.lua export service definition (hides Lightroom's sections)
  PresetProofDialog.lua    export dialog sections (UI only)
  PresetProofEngine.lua    processRenderedPhotos: plan, preflight, manifest, job loop
  VirtualCopyManager.lua    work copies, reset, preset + Amount, kept corrections
  VirtualCopyPlan.lua       work copy name, copy batches, removal check (pure)
  CorrectionFilter.lua      develop keys kept per correction category (pure)
  JobRenderer.lua           one LrExportSession per job, staging, final move
  OutputPlacement.lua       final path under the collision policy (pure)
  PresetLibrary.lua         Develop preset folders, read-only
  PresetStrength.lua        native Amount detection (pure + injected reader)
  JobPlanner.lua            matrix photo x preset x strength (pure)
  FilenameBuilder.lua       output names (pure)
  OutputSettings.lua        property keys, defaults, LR_* export settings (pure)
  Json.lua                  JSON encoder (pure)
  Logger.lua                log file, manifest writer
  TranslatedStrings_fr.txt  French UI strings
tests/lua/                  unit tests of the pure modules
```

Pure modules import nothing from Lightroom and run under any Lua 5.1.

## Design choices

- Lightroom's own renditions of the selected photos are removed from the
  session (`exportSession:removePhoto()`); the plug-in renders its matrix itself, one
  `LrExportSession` per job, strictly sequentially, on one work copy per photo.
- `catalog:createVirtualCopies()` acts on the selection: the source photos
  must be visible in the current grid. It is called outside any gate; Copy
  Name, snapshot and develop changes are written inside `withWriteAccessDo`
  (30 s timeout).
- Develop changes take effect when the write block ends (SDK 16.0): reset
  (`applyDevelopSnapshot`), preset (`applyDevelopPreset`, `presetAmount`) and
  kept corrections (`applyDevelopSettings`) each get their own block.
- Hypotheses to confirm in Lightroom: `applyDevelopSnapshot` inside a write
  block; an `LrExportSession` run from `processRenderedPhotos`; the develop
  keys of `CorrectionFilter` (the log lists every key kept).
- Matrix order: photo, then strength, then preset (spec example).
- A preset without native Amount produces one w100 job per photo whatever
  strengths are selected.
- The plan is rejected (no rendering) when two jobs would produce the same
  file, a path exceeds 259 characters, or an input is invalid.

## Checks

Syntax, with the compiler shipped in the SDK:

```powershell
Get-ChildItem plugin\LightroomPresetProof.lrdevplugin\*.lua | ForEach-Object { & "C:\App\LrC-SDK-16.0\Lua Compiler\win\luac.exe" -p $_.FullName }
```

Unit tests, from the repository root, with any Lua 5.1 interpreter:

```powershell
lua tests/lua/run_all.lua
```

Without a native interpreter, the `lupa` Python package (module `lupa.lua51`)
runs the same file; `os.exit` must be stubbed.
