# How the engine works

The usual way to hit a quality target is: encode, measure, adjust, encode again. Here the measuring happens inside the encode. Every picture
gets a score a few pictures after it went into the encoder, and that score moves the CQ of the encoder that is still running.

## One piece, step by step

`run_job` in [native/g2pnv.cpp](../native/g2pnv.cpp) handles one piece of a video:

1. **Decode** with NVDEC through libavcodec. The frames stay in VRAM.
2. **Encode** with the Video Codec SDK directly: constant quality with a fractional CQ, tune HQ, P1 or P2, spatial and temporal AQ, no
   lookahead. AV1 uses three B-frames, HEVC and H.264 none. One piece is one GOP.
3. **Reconstruction.** With `enableReconFrameOutput` NVENC hands back the picture as a decoder would show it. The output is never decoded again.
4. **Measure.** Source and reconstruction go into libvmaf on CUDA (VMAF 0.6.1), every picture, no subsampling. 10 bit pictures are rounded to
   8 bit for this step.
5. **Control.** The lambda `control` turns the scores into a new CQ and applies it with `nvEncReconfigureEncoder`, without a key frame.

## The control loop

- **Fixed delay.** The loop always waits for the score of the picture `LAG` pictures behind the input (12 with AV1, 9 with the others). It never
  takes a score early, so the result doesn't depend on timing: the same input gives the same bits. (With SSIMULACRA 2 one of our three test clips
  still changes by a few KB from run to run. We don't know why yet.)
- **Corrections in flight.** Each score is first converted to what it would have been at the CQ in use now, with a measured slope (`slope`, about
  0.9 VMAF per CQ step for AV1). Otherwise a correction that hasn't come back yet would be made twice.
- **Two averages.** A long one (40 pictures) holds the target, a short one (10) catches weak moments. The worse of the two decides.
- **Calm pictures don't pay for bad ones.** A picture counts at most 3 points above the target (`cap`).
- **Catching up.** If the piece is behind on average, the loop aims up to 2 points higher for the rest (`carry`).
- **Wrong start.** If the first scores show that the starting CQ was far off, the piece starts over right away (`again`). That costs a few pictures
  instead of a whole second pass.

The tuned values are in `REGLER` and `Format` in [src/smart/turbo.rs](../src/smart/turbo.rs).

## SSIMULACRA 2 instead of VMAF

With `--ssimu2` the same loop runs on SSIMULACRA 2, from our own CUDA kernels in [native/ssimu2.cu](../native/ssimu2.cu). They follow the reference by
Cloudinary and the colour space of libjxl, with a real Gaussian blur cut off after five pixels and everything in float, so scores can differ slightly
from the reference.

- **Every third picture** is scored, in between the last score holds. The distance has to be odd: NVENC makes every second and fourth picture better, and
  with an even distance the average was up to eleven points off.
- **The loop still thinks in VMAF points.** A picture that reaches the SSIMULACRA 2 target counts as 93, and the distance to it is scaled by how much one CQ step
  changes each score (`s2_goal`, `s2_step`, measured per format in `s2_werte`). So averages, limits and the second pass stay the same.
- **The target applies to every second**, not just the average. Usual averages are 2 to 12 points above it.
- SDR only. HDR is still measured with VMAF.

## The whole video

`Smart::turbo` in [src/smart/turbo.rs](../src/smart/turbo.rs):

- **Pieces** of roughly 2 to 15 seconds, cut at key frames of the source so that seeking decodes nothing for nothing. There is no scene detection.
- **Up to nine at a time**, three processes with three encoder sessions each, fewer if VRAM is short (`vram`, `places`). At 1440p in 10 bit it's six.
  Sessions stay open from piece to piece, opening one costs about a second.
- **P2 or P1** depends on how many pixels per second are needed. In between, every third piece uses P1.
- **Acceptance.** A piece is fine if its average is at most 0.5 below the target and its weakest second at most 3.4 below.
- **Second pass with a plan.** Pieces that miss are encoded again. `plan_from` uses the scores and CQs of the last try to pick a CQ for every block of
  8 pictures, a little ahead of cuts. Only the weak parts get more bits. The live loop is off in this pass. At most five tries.
- **Joining** runs alongside ([src/smart/fluss.rs](../src/smart/fluss.rs)), and the next files in the queue start on free slots
  ([src/vorlauf.rs](../src/vorlauf.rs), [src/smart/werk.rs](../src/smart/werk.rs)).

## libvmaf

libvmaf's CUDA code didn't run well in parallel inside one process. The patch puts each context on exactly one CUDA stream, loads
the kernels once per process and reworks the motion and VIF kernels.

## Open questions

1. What should drive the loop? VMAF is fast enough to score every picture, SSIMULACRA 2 every third one. CVVDP and Butteraugli aren't, at least not at
   this speed. Options: score a sample of pictures with them, or keep VMAF for the fast loop and use them to correct its target per piece.
2. Is a weakest second the right thing to protect, or rather a low percentile over pictures?
3. Would a cheap scene cut detector pay off, so that the CQ changes with the cut and not 12 pictures later?

## Glossary

| German | English |
|---|---|
| Stück | piece of the video |
| Stufe | quality level (CQ) |
| Ziel | target |
| Regler | controller, tuning values |
| Bild | picture, frame |
| Platz | slot (an encoder session) |
| Werk | the pool of helper processes |
| Vorlauf, voraus | working ahead |
| Quelle | source |
| Größe, groesse | size |
| Mediathek | library |
| Liste | queue |
| Auftrag | job |
