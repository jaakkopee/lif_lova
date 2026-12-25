# lif_lova

lif_lova is a live-performance audio and MIDI generation application for music performance first, and a video jockey compositor second.

It combines:

- LIF-to-MIDI note/chord output for external instruments
- live audio analysis (RMS + 8-band spectrum)
- 3 source layers
- 3 GPU FX slots
- 32 scene presets
- MIDI scene selection and knob control
- per-scene and global override controls for opacity, audio gain, and crossfade timing

The render path is Metal-based. Control, performance, and media windows use SFML + TGUI.

## What It Does

At runtime, the app:

- generates music-oriented control signals from LIF activity
- outputs LIF-driven MIDI notes/chords for live rigs
- loads still images or video into three source slots
- runs one FX patch per slot on the GPU
- composites the processed slots into a single 1920x1080 output
- mirrors that output into a control preview window
- reacts to live audio using RMS plus an 8-band spectrum
- restores scene state, media assignments, and knob values from disk

This is intended for performance use rather than offline rendering.

## Current Feature Set

- 3 source slots with independent media assignment
- 3 FX slots with two parameters per FX
- 32 MIDI-triggered scenes
- per-scene storage for:
  - FX params
  - local opacity
  - local audio gain
  - local image crossfade speed
  - local scene crossfade speed
  - image pan / zoom / rotation
  - media paths
  - LIF topology / neuron count state
- global override modes for:
  - opacity
  - audio gain
  - image crossfade speed
  - scene crossfade speed
- shift lock for staying in global override mode without holding Shift
- live audio input analysis (no input monitoring or passthrough)
- feedback-based and neural-style GPU effects

## Platform

This project currently targets:

- macOS
- Apple Silicon / Metal-capable hardware
- CMake-based local builds

## Dependencies

The project uses these libraries and frameworks:

- CMake 3.20+
- SFML 3
- TGUI
- RtMidi
- FFmpeg libraries (`libavcodec`, `libavformat`, `libavutil`, `libswscale`)
- OpenCV 4
- Apple frameworks:
  - Metal
  - MetalKit
  - Foundation
  - AppKit
  - CoreVideo
  - CoreMedia
  - AudioUnit
  - AudioToolbox
  - CoreAudio
  - AVFoundation
  - Accelerate

Homebrew install example:

```bash
brew install cmake sfml tgui rtmidi ffmpeg opencv
```

## Build

From the repository root:

```bash
mkdir -p build
cd build
cmake ..
cmake --build . --target lif_lova -j$(sysctl -n hw.ncpu)
```

You can also build the MIDI monitor tool:

```bash
cmake --build . --target midi_monitor -j$(sysctl -n hw.ncpu)
```

## Run

From the build directory:

```bash
./lif_lova
```

The build copies the Metal shader file next to the executable as:

```text
build/vjay_shaders.metal
```

The app expects that file to exist at runtime.

## Windows

The application opens five windows. The control, Audio & MIDI, media picker, and
pressure-mapping windows are placed on the primary display. The performance
output uses the second display when available; otherwise it opens in a regular
960x540 window.

### Control window

The left side shows the current scene, active knob mode, MIDI CC numbers, and
Shift Lock status. Six rotary controls are arranged in two rows of three. Drag a
knob vertically to change it: dragging up increases its value and dragging down
decreases it. The numeric value and the parameter name are shown below each
knob. The right side is a live composite preview.

Knobs are numbered 0–5 from left to right, top row first. Their assignments
depend on the active mode:

| Mode | Knob assignments |
|---|---|
| FX Param (default) | Each adjacent pair controls Param 1 and Param 2 for FX slots 0, 1, and 2: knobs 0–1, 2–3, and 4–5. |
| Layer Opacity | Knobs 0, 2, and 4 control the opacity of FX slots 0, 1, and 2. Odd-numbered knobs are inactive. |
| Audio Gain | Knobs 0, 2, and 4 control audio gain for FX slots 0, 1, and 2, from 0x to 8x. Odd-numbered knobs are inactive. |
| Image Rotate | Knobs 0, 2, and 4 rotate source slots 0, 1, and 2. Odd-numbered knobs are inactive. |
| Image Zoom | Knobs 0, 2, and 4 zoom source slots 0, 1, and 2. Odd-numbered knobs are inactive. |
| Image Pan | Knob pairs 0–1, 2–3, and 4–5 control horizontal and vertical pan for source slots 0, 1, and 2. |
| Image Crossfade | Knobs 0, 2, and 4 set the image-load crossfade speed for source slots 0, 1, and 2. |
| Scene Crossfade | Knobs 0, 2, and 4 set the scene-change pan/zoom transition duration for source slots 0, 1, and 2. |

The mode keys are held while adjusting knobs. Shift selects the global
override for modes that have one. A global value takes priority until that
scene's corresponding local value is changed again. The control window has no
on-screen scene buttons: select scenes with MIDI notes (see [MIDI](#midi)).

### Audio & MIDI window

This vertically scrollable window contains:

- **Pressure meter**: shows incoming channel-pressure level on MIDI channel 10.
- **Audio Spectrum meter**: shows the eight frequency bands from the selected
  macOS default input. The app analyzes input only; it does not monitor or play
  the input through the system output.
- **LIF MIDI controls**:
  - Enable/disable LIF-to-MIDI output and view its status.
  - Cycle the voicing style: Pop, Rock, Jazz, Blues, or Percussion.
  - Cycle the modal scale: Ionian, Dorian, Phrygian, Lydian, Mixolydian,
    Aeolian, Locrian, Ionian+4, Dorian+4, or Aeolian+7.
  - Select Auto or Manual mode source. For custom modes, select a degree and
    adjust its interval in semitones; Reset restores the built-in custom-mode
    intervals.
  - Set the MIDI key, tonal root, and minimum/maximum output note range.
- **Audio Bypass**: zeros audio bands sent to visual effects and clears the
  meter display. Audio capture continues.
- **MIDI Settings**: expand the section to select a MIDI input and output port.
  The app initially prefers ports whose names contain `MPD218` and `IAC Driver`
  respectively, falling back to the first available port.
- **Rhythm Transient Engine**:
  - Toggle the pattern engine and cycle Divisive, Additive, and Hybrid
    strategies.
  - Adjust tempo by 2 BPM per button press and pattern gain by 0.05.
  - Edit comma-separated divisive groups, additive groups, 16 step weights,
    and 16 step lengths, then choose **Apply Rhythm Pattern**. Additive groups
    must sum to 16; weights are in the 0–2 range and lengths in the 0.1–3 range.
    Validation feedback appears in the Rhythm status label.
  - View the scrolling 16-bin history, with audio bins in blue and transient
    bins in orange.
- **LIF Tone Synth controls**: the toggle and volume controls remain visible,
  but synth playback is currently disabled. They do not produce audio.

### Pressure Control window

Each row has an enable checkbox, a signed amount slider from -1.00 to +1.00,
and a numeric value. Enabled mappings apply incoming MIDI channel pressure on
channel 10 to the current scene. The available targets are:

- Zoom, rotation, opacity, and audio gain for each of the three slots.
- Horizontal and vertical pan for each source slot.
- Param 0 and Param 1 for each FX slot.

Mappings are stored per scene. Enabling a mapping with an amount of zero sets
its amount to +0.35 so that it has an immediate visible effect.

### Media Picker window

Use the three **Slot** buttons to choose which source slot will receive a file.
The scrollable list shows discovered media; selecting a row loads it into the
active slot. **Browse…** opens the native macOS picker. **Deep Scan** searches
the configured media root recursively; the initial scan only checks its
top-level directory. Supported file types include common still images and
videos (`jpg`, `jpeg`, `png`, `bmp`, `tif`/`tiff`, `gif`, `webp`, `heic`,
`mp4`, `mov`, `avi`, `mkv`, and `webm`).

### Performance window

This window displays the final composite without control widgets. It fills the
second display when one is available and preserves the output aspect ratio; on
a single-display setup it opens as a regular window.

Closing the control or performance window ends the main application loop.
Closing a companion window only closes that window.

### Typical setup

1. Assign an image or video to each desired source slot in the Media Picker.
2. Choose MIDI input/output ports in **MIDI Settings**, if needed.
3. Select a scene using a MIDI note, then adjust FX parameters with the six
   control-window knobs or a supported MIDI controller.
4. Set the system's default audio input in macOS to drive audio-reactive effects.
   Use **Audio Bypass** to temporarily disable audio injection without stopping
   capture.

## Layer Model

The compositor works as three source/FX pairs:

```text
Source 0 -> FX 0
Source 1 -> FX 1
Source 2 -> FX 2
```

In implementation terms:

```text
Layer 0  source
Layer 1  FX for layer 0
Layer 2  source
Layer 3  FX for layer 2
Layer 4  source
Layer 5  FX for layer 4
```

Each source is optionally:

- crossfaded
- rotated
- zoomed
- panned

Then the corresponding FX kernel runs on it, and the three processed groups are alpha-composited into the final frame.

## Audio Analysis

Audio is captured from the default input device and analyzed in real time.

Available analysis data:

- RMS level
- 8-band log-scaled spectrum

Band layout:

1. Sub-bass: 20-60 Hz
2. Bass: 60-250 Hz
3. Lo-mid: 250-500 Hz
4. Mid: 500-2000 Hz
5. Hi-mid: 2000-4000 Hz
6. Presence: 4000-6000 Hz
7. Brilliance: 6000-12000 Hz
8. Air: 12000-20000 Hz

Audio data is injected into FX kernels every frame. Many effects already respond to RMS and selected bands.

## MIDI

### Knobs

The app listens to six knob CCs:

```text
CC 3, 9, 12, 13, 14, 15
```

These map to knob indices 0-5.

### Scene Select

Scenes are selected by MIDI note-on events from:

```text
32 scenes starting at MIDI note 36
```

In code, scene notes start at MIDI note 36 and cover 32 scenes:

- bank A: scene 0-15 = C2 (36) to D#3 (51)
- bank B: scene 16-31 = E3 (52) to G4 (67)

## Keyboard Controls

These shortcuts select the corresponding six-knob mode while held:

| Shortcut | Knob mode |
|---|---|
| `R` / `Shift+R` | Local / global image rotation |
| `Z` / `Shift+Z` | Local / global image zoom |
| `P` | Image pan |
| `O` / `Shift+O` | Local / global FX opacity |
| `G` / `Shift+G` | Local / global FX audio gain |
| `X` / `Shift+X` | Local / global image-load crossfade speed |
| `C` / `Shift+C` | Local / global scene-change transition speed |

Double-press `Shift` within 200 ms to toggle Shift Lock. While it is on,
Shift-based global modes work without holding Shift; the Control window shows
the lock state.

Other shortcuts are handled by the Audio & MIDI window:

| Key | Action |
|---|---|
| `M` | Toggle LIF-to-MIDI output |
| `B` | Toggle audio bypass |
| `[` / `]` | Lower / raise the LIF MIDI key by one semitone |
| `K` | Toggle the LIF tone state |
| `-` / `=` | Lower / raise the LIF tone volume |

The LIF tone toggle and volume controls currently have no audible effect
because synth playback is disabled. See [key_modifiers.md](key_modifiers.md)
for additional modifier details.

## State Model

Scene state is the main source of truth.

Each scene stores:

- knob values for all control modes
- per-scene image paths
- local crossfade timing
- local opacity values
- local audio gain values
- LIF-related state

Global override values are stored separately for:

- opacity
- audio gain
- image crossfade speed
- scene crossfade speed

Override behavior:

- local values are used by default
- when a global override is changed, it becomes authoritative
- if the local scene value is touched afterward, that scene takes control again

State is persisted to:

```text
~/.lif_lova_state
```

## Crossfade Behavior

There are two independent crossfade systems:

### Image Crossfade

Used when the source image/video in a slot changes.

- local control: `X`
- global override: `Shift+X`

### Scene Crossfade Timing

Used to define the timing used when changing scenes for pan/zoom transition behavior.

- local control: `C`
- global override: `Shift+C`

Crossfade durations are normalized on the knob side and mapped to approximately:

```text
0.1 to 8.0 seconds
```

## FX Patches

The project currently includes these FX patch IDs:

- Passthrough
- Blur
- Chromatic Aberration
- Hue Cycle
- Video Glitch
- Kaleidoscope
- Wave Distort
- Edge Ink
- Mold Trails
- Fractal
- Pixelate
- Rainbow Shift
- Julia Fractal
- Feedback Zoom
- Circle Quilt
- CA Glow
- Bitplane Reactor
- LIF Modulate
- LIF Replace
- Vignette
- Ripple
- Lens Distort
- Swirl
- RGB Modulate
- Color Temp
- Scanline
- Strobe

### Parameter Map

Each FX exposes up to two parameters.

| FX | Param 1 | Param 2 |
|---|---|---|
| Passthrough | - | - |
| Blur | Kernel Size | - |
| Chromatic Aberration | Offset (px) | - |
| Hue Cycle | Speed | Time Offset |
| Video Glitch | Displace | Chan Shift |
| Kaleidoscope | Segments | Rotation |
| Wave Distort | Amplitude | Frequency |
| Edge Ink | Threshold | Edge Strength |
| Mold Trails | Sensor Angle | Decay |
| Fractal / Julia Fractal | C real | C imag |
| Pixelate | Block Size | - |
| Rainbow Shift | Speed | Wave Scale |
| Feedback Zoom | Zoom Delta | Rotate Delta |
| Circle Quilt | Grid Cols | Radius Scale |
| CA Glow | Threshold | Glow Spread |
| Bitplane Reactor | CA Rule | Threshold |
| LIF Modulate / LIF Replace | Influence | Topology |
| Vignette | Strength | Radius |
| Ripple | Amplitude | Wavelength |
| Lens Distort | Strength | Zoom |
| Swirl | Angle | Radius |
| RGB Modulate | Red Gain | Blue Gain |
| Color Temp | Temperature | Contrast |
| Scanline | Intensity | Density |
| Strobe | Rate | Duty |

## Scene Presets

Current built-in scenes are split into two MIDI banks.

Bank A (C2..D#3, scenes 0-15):

| # | Name | FX 0 | FX 1 | FX 2 |
|---|---|---|---|---|
| 0 | Fade to Black | Passthrough | Passthrough | LIF Modulate |
| 1 | Kaleidoscope | Kaleidoscope | Hue Cycle | LIF Modulate |
| 2 | Rainbow | Rainbow Shift | Rainbow Shift | LIF Modulate |
| 3 | Pixelate | Pixelate | Hue Cycle | LIF Modulate |
| 4 | Julia | Julia Fractal | Chromatic Aberr | LIF Modulate |
| 5 | Glitch Storm | Video Glitch | Wave Distort | LIF Replace |
| 6 | Feedback Tunnel | Feedback Zoom | Hue Cycle | LIF Replace |
| 7 | Circle Quilt | Circle Quilt | Passthrough | LIF Modulate |
| 8 | CA Glow | CA Glow | CA Glow | LIF Modulate |
| 9 | Bitplane | Bitplane Reactor | Passthrough | LIF Modulate |
| 10 | Blur Haze | Blur | Blur | LIF Modulate |
| 11 | Ink Rainbow | Edge Ink | Rainbow Shift | LIF Modulate |
| 12 | Deep Space | Julia Fractal | Feedback Zoom | LIF Replace |
| 13 | Total Chaos | Video Glitch | Kaleidoscope | LIF Replace |
| 14 | Neural Pulse | LIF Modulate | Hue Cycle | Passthrough |
| 15 | Spike Storm | LIF Replace | Kaleidoscope | Video Glitch |

Bank B (E3..G4, scenes 16-31):

| # | Name | FX 0 | FX 1 | FX 2 |
|---|---|---|---|---|
| 16 | Noise Warp Loop | Ripple | Feedback Zoom | LIF Modulate |
| 17 | Audio Kaleido Hue | Kaleidoscope | Hue Cycle | LIF Modulate |
| 18 | Julia Glitch | Julia Fractal | Video Glitch | LIF Replace |
| 19 | Physarum Echo | Scanline | Feedback Zoom | LIF Modulate |
| 20 | Reactor Bloom | Bitplane Reactor | CA Glow | LIF Replace |
| 21 | Quilt Ink | Circle Quilt | Edge Ink | LIF Modulate |
| 22 | Waveform Shear | Ripple | Pixelate | LIF Modulate |
| 23 | Triplet Strobe | Strobe | Kaleidoscope | LIF Replace |
| 24 | Diffuse Bloom | Vignette | CA Glow | LIF Modulate |
| 25 | Lens Swirl | Lens Distort | Swirl | LIF Modulate |
| 26 | Neon Contour | Vignette | Edge Ink | LIF Modulate |
| 27 | Mirror Shatter | Kaleidoscope | Pixelate | LIF Replace |
| 28 | Diffuse Reactor | Bitplane Reactor | Blur | LIF Replace |
| 29 | Fractal Displacer | Julia Fractal | Lens Distort | LIF Replace |
| 30 | Psy Modulator | RGB Modulate | Hue Cycle | LIF Replace |
| 31 | Shadow Morph | Edge Ink | Blur | LIF Replace |

## Project Structure

Key source files:

```text
src/app/App.mm                      app orchestration, scene logic, control routing
src/app/App.h                       app state structures and interfaces
src/app/MetalCompositor.mm          Metal render and compute pipeline
src/app/MetalCompositor.h           compositor interface and shared shader params
src/app/AudioAnalyzer.mm            live audio capture and analysis
src/app/AudioAnalyzer.h             audio analysis API and band layout
src/app/LayerManager.cpp            source/media layer state management
src/app/VideoDecoder.cpp            video decode path
src/app/MidiRouter.cpp              MIDI input routing
src/app/ControlWindow.cpp           control UI and keyboard handling
src/app/PerformanceWindow.cpp       performance output window
src/app/MediaPickerWindow.mm        media browser and slot assignment UI
src/app/Constants.h                 scene list, FX IDs, MIDI constants
src/app/shaders/vjay_shaders.metal  all Metal kernels
src/midi_monitor/                   standalone MIDI monitor tool
```

## Runtime Notes

- The media picker root is currently wired for the local stash layout used by this project.
- The app saves state aggressively so scene and media changes survive restarts.
- Audio bypass only disables audio injection into FX; it does not disable rendering.
- Shift Lock affects only Shift-based keyboard modifier interpretation in the control window.

## Troubleshooting

### App starts but GPU compositing is missing

Check that:

- Metal is available on the machine
- `build/vjay_shaders.metal` exists
- the shader file compiled successfully during build

### No audio reaction

Check that:

- the app has microphone/input permission if needed
- a valid input device is available
- audio bypass is not enabled
- the relevant FX slot has non-zero audio gain

### Knobs appear to do nothing

Check that:

- the expected modifier key is held
- Shift Lock is not forcing you into a global mode unexpectedly
- your MIDI controller is sending the expected CC numbers

### Scene values seem overridden

This is usually due to a global override mode having been edited recently.
Touch the local scene value again to reclaim control for that scene.

## Development Notes

Useful files while changing behavior:

- [key_modifiers.md](key_modifiers.md): keyboard control reference
- [FX_BrainStorm.md](FX_BrainStorm.md): effect ideas and notes

Useful build command:

```bash
cmake --build build --target lif_lova -j4
```

## Status

This README is intended to describe the current codebase rather than planned behavior. If controls change again, update [key_modifiers.md](key_modifiers.md) alongside this file.
