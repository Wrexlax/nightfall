# The engine in the Steam Frame package

The package's `Nightfall.arm64` is Godot 4.7-stable built from Godot's
source with the patches in this folder, not Godot's official download.

## What it is for, and what it costs

Foveated rendering on the Frame needs the fix in patch 0001. With it the
driver (Mesa Turnip) may draw the scene in its tiled mode, which foveation
needs and which is slow for Nightfall's scene when nothing is foveated.
Measured on the headset, curved screen 7.6 m wide at 6 m, fade 50%, glow on,
3408 per eye, with Godot's own fixed-centre density map:

| Engine | Foveation | GPU time per frame |
|---|---|---|
| official | none possible | 6.2 ms |
| patched | off, driver left to choose | 12.6 to 13.4 ms |
| patched | Low / Medium / High, set at start | 7.4 / 7.2 / 7.2 ms |
| patched | High, PT Fade 0% | 6.3 ms |
| patched | any level after a second change while running | 14 to 15 ms (foveation no longer applied) |

So the driver is asked for direct drawing whenever Advanced > Foveation is
Off: through Turnip's switches file (`TU_DEBUG_FILE`, switch `sysmem`,
docs.mesa3d.org/drivers/freedreno.html), which the driver re-reads while
running, so the choice can follow the option. A change of level rebuilds the
eye pictures (see `SettingsController.apply_foveation`): the engine asks for
the runtime's foveation only when a swapchain is created with the level
above 0, and a level changed on a live swapchain stops foveation. With
SteamVR's eye-tracked map in use, curved screen 8.7 m wide at 6 m: High
5.0 ms, Medium 6.3 ms, Off 8.3 ms.

SteamVR starts every app with `TU_AUTOTUNE_FLAGS=preempt_optimize`, which
Mesa's page says forces the tiled mode when the compositor is kept waiting.

## The patches

| Patch | What | Keep until |
|---|---|---|
| `0001-by-region-subpass-dependencies.patch` | Godot PR 124811, unchanged | a Godot release contains it |
| `0002-temporary-diagnostics.patch` | log lines only: what the runtime answers for the eye gaze pose (`OpenXR: eye gaze reading: ...`); whether each swapchain is created with the runtime's foveation; whose density map is in use; what the runtime reports for the eye-tracked sharp area; once a second, how the runtime paces the app's frames (`OpenXR: frame pacing: ...`) and how long each call into the runtime took per frame (`OpenXR: frame parts: ...`) | the questions they answer are settled; then drop it |
| `0003-background-opacity-in-xr.patch` | PT Fade: in the stereo (XR) picture, a transparent background drawn with a custom background colour keeps that colour's opacity | Godot offers the same; not proposed upstream yet |
| `0004-no-debug-suffix-in-the-title.patch` | The window's title is the project's name, without the " (DEBUG)" that a debug export template adds (at start in `main/main.cpp`, and again whenever the title is refreshed in `scene/main/window.cpp`). The title is the name SteamOS shows for the running app, and the Frame build is released on a debug template. An app cannot undo it: its own `window_set_title` is overwritten at the next refresh | the Frame build moves to a release template |
| `0005-hidden-layers-keep-their-swapchain.patch` | Hiding an OpenXR composition layer takes it out of the frame but keeps its swapchain (`OpenXRCompositionLayerExtension::composition_layer_suspend()`); stock Godot frees the swapchain at every hide and makes a new one at every show, which SteamVR then has to take in, so opening or closing the menu or keyboard almost always costs a late frame | Godot does the same; not proposed upstream yet |
| `0006-free-old-swapchains-first.patch` | When the eye pictures are rebuilt (a foveation change, a new size), the old swapchains are freed before the new ones are made, after the graphics chip finishes the frames that drew into them (`RenderingDevice::stall_for_previous_frames()`); the same for frame synthesis's motion and depth swapchains. Stock Godot makes the new ones first and frees the old a frame later, so for that moment the runtime holds both: with frame synthesis on, SteamVR refuses the new ones (`XR_ERROR_LIMIT_REACHED`) and every later frame fails. If making them fails anyway, the frame is left empty and it tries again 30 frames later | Godot does the same; not proposed upstream yet |
| `0007-eye-pictures-follow-the-viewport-size.patch` | The eye pictures are made the size the XR viewport draws at this frame (its render target's size), rather than the size the new render target size multiplier asks for. A new multiplier reaches the drawing thread at once, but the viewport takes its new size from it a frame later, so for one frame at every eye-picture size change the new swapchain and the viewport's own buffers would differ in size: "All textures in a framebuffer should be the same size", then a run of pipeline errors and a flash | Godot fixes the race; worth proposing upstream |

The engine can go back to Godot's official template once 0001 is released
and 0003 is either upstream or no longer wanted.

### 0001: why foveation needs it

On the Frame, stock Godot 4.7 draws the 3D scene in "subpasses" whose
dependencies lack `VK_DEPENDENCY_BY_REGION_BIT`. The Frame's graphics driver
(Mesa Turnip) then cannot keep them in its tiled mode, and outside that mode
foveated rendering does nothing. Reported as Godot issue 124141; the fix is
Godot pull request 124811 by David Snopek, one added line.

### 0003: why PT Fade needs it

Passthrough shows wherever the eye picture is transparent, so a background
of black at 40% opacity would be a 40% fade. Stock Godot's Mobile renderer
can't deliver that: it clears a transparent viewport's background to fully
transparent whatever the background colour says, and its 3D buffer has only
2 bits of alpha (clear, a third, two thirds, solid). A drawn fade (a dark
shell around the viewer with a pixel pattern to imitate the in-between
opacities) costs frame time, shows faint rings, and shows a brightness step
at the edge of the foveated area, so **without this patch there is no PT
Fade on the Frame**.

The patch leaves the 3D buffer alone and hands the background colour's
opacity to the tonemapper, the last step, which writes to the 8-bit eye
picture: `alpha = mix(background_opacity, 1, alpha)`. That equals a black
surface of that opacity behind everything else, costs nothing, and has every
step. It applies only where all of these hold, so nothing else changes:
the viewport is transparent, the picture is stereo (XR), and the
environment's background is a custom colour. Not done for SMAA, whose
intermediate buffer is 10-bit again (Nightfall on the Frame offers FXAA).

### The build's name

The build is given a name, `nightfall<N>`, with N the number of the last
patch it carries (`BUILD_NAME` below); this one reports itself as
`4.7.stable.nightfall7`. The app reads it (`FrameEngine.patch_level()`,
`src/frame_engine.gd`) and uses what that engine can do; on any other engine
it keeps to what stock Godot does (no PT Fade). **When a patch is added,
raise the number in the build command and add a constant in
`frame_engine.gd`.**

## How it is built

```
git clone --depth 1 --branch 4.7-stable https://github.com/godotengine/godot.git godot-4.7
git clone --depth 1 --branch 4.8.1 https://github.com/SCons/scons.git scons   # where pip can't install it
cd godot-4.7
git apply ../nightfall/steam-frame/engine/*.patch
PATH="$FRAME_SDK/bin:$PATH" BUILD_NAME=nightfall7 python3 ../scons/scripts/scons.py \
    platform=linuxbsd arch=arm64 target=template_debug production=yes lto=none -j$(nproc)
# -> bin/godot.linuxbsd.template_debug.arm64  (already stripped)
FRAME_ENGINE=$PWD/bin/godot.linuxbsd.template_debug.arm64 ../nightfall/steam-frame/build-frame.sh mybuild
```

`FRAME_SDK` is the same Godot buildroot SDK the native library is built with
(see `../README.md`). About 4 minutes on 32 cores, 36 on two, for the first
build; a changed file takes a minute or two.

Shader changes can be checked before a headset run by compiling the shader
with the engine's own copy of glslang (`thirdparty/glslang`); the engine
compiles its shaders on the device, so a mistake in one would otherwise show
first as a black picture there. 0003's shader was checked this way in all
eight of its variants.

## Debug symbols

The engine in the package is stripped: a crash report gives addresses only
(SteamOS's report: `Nightfall.arm64+0x40c674`). The same command with
`debug_symbols=yes` added, then stripped with the SDK's
`aarch64-godot-linux-gnu-strip --strip-all`, gives the same program section
for section (code, data and their addresses are identical; one byte of the
ELF header, its OS/ABI field, differs). So symbols split off that build with
`objcopy --only-keep-debug` fit the shipped engine.

To read a crash report's addresses, add the first load address (0x400000)
and look them up:

```
aarch64-godot-linux-gnu-addr2line -f -C -i -e Nightfall.arm64.debug 0x80c674
```

For example, an exit abort (`free(): double free`) reads as
`uninitialize_openxr_module` -> `Object::~Object` (the OpenXR interface's
signal connections) -> `Callable::~Callable` ->
`GDScript::UpdatableFuncPtr::~UpdatableFuncPtr`: a GDScript lambda connected
to the interface freed after the scripts. Connecting such signals as method
callables avoids it.

When an engine patch is added, the symbols must be made again with it.

## Differences from the official template

- No Wayland support (`wayland-scanner` was not on the build machine). The
  Frame runs Nightfall under X11.
- No AccessKit screen-reader driver (its libraries were not fetched).
- No link-time optimisation (`lto=none`; the official build uses full LTO,
  which needs more memory than the build machine had). Slightly slower code.

Godot is MIT-licensed; a modified engine may be shipped. Say so wherever the
port is shared.
