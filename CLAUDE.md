# CLAUDE.md

## What this is

BPVO: semi-dense direct stereo visual odometry by Hatem Alismail (CMU), code for
"Direct Visual Odometry in Low Light Using Binary Descriptors" (RA-L 2017 / ICRA 2017).
Frame-to-keyframe direct alignment (IRLS Gauss-Newton, inverse compositional, image
pyramid) where the residual is either raw intensity (`Descriptor = Intensity`) or the
8-channel Bit-Planes descriptor (census-like binary comparisons, smoothed;
`Descriptor = BitPlanes`), which makes tracking invariant to monotonic illumination
changes. Disparity comes from OpenCV block matching / SGBM on the stereo pair; only
the left image is tracked.

## Layout

- `bpvo/` core library (`vo.h` `VisualOdometry::addFrame(image, disparity)`, descriptors
  `intensity_descriptor.cc`, `bitplanes_descriptor.cc`, pose estimator, warps, SIMD code).
- `utils/` dataset loaders (KITTI, New Tsukuba, tunnel), stereo, KITTI eval, program options.
- `apps/` executables: `vo` (config-driven VO on a dataset), `vo_perf`, `eval_kitti`
  (runs seqs 1..10 from `~/data/kitti/dataset`), `run_kitti_eval`, examples.
- `conf/*.cfg` parameter files (case-insensitive `key = value`); `scripts/eval_kitti` is
  the authors' KITTI evaluation loop.
- `matlab/` MEX interface (needs external `mexmat` submodule, not used here).

## Build

CMake + OpenCV 2.4 (core, imgproc, highgui, **contrib**), Eigen 3, Boost program_options,
optional TBB. `mkdir build && cd build && cmake .. && make -j3`; binaries in `build/bin`.
Pitfalls: the bundled Vc `OptimizeForArchitecture.cmake` falls back to core2 (no SSE4.1)
on CPUs newer than ~2016 -> pass `-DTARGET_ARCHITECTURE=sandy-bridge` (or similar);
CMakeLists requires Boost >= 1.59 (1.58 works). `configure_file` writes `bpvo/config.h`
into the source tree (a tracked file).

## Run

`vo -c <cfg> -o <prefix> -n -1 -x --store-timing --store-iterations` writes
`<prefix>_poses.txt` (one 4x4 row-major camera-to-world pose per frame),
`<prefix>_path.txt`, `<prefix>_iter_time.txt` (ms per frame), `<prefix>_iter_num.txt`.
KITTI layout: `<root>/sequences/NN/{image_0,image_1,calib.txt}`.

## Docker (replication)

- `Dockerfile` (root): Ubuntu 16.04 (last Ubuntu with OpenCV 2.4 + contrib), builds with
  `-DWITH_TBB=ON -DTARGET_ARCHITECTURE=sandy-bridge`, Boost check patched to 1.58 in the image copy.
- `docker/fetch_kitti04.sh <data>`: KITTI odometry seq 04 from the raw drive
  2011_09_30_drive_0016 (~1.1 GB) + odometry calib/poses.
- `docker/run_demo.sh` (default CMD): builds a synthetic low-light / changing-illumination
  copies (`docker/make_illum.py`, seqs 94/95 = noise sigma 1/2), runs `vo` with Intensity
  and BitPlanes on all three (PASS uses seqs 04 and 94),
  evaluates with `docker/eval_kitti.py` (devkit-style drift %, deg/m, ATE) and prints
  `[demo] RESULT: PASS|FAIL`.

```
docker build --progress=plain -t osrr/halismai__bpvo:demo .
docker/fetch_kitti04.sh <data>
docker run --rm --cpus=3 -u $(id -u):$(id -g) --name osrr_bpvo -v <data>:/data osrr/halismai__bpvo:demo
```
