# Licences

The texts shown under Settings > About > Licences (`src/licences.gd` lists
the components and which file each uses). Exported with the app
(`export_presets.cfg` includes `licences/*.txt`).

Collected on 2026-10-08 from the sources the release builds use:

| Files | From |
| --- | --- |
| `GPL-3.0.txt` | The repository's `LICENSE` |
| `GPL-2.0.txt`, `curl.txt`, `opus.txt`, `zlib.txt`, `simde.txt`, `godot-cpp.txt` | vcpkg's `share/<port>/copyright` for arm64-android (FFmpeg's is the GPL v2, as built with `gpl`) |
| `enet.txt`, `nanors.txt` | moonlight-common-c's bundled `enet/` and `nanors/` |
| `Apache-2.0.txt` | The OpenXR loader's licence (`addons/godotopenxrvendors/khronos/LICENSE`) |
| `meta-openxr-sdk.txt` | `addons/godotopenxrvendors/meta/LICENSE-SDK` |
| `godot-openxr-vendors.txt` | GodotVR/godot_openxr_vendors `LICENSE` |
| `pyrowave.txt`, `granite.txt`, `volk.txt` | PyroWave and Granite at the commits in `addons/nightfall-stream/third_party/pyrowave/VERSION` |
| `tensorflow.txt`, `xnnpack.txt`, `pthreadpool.txt`, `cpuinfo.txt`, `fp16.txt`, `fxdiv.txt`, `farmhash.txt`, `fft2d.txt`, `MPL-2.0.txt` (Eigen) | TensorFlow 2.17's Bazel dependencies, which LiteRT bundles |
| `zipdepth.txt` | `tools/ZipDepth/LICENSE` |
| `noto-cjk.txt` | `src/assets/fonts/NOTO_CJK_LICENSE.txt` |
| `ncnn.txt` | ncnn's `LICENSE.txt` (Linux builds) |
| `whisper.cpp.txt` | whisper.cpp v1.9.5's `LICENSE` (Steam Frame build; added 2026-11-17, the same text the package carries as `LICENSE-whisper.cpp.txt`) |
| `glslang.txt` | glslang's `LICENSE.txt` as ncnn bundles it (Steam Frame build; the package's `LICENSE-glslang.txt`) |
| `stars.txt` | The package's `NOTICE-stars.txt`: the credit for the stars in the Artemis backgrounds, which are for non-commercial use only |
| `eso-milky-way.txt`, `nasa-earth.txt` | The package's `NOTICE-eso.txt` and `NOTICE-earth.txt`: the credits for the pictures in the Artemis backgrounds |
| `breeze-cursors.txt` | The package's `LICENSE-breeze-cursors.txt`: the credit for the VR cursor's shapes, with breeze 6.6.5's `cursors/Breeze_Light/COPYING-ICONS` |
| `moon-terrain.txt` | The package's `NOTICE-moon-terrain.txt`: the credits for the land in the Artemis backgrounds |

Checked 2026-10-08 against the APK's LiteRT 1.4.2 libraries
(`libtensorflowlite_jni.so`, `libtensorflowlite_gpu_jni.so`): their own
`LICENSE` is `tensorflow.txt` exactly, and their strings and symbols show
XNNPACK, ruy, gemmlowp, Eigen, FlatBuffers, cpuinfo, Abseil, fft2d and the
OpenCL headers. farmhash and pthreadpool leave no strings but are TFLite
and XNNPACK dependencies, so they stay listed. KleidiAI isn't in this
version.

Godot's own licence and its third-party components come from the engine at
run time (`Engine.get_license_text()`, `Engine.get_copyright_info()`).

Adding a library to the APK means adding its licence here and an entry in
`src/licences.gd`.
