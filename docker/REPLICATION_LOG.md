---
venue: RAL
year: 2017
repo: halismai__bpvo
url: https://github.com/halismai/bpvo
commit: 343d9da
paper: Direct Visual Odometry in Low Light Using Binary Descriptors
languages: C++ (C++11), MATLAB (optional MEX interface, not used)
ros: none
upstream_docker: none
replication_files: CLAUDE.md, Dockerfile, .dockerignore, docker/run_demo.sh, docker/fetch_kitti04.sh, docker/make_illum.py, docker/eval_kitti.py
base_image: ubuntu:16.04 (apt OpenCV 2.4.9 + contrib, Eigen 3.3-beta1, Boost 1.58, TBB, gcc 5.4)
gpu_required: "no"
data: "downloaded KITTI odometry seq 04 (raw drive 2011_09_30_drive_0016 sync zip 1.13 GB + odometry calib 0.6 MB + GT poses 1.3 MB); synthetic low-light / changing-illumination copies made from it"
demo: "stereo direct VO (apps/vo, OpenCV block matching for disparity) with raw Intensity vs Bit-Planes on KITTI seq 04 and on two synthetic low-light, per-frame changing gain/gamma/moving-light copies; devkit-style drift and ATE against ground truth"
run_command: "docker build --progress=plain -t osrr/halismai__bpvo:demo . && docker/fetch_kitti04.sh <data> && docker run --rm --cpus=3 -u $(id -u):$(id -g) --name osrr_bpvo -v <data>:/data osrr/halismai__bpvo:demo"
result: partial
result_detail: "KITTI 04 (255/271 frames): t_err Intensity 0.56% / Bit-Planes 0.77% (BP slightly worse, as in paper Fig. 10). Synthetic low light + changing illumination: Intensity diverges (385% t_err, ATE 483 m), Bit-Planes 0.75% (ATE 1.9 m). With sigma 2 noise both fail (815% / 40%). BP 78-88 ms/frame at 1226x370 (paper 15 Hz at 640x480); Intensity 33 ms (paper >100 Hz), host load 12-17. Paper's Tsukuba-lamps and mine data not used"
fixes: "OpenCV 2.4 + contrib -> Ubuntu 16.04 base; Boost >= 1.59 check -> 1.58 (sed in the image copy); bundled Vc OptimizeForArchitecture does not know the host CPU (Rocket Lake), falls back to core2 -mno-sse4.1 and breaks imwarp_init_sse4.cc -> -DTARGET_ARCHITECTURE=sandy-bridge; -mavx with Eigen 3.3 gives 32-byte alignment asserts / segfault on frame 2 -> -DEIGEN_MAX_ALIGN_BYTES=16; Bit-Planes with the intensity saliency threshold 2.5 selects 0 points and aborts -> minSaliency 0.001 and sigmas from conf/kitti_eval.cfg"
image_size: 871 MB
build_minutes: 2
work_minutes: 55
date: "2026-12-08"
---

## Summary

BPVO is the authors' C++ library for semi-dense direct stereo visual odometry. It can track either raw intensity or the 8-channel binary Bit-Planes descriptor. It builds on Ubuntu 16.04, the newest Ubuntu that still has OpenCV 2.4 with the `contrib` module. Three build/runtime fixes were needed, all in the Dockerfile and none in upstream files: a Boost version check, CPU-architecture detection and Eigen alignment under AVX. A fourth fix was a Bit-Planes parameter. The demo runs the authors' `vo` app on KITTI odometry sequence 04, using the authors' own KITTI parameters from `scripts/eval_kitti`. It also runs on two copies of the sequence with synthetic low light and changing illumination. The output is scored against the KITTI ground truth.

The paper's two qualitative claims are reproduced:

- **KITTI accuracy.** Bit-Planes is slightly less accurate than raw intensity on KITTI (0.77% vs 0.56%).
- **Illumination robustness.** Under strong per-frame nonlinear illumination change and low light, intensity-based direct VO diverges completely, while Bit-Planes keeps the same accuracy as on the original images (0.75%).

The result is still **partial**:

- The paper's own evaluation data were not used. The New Tsukuba "lamps" sequence is large and was not downloaded, and the mine data were never released. The illumination change here is synthetic.
- Only one short (394 m, straight) KITTI sequence was run, so the averages over sequences 00-10 in paper Fig. 10 cannot be compared.
- Intensity-mode speed (about 30 Hz) is well below the paper's >100 Hz. Bit-Planes speed (about 12 Hz at 1226x370) is close to the paper's 15 Hz at 640x480.
- With stronger sensor noise (sigma 2 grey levels on images dimmed to 10-45 %), Bit-Planes also fails (40% drift).

## Repository

- `bpvo/`: core library (`VisualOdometry::addFrame(image, disparity)`), descriptors (`intensity_descriptor`, `bitplanes_descriptor`, plus census, LATCH, gradient and other experimental ones), IRLS Gauss-Newton pose estimator, SSE warps, TBB parallelism.
- `utils/`: dataset loaders (KITTI, New Tsukuba, tunnel), stereo (OpenCV BM/SGBM, own SGM) and a KITTI-eval port.
- `apps/`: `vo` (config-file driven), `eval_kitti` (loops over seqs 1..10 under `~/data/kitti/dataset`), `vo_perf`, examples.
- `conf/`: about 18 config files; `scripts/eval_kitti` is the authors' KITTI loop.
- `matlab/`: MEX interface that needs the `mexmat` submodule (empty in the checkout). It is not needed for the C++ apps and was not built.
- The last commit is from 2016-07-05. The README lists the dependencies (OpenCV "2.11" [sic], Eigen 3.2+, Boost 1.58/1.59, optional TBB) and build commands, but no OS, no data layout and no command line for reproducing the paper's experiments.

## Steps

1. **Paper and data.** The RA-L version of the paper was fetched from the second author's page. The arXiv v1 "Direct Visual Odometry using Bit-Planes" has a different set of experiments. The paper's quantitative material is:
   - Table I: per-step timings at 640x480, with KITTI 1024x376 in brackets.
   - Fig. 7: New Tsukuba, intensity >100 Hz, Bit-Planes 15 Hz (mean 64 ms).
   - Fig. 8: Tsukuba "lamps" trajectory vs FOVIS/DVO.
   - Fig. 10: KITTI training seqs, drift vs path length and speed. Bit-Planes is "slightly less accurate than raw intensities".
   - Figs. 12-15: mine data, qualitative.

   The full KITTI odometry gray archive is 22 GB. Instead, seq 04 was rebuilt from the raw drive `2011_09_30_drive_0016` sync zip (1.13 GB, frames 0-270, 1226x370, the same rectified images) plus the small odometry calib and poses zips (`docker/fetch_kitti04.sh`).
2. **Base image.** CMakeLists requires `find_package(OpenCV ... contrib)` (OpenCV 2.x only). Ubuntu 16.04 is the last release with `libopencv-contrib-dev` 2.4.9.1. Its Boost is 1.58, but CMake requires 1.59. The README says 1.58 works, so the image copy is patched with `sed` from 1.59.0 to 1.58.0.
3. **First build error:**
   `smmintrin.h:125: error: inlining failed in call to always_inline '_mm_round_ps': target specific option mismatch` (imwarp_init_sse4.cc).
   The bundled Vc `OptimizeForArchitecture.cmake` does not recognise the host's 11th-gen Intel CPU. It falls back to `-march=core2 ... -mno-sse4.1`, which overrides the hard-coded `-msse4.1`. Fix: `-DTARGET_ARCHITECTURE=sandy-bridge`. The library then builds in about 25 s with `make -j3` (40 warnings).
4. **First run:** Intensity segfaults on frame 2. Bit-Planes aborts with `you should call setData before calling computeResiduals`.
   - A Debug build shows Eigen's `unaligned array assert` (32-byte). The build always adds `-mavx`, and Eigen 3.3 then needs 32-byte alignment for fixed-size members, which this Eigen-3.2-era code does not provide. Fix: `-DEIGEN_MAX_ALIGN_BYTES=16` (Eigen 3.2 behaviour). WITH_TBB on or off makes no difference. A `WITH_SIMD=OFF` build does not compile.
   - The Bit-Planes abort happens because 0 points are selected (`num_points 0 (1) [level 4] 2.5`). The authors' `scripts/eval_kitti` uses `minSaliency = 2.5`, which suits intensity. Bit-Planes channels are in [0,1], so the saliency is much smaller. The paper says a pixel is used if its gradient is non-zero. Fix (config only): for Bit-Planes use `minSaliency 0.001`, `sigmaPriorToCensusTransform 0.75` and `sigmaBitPlanes 1.75` from `conf/kitti_eval.cfg`. Everything else is shared between the two descriptors.
5. **Upstream quirk:** `VoApp` stops when the loader thread finishes and drops the frames still in its 16-frame buffer. Only 255 of 271 frames are processed, and evaluation uses those 255.
6. **Synthetic illumination** (`docker/make_illum.py`). The same transform is applied to the left and right images of a frame, so stereo still works but brightness constancy across frames is broken:
   - gain 0.10-0.45 (low light);
   - gamma 0.5-2.0 varying over about 23 frames;
   - a moving radial "headlight" fall-off;
   - Gaussian noise.

   Sweep on seq 04 (t_err %, Intensity / Bit-Planes):

   | variant | Intensity | Bit-Planes |
   |---|---|---|
   | gain+gamma | 143 | 0.80 |
   | +vignette | 190 | 0.78 |
   | gain+gamma+noise 2 | 165-187 | 0.91 |
   | all, noise 1 (demo seq 94) | 385-807 | 0.75 |
   | all, noise 2 (demo seq 95) | 769-815 | 38-40 |

   Intensity numbers vary between runs because of TBB nondeterminism. The demo uses noise 1 for PASS and also reports the noise 2 "severe" case.
7. **Evaluation** (`docker/eval_kitti.py`): KITTI devkit metric (segments of 100/200/300 m starting every 10 frames, 38 segments on seq 04) plus open-loop ATE. PASS requires all of the following:
   - at least N-16 frames tracked;
   - Bit-Planes t_err < 5 % on both the original and the noise-1 sequence;
   - Bit-Planes better than Intensity under illumination change.

## Result

`docker run --rm --cpus=3 ...` (about 2.5 min including the creation of the illumination copies; host load average 12-17 from other replications):

```
[demo] KITTI seq 04 (orig) / seq 94 (synthetic low light + changing illumination, noise 1) / seq 95 (same, noise 2)
[demo] host load: 17.42 12.49 10.28 (container --cpus=3 recommended)
[demo] run                     t_err%  r_err°/m    ATE[m]  frames  ms/frame
[demo] Intensity_seq04          0.561    0.00000     1.162     255      33.2
[demo] BitPlanes_seq04          0.769    0.00343     2.075     255      77.8
[demo] Intensity_seq94        385.462    0.91823   483.011     255      79.9
[demo] BitPlanes_seq94          0.747    0.00546     1.895     255      88.1
[demo] Intensity_seq95        814.667    0.75286  1728.026     255      76.1
[demo] BitPlanes_seq95         40.053    0.38558   151.379     255     101.3
[demo] checks: frames tracked (>= N-16)=True, BP t_err(orig)<5%=True, BP t_err(illum)<5%=True, BP<Intensity under illum=True
[demo] RESULT: PASS
```

The r_err of 0.00000 for Intensity on seq 04 is below the printed precision (seq 04 is an almost straight road; arccos of a trace near 1).

Comparison with the paper:

| claim | paper | here |
|---|---|---|
| KITTI accuracy, BP vs intensity | BP "slightly less accurate" (Fig. 10, seqs 00-10, about 2-5 % vs length) | 0.77 % vs 0.56 % on seq 04 only (easy straight sequence, not comparable in magnitude) |
| Robustness to illumination change | Tsukuba "lamps": BP tracks, DVO/FOVIS drift (Fig. 8); mine data qualitative | synthetic: Intensity diverges (385 %), BP unaffected (0.75 %); fails with stronger noise |
| Bit-Planes speed | 15 Hz (mean 64 ms) at 640x480; Table I KITTI steps in ms | 78-88 ms/frame (about 12 Hz) at 1226x370 (1.5x the pixels), --cpus=3, load 12-17 |
| Intensity speed | >100 Hz at 640x480 | about 30 Hz (33 ms) at 1226x370; TBB threading on (README recommends 1 thread for intensity), loaded host |

## How to reproduce

```
git clone -b osrr-replication https://github.com/OpenSourceRoboticsRepos/halismai__bpvo.git
cd halismai__bpvo
docker build --progress=plain -t osrr/halismai__bpvo:demo .
docker/fetch_kitti04.sh <data>          # ~1.14 GB download, needs curl + unzip
docker run --rm --cpus=3 -u $(id -u):$(id -g) --name osrr_bpvo -v <data>:/data osrr/halismai__bpvo:demo
```

Results (configs, logs, `*_poses.txt`, per-frame times) are written to `<data>/results`, and the illumination copies to `<data>/dataset/sequences/94` and `95`. Other KITTI sequences can be used with `-e SEQ=<n>` if they are in the same layout with `poses/<n>.txt`.

## Limitations / notes

- The paper's own data were not used:
  - New Tsukuba "lamps" (Fig. 8) was not downloaded because of its size.
  - The underground mine data (Figs. 12-15) were never released.
  - Fig. 10 needs the full KITTI 00-10 (22 GB).

  The illumination test is synthetic and its strength was chosen by a sweep. All sweep values are reported above, including the setting where Bit-Planes also fails.
- Disparity is computed by OpenCV block matching on the same dimmed images. Part of the failure in the severe (noise 2) case may come from stereo rather than tracking. This was not separated.
- The timings are on a shared, loaded host with `--cpus=3`. Intensity mode was not rebuilt single-threaded as the README suggests for best speed.
- The MATLAB MEX interface was not built: it needs the external `mexmat` header library and MATLAB. It is not needed for the paper's C++ pipeline.
- Upstream issues noted but not patched:
  - Up to 16 trailing frames are dropped (`VoApp` loop exits when the loader thread ends).
  - `_iter_time.txt` is written only if `--store-iterations` is also given.
  - `bpvo/config.h` is tracked but regenerated into the source tree by CMake.

## Comparison with Try to Start It! (2018)

- **Then** (Cervera, RA-L 2019, ref. [9]):
  - Table I lists bpvo as C++11 with Eigen 3.2+ and OpenCV 2.11 and no OS.
  - Fig. 5 puts it in the "Partial documentation" group at the prerequisites phase.
  - Table IV lists it among the 5 partially documented repositories for which a working image was built, with `ubuntu:14.04` as base image.
  - It does not appear in Tables II, III or V, so no specific build or run error was reported.
- **Still occurs:**
  - The documentation is still partial and unchanged (no commits since July 2016). There is no OS, no data layout, no example command for the paper's experiments, and "OpenCV 2.11" (a version that does not exist).
  - The OpenCV-2-only `contrib` requirement still restricts the base image to an old Ubuntu (now 16.04, end of standard support 2021).
- **Fixed:** nothing upstream. In this replication the required version workarounds live in the Dockerfile.
- **New:**
  - Two problems appear only on newer toolchains or hardware, and did not exist in 2018 on Ubuntu 14.04 with Eigen 3.2 and the CPUs of that time:
    - The bundled CPU-detection CMake module does not know current CPUs and silently disables SSE4.1, which breaks the build.
    - Eigen 3.3 + hard-coded `-mavx` makes the binaries segfault (alignment).
  - The Boost >= 1.59 requirement contradicts the README ("1.58, 1.59") and the 16.04 packages.
  - The Bit-Planes mode aborts with the intensity configuration from the authors' own `scripts/eval_kitti`, because the saliency threshold must be descriptor-specific.
  - This replication goes beyond "builds and runs": it checks the paper's central claim against KITTI ground truth.
