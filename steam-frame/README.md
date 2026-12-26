# Steam Frame build

Everything needed to turn this tree into the package that installs on the
Frame.

```
steam-frame/build-frame.sh mybuild ->  $FRAME_NATIVE/NightfallFrame-phasemybuild.tar.gz
```

## What goes into a package

| Part | Where it comes from |
|---|---|
| `Nightfall.arm64` | Godot 4.7-stable's Linux arm64 *debug* export template, built here from Godot's source with the patches in [`engine/`](engine/README.md), passed as `FRAME_ENGINE`. |
| `Nightfall.pck` | `godot --export-pack NightfallSteamFrame` (preset in `export_presets.cfg`, feature tag `steamframe`). Needs the Godot 4.7 editor for the build machine. |
| `addons/.../libnightfall-stream.linux.template_debug.arm64.so` | `addons/nightfall-stream` cross-compiled with `NIGHTFALL_PLATFORM=steamos`. Named "debug" because the debug engine template asks for that name; it is a Release build. |
| `nightfall.sh`, `install.sh`, `steam_cef.py`, art, licences, ... | `steam-frame/package/` |
| `VERSION` | the build name given to the script |

## Tools

- **Compiler and sysroot:** Godot's buildroot SDK,
  `aarch64-godot-linux-gnu_sdk-buildroot.tar.bz2` from
  github.com/godotengine/buildroot, release `godot-2023.08.x-4` (GCC 13.2,
  glibc 2.28). Unpack it and run its `relocate-sdk.sh` once.
- **vcpkg** (github.com/microsoft/vcpkg, bootstrapped). The baseline is pinned
  in `addons/nightfall-stream/vcpkg-configuration.json`.
- **Godot 4.7-stable editor**, **cmake**, **ninja**, **pkg-config**, **perl**.

## Dependencies and how their sources are fetched

FFmpeg 7.1.2, OpenSSL 3.6.0, curl 8.17.0, Opus 1.5.2, zlib 1.3.1, simde,
godot-cpp 4.4 and moonlight-common-c are built by vcpkg as static, position
independent arm64 libraries and linked into the one `.so`.

`toolchain/overlay-ports/` holds copies of the vcpkg ports with one change:
sources are fetched with `vcpkg_from_git` at a pinned commit instead of
`vcpkg_from_github`'s archive download. The workspace this was set up in
could reach GitHub through git and release downloads but not its `/archive/`
URLs. The commit each version tag resolved to is in
`toolchain/source-pins.txt`; git checks the content against that commit ID.
`pkgconf` is a placeholder that runs the build machine's own `pkg-config`.
On a machine with normal internet access these overlays can simply be
dropped (`--overlay-ports` removed) to use vcpkg's own ports.

## The stream library's moonlight-common-c

`toolchain/overlay-ports/moonlight-common-c/` applies five patches to
moonlight-common-c at its pinned commit: install rules, header fixes, the
PyroWave codec, the second link (0004) and no early loss guess
without reference frame invalidation (0005). `toolchain/stream-harness/`
feeds recorded packet orders (late packets, real losses, a whole frame lost,
packets arriving twice over two links) through the real `RtpVideoQueue.c`
and `VideoDepacketizer.c` on the build machine:

```
cd steam-frame/toolchain/stream-harness && ./build.sh <moonlight-common-c>/src ./h && ./h q
```

## Notes

- The Frame build deliberately finds none of avahi, pipewire, systemd or X11
  (`PKG_CONFIG_LIBDIR` points at an empty folder, X11 lookup is disabled), so
  the library depends only on glibc, libstdc++ and libgcc.
- `toolchain/toolchain-frame.cmake` sets `-fPIC` for everything; without it
  the static libraries can't be linked into the shared library.

## Records kept with the port

- `CHANGELOG.md`: what changed in each release, newest first. Update
  it for each release.

## Logs and privacy

- The app's own logs (`~/Games/NightfallFrame/logs/` on the headset) are
  written as they come and stay on the headset.
- The copy meant for sending (`~/Downloads/Nightfall-logs/`) goes through
  `package/share_log.py`, which masks network addresses, ids, keys and
  names. `python3 steam-frame/test_share_log.py` checks what it masks and
  what it leaves alone; add a case there whenever a new kind of detail turns
  up in a log.
- New log lines: never a PC's name, a PIN, a key or a certificate, and
  nothing that was said to voice typing. Addresses and ids are tolerated in
  the app's own log because the cleaner covers them, not as a habit.

## On-headset depth (AI 3D without Meteor)

The Frame can make AI 3D's depth itself:
`addons/nightfall-stream/src/video/frame_depth_engine.h` runs a ZipDepth
model on the processor with LiteRT (TensorFlow Lite) and XNNPACK, and takes
its pictures straight from the video decoder. Meteor's depth still comes
first when the PC offers it.

To build it:

1. `steam-frame/build-litert.sh arm64` once (about 45 minutes on two cores).
   It leaves `$FRAME_NATIVE/litert/dist-arm64/`, which the library's CMake
   build finds by itself. Without it the build works as before and the
   package has no on-headset depth.
2. Put the three `.tflite` models named in `depth-models.sha256` in
   `$FRAME_NATIVE/depth_models/`. They are tB0nE's EdgePad models, made from
   ZipDepth (Fabio Tosi's, MIT licensed): the wide one is retrained, 256 and
   384 keep ZipDepth's original training. `build-frame.sh` checks them
   against that list and puts them in the package's `depth_models/` folder.

3. For the depth models on the graphics chip: `steam-frame/build-ncnn.sh
   arm64` once (about 25 minutes). It fetches ncnn at the revision upstream
   pins, applies `ncnn-low-priority.patch` (the one change to ncnn; the file
   says why) and leaves `$FRAME_NATIVE/ncnn/dist-arm64/`. The models are the
   six ncnn files named in `depth-models-gpu.sha256`, also tB0nE's EdgePad
   models, in `$FRAME_NATIVE/depth_models/` too. Without ncnn the build works
   and the choice is not offered.

To test it without a headset: `build-litert.sh x64`, then configure the
library for this machine with `-DFRAME_LITERT_DIR=$FRAME_NATIVE/litert/dist-x64
-DNIGHTFALL_BUILD_FRAME_DEPTH_TEST=ON` (and, after `build-ncnn.sh x64`,
`-DFRAME_NCNN_DIR=$FRAME_NATIVE/ncnn/dist-x64`) and run
`frame_depth_test $FRAME_NATIVE/depth_models`. It checks the picture shrink,
the smoothing, and that each model loads and puts a floor's near end nearer
than the sky. Its timings are this machine's, not the headset's.
