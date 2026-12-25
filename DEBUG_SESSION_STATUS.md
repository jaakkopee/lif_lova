# Debug Session Status

Updated: 2026-12-25

## Current status

- The media-picker issue is unresolved: the user reports that the Rainbow scene
  does not visibly respond to media changes.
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

## Validation

- `cmake --build build --target lif_lova -j2` succeeded after the latest
  opacity change.
- `git diff --check` passed.
- No automated or live GUI test has verified the Rainbow media-change behavior.

## Next diagnostic step

Instrument one media selection end-to-end with scene index, source slot,
resolved path, decoder first-frame result, dirty-buffer upload, crossfade
progress, and effective opacity. Compare the Rainbow result with Kaleidoscope
to determine whether the problem is in selection/loading, upload, or final
layer compositing. Avoid inferring success from the picker label alone.
