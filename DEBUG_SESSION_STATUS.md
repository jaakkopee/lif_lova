# Debug Session Status

Updated: 2026-12-26

## Current status

- The user reports that Rainbow's second media slot does not accept a picked
  image. The latest picker trace does not show a Slot 2 attempt: the picker
  started with `sourceSlot=0`, the file click targeted `sourceSlot=0`, and
  `demon skull.png` was accepted, decoded, and queued for upload in Slot 1.
  No `picker-active-slot sourceSlot=1` event appears in that capture.
- The latest zoom trace does show writes for `sourceSlot=1` (UI Slot 2), so
  zoom input reached the second source slot. The media click and opacity trace
  target different slots; do not infer Slot 2 media assignment from them.
- A traced comparison used `hepe sigil.png` in source slot 0 for both
  Kaleidoscope (scene 1) and Rainbow (scene 2). Both selections resolved to the
  same path, decoded a first frame, queued a 1920x1080 dirty upload, completed
  the 0.1-second crossfade, and passed `finalOpacity=1` to the final blend.
  The trace reports the active FX patch as Kaleidoscope and Rainbow,
  respectively. Selection, decoding, upload, and zero master opacity are
  therefore not indicated as the cause. The trace does not read back the FX
  output or final composited pixels, so it cannot prove the visible result.
- LIF diagnostics for Rainbow (scene 2, FX/source slot 2) show one active
  driver, influence 1, and available network, state texture, and pipeline.
  The LIF pass changes pixels (`changedPixelPct` about 12.4% in the latest
  capture), so it is executing rather than being skipped. That capture's
  source image alpha averaged about 0.08 and FX-layer opacity was about 0.945;
  its effective coverage is therefore low. The readback compares LIF pass
  input/output, not the final displayed composite.
- The picker slot label changes to the selected filename. After selection, the
  latest Slot 1 attempt prints a successful callback result, first-frame
  decode, and dirty upload. This verifies that Slot 1 path, not the reported
  Slot 2 path.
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
- Added LIF driver/resource/pipeline tracing and an opt-in one-second readback
  comparison of the LIF pass input and output pixels. Missing LIF resources now
  produce an explicit log and use passthrough instead of dispatching a LIF
  shader without its required state texture.
- Corrected the media-trace scene index during saved-scene restoration.
- Added picker traces for active-slot changes, file clicks, and assignment
  results to distinguish slot-button targeting from media-load failure.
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
- `cmake --build build --target lif_lova -j4` succeeded after the LIF pixel and
  picker interaction diagnostics; `git diff --check` passed.
- Latest live output confirms the picker callback accepted and uploaded a
  file for source slot 0 only. It does not show the user-reported source slot 1
  media attempt.

## Next diagnostic step

For the reported second-slot media issue, click the UI's **Slot 2** button and
confirm the picker label says `Active slot: 2`, then click a media file. The
trace should show `picker-active-slot sourceSlot=1`, followed by
`picker-file-click sourceSlot=1`, `selection scene=2 sourceSlot=1`, decoder
success, and `picker-file-result sourceSlot=1 accepted=1`. If the active-slot
event does not appear, investigate the picker button/event handling; if it
does appear but the assignment is rejected, follow the decoder/load error.

The LIF pass itself is producing changed pixels. To confirm why that change is
not apparent in the final display, compare with an opaque image in Rainbow's
third source slot and inspect the final composite/output separately.

For zoom, local mode is `Z`; `Shift+Z` and Shift Lock plus `Z` activate the
global override. Verify Shift Lock is off when testing per-scene zoom;
`[MediaTrace] zoom-write scope=...` and `opacity-write scope=...` now report
which state was actually changed.
