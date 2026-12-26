# Debug Session Status

Updated: 2026-12-26

## Current status

- The media-picker issue is unresolved: the user reports that the Rainbow scene
  does not visibly respond to media changes.
- A traced comparison used `hepe sigil.png` in source slot 0 for both
  Kaleidoscope (scene 1) and Rainbow (scene 2). Both selections resolved to the
  same path, decoded a first frame, queued a 1920x1080 dirty upload, completed
  the 0.1-second crossfade, and passed `finalOpacity=1` to the final blend.
  The trace reports the active FX patch as Kaleidoscope and Rainbow,
  respectively. Selection, decoding, upload, and zero master opacity are
  therefore not indicated as the cause. The trace does not read back the FX
  output or final composited pixels, so it cannot prove the visible result.
- The picker slot label changes to the selected filename. After selection, the
  terminal prints `[App] State saved (scene=2)` and no media-load error was
  reported. This indicates the selection callback reached its successful save
  path, but does not verify that the new frame became visible.
- Media assignment previously reset the selected slot's opacity to `1.0` and
  marked it as a local override. That reset was removed. New assignments still
  reset rotation, zoom, and pan to neutral.
- Zoom has also been unreliable across scenes. The user reported it works in
  Kaleidoscope but not Rainbow, using MIDI, across all three slots, with
  pressure mappings disabled and after waiting several seconds. Local/global
  override routing, scene persistence, and interaction with transition
  animation were adjusted, but behavior has not been confirmed fixed.
- Follow-up report: media appears to leak across scene assignments, zoom seems
  global, and opacity does not survive scene changes. Code inspection found
  empty scene slots were not clearing the prior source, failed media loads
  could leave old pixels displayed, and the opacity migration sentinel
  overwrote local values whenever the global version was zero.

## Startup/render hang

Earlier startup traces stopped in `LIFNetwork::step()` while preparing CPU
input. A later run reached the end of that loop with 1024 neurons, completed
both LIF encoders, all FX passes, final blend, GPU wait, and performance-window
presentation. The initial LIF stall was not reproduced in that run; stability
during later interaction is unconfirmed.

## Changes made

- `src/app/App.mm`
  - Added local zoom override handling for MIDI and on-screen knob input.
  - Preserved saved scene zoom during scene initialization and scene switches.
  - Made manual zoom input take control of its slot during scene-transition
    animation.
  - Stopped media assignment from resetting the slot's opacity.
- `src/app/LIFNetwork.mm`
  - Bounded neuron count and logged the count at the previously observed
    startup stall.
- Earlier rendering work added changed-frame tracking, reusable Metal upload
  staging textures, and first-frame diagnostics in the compositor/app.
- Added opt-in `LIF_MEDIA_TRACE=1` logging across media selection, decoder
  first-frame output, dirty-buffer upload, crossfade progress, active FX patch,
  and the final blend opacity for the traced source slot.
- Media assignment now commits a scene path only after a valid first frame is
  decoded; failed picks leave the prior assignment intact, and the picker label
  changes only after success.
- Scene changes clear empty or failed media slots instead of displaying pixels
  left by the previously active scene.
- Scene opacity initialization is now tracked separately and persisted in
  state version 18, so valid local opacity values are not mistaken for
  uninitialized defaults. Pan/zoom transitions target the effective per-scene
  values, and a manual local/global opacity edit now takes control of its
  layer's ramp instead of being overwritten by the in-progress transition.

## Validation

- `cmake --build build --target lif_lova -j4` succeeded after the media-trace
  instrumentation, and the linked executable contains the `[MediaTrace]`
  log strings. The first attempted build was considered up-to-date because
  restored build artifacts had newer timestamps; a forced rebuild corrected
  this. Any previously running process must be restarted to use the traced
  executable.
- `git diff --check` passed.
- Live tracing verified both patch paths and the shared source/upload/opacity
  values, but the visible Rainbow result remains unverified.
- `cmake --build build --target lif_lova -j4` succeeded after the scene-state
  fixes.

## Next diagnostic step

If the Rainbow image still appears unchanged despite these successful handoffs,
the next step is to observe or read back the FX/output pixels. `composite`
reports the active FX patch, crossfade progress, and master opacity, while the
final shader uses `finalOpacity * fxOutputAlpha`; current trace does not measure
`fxOutputAlpha` or the displayed output.

For zoom, local mode is `Z`; `Shift+Z` and Shift Lock plus `Z` activate the
global override. Verify Shift Lock is off when testing per-scene zoom;
`[MediaTrace] zoom-write scope=...` and `opacity-write scope=...` now report
which state was actually changed.
