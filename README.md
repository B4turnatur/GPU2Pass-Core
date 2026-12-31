# GPU2Pass Core

> **This repository is archived.** GPU2Pass is open source now, with a newer version of this engine:
> **[B4turnatur/GPU2Pass-Source](https://github.com/B4turnatur/GPU2Pass-Source)** (GPL-3.0). Please go there for the current code, downloads and issues.

A quality targeted encoder for NVIDIA cards. It steers NVENC **while** it is encoding instead of probing first and encoding again.
This repository holds the engine and a cut-down version of the app with two areas, *Shrink* and *Library*.

> The source is here to read, build and discuss. It is **not open source**, see [LICENSE](LICENSE). Feedback is welcome in the [issues](../../issues).

## Where to look

| What | Where |
|---|---|
| How it works, with pointers into the code | [docs/ENGINE.md](docs/ENGINE.md) |
| Decode, encode, measure, control loop (C++) | [native/g2pnv.cpp](native/g2pnv.cpp), start at `run_job` and the lambda `control` |
| Splitting, scheduling, second pass (Rust) | [src/smart/turbo.rs](src/smart/turbo.rs), [src/smart/werk.rs](src/smart/werk.rs) |
| SSIMULACRA 2 on the card (CUDA) | [native/ssimu2.cu](native/ssimu2.cu), [native/ssimu2.h](native/ssimu2.h) |
| Our changes to libvmaf | [native/libvmaf/one-stream.patch](native/libvmaf/one-stream.patch) |
| Older, slower path: scene detection plus probes | [src/smart.rs](src/smart.rs), [src/smart/adaptive.rs](src/smart/adaptive.rs) |
| Window (plain HTML, CSS, JS) | [ui/](ui) |

Comments and many names in the code are German, the window speaks English and German. There is a small glossary in ENGINE.md.

## Known weak spots

- The loop is driven by VMAF 0.6.1 by default. Since 7.3 it can use SSIMULACRA 2 instead (`--ssimu2 60`, or **Measure quality with** in the window), with every third
  picture scored on the card. It is stricter, so fast games get about twice as big at 60. This is the part I'd most like to discuss: CVVDP and Butteraugli look like
  better judges, but they are much slower.
- It reacts, it doesn't look ahead. After a hard cut the first pictures (12 with AV1, 9 with HEVC and H.264) still use the old CQ.
- It runs P1 or P2 without lookahead. That is fast, not the most efficient NVENC can do.
- Compared at the same file size, the average is about the same as plain constant quality NVENC. The gain is a better weakest second, and speed. This is an estimate from one gameplay clip, not a proper test with several sizes yet.

## Requirements

- Windows 10 or 11, driver 610 or newer
- GeForce GTX 16 or newer, for AV1 an RTX 40 or newer

## Try it

**Without building:** download `GPU2Pass-Core-<version>-portable.zip` from the [releases](../../releases), unzip the whole folder and start
`gpu2pass-core.exe`. It saves its settings in the folder itself. Windows will probably warn you, the program isn't signed.

**With your own changes to the app or the scheduling (Rust, UI):** this needs only [Rust](https://rustup.rs).

1. Unzip the portable version.
2. In this folder: `cargo build --release`
3. Replace `gpu2pass-core.exe` in the portable folder with `target\release\gpu2pass-core.exe`.

Without `portable.txt` next to it, the program keeps its settings in `%LOCALAPPDATA%\GPU2Pass-Core`, apart from the released GPU2Pass.

Without the window:

```
gpu2pass-core.exe shrink clip.mp4 --vmaf 93 --format av1
gpu2pass-core.exe shrink clip.mp4 --ssimu2 60 --format av1
gpu2pass-core.exe --help
```

## Build everything

`bauen.ps1` builds the app and `g2pnv.exe` into `dist\`. `portable.ps1` packs the portable version. The helper needs Visual Studio 2022 Build Tools, CUDA Toolkit 12.8, LGPL FFmpeg
DLLs with import libraries, nv-codec-headers and the patched libvmaf. The scripts in [native/libvmaf](native/libvmaf) expect
`C:\ffmpeg-frei-build` and `C:\ffmpeg-frei-lgpl`, so adjust the paths. For libvmaf 3.2.0:

1. Copy the sources to `src\vmaf-g2p` and run `patch -p1 < one-stream.patch` in there.
2. Put `pthread.h` into `pthread-klein\` (a tiny replacement for pthread-win32).
3. `python adapt.py src\vmaf-g2p`, then `vmaf.bat g2p`

I only build this on one machine, so expect rough edges and tell me where you got stuck.

## Tests

`cargo test` runs the tests that need no graphics card. Some are skipped if no ffmpeg is found.
