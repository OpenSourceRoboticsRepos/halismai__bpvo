# BPVO (Alismail et al., RA-L 2017 "Direct Visual Odometry in Low Light Using
# Binary Descriptors") -- replication image.
#
# Ubuntu 16.04 is the newest Ubuntu that still ships OpenCV 2.4 *with* the
# `contrib` module required by CMakeLists.txt, plus gcc 5 / Eigen 3.3-beta /
# Boost 1.58. Only one build-time patch is applied (on the copy inside the
# image, upstream files untouched): the Boost version check 1.59 -> 1.58
# (the README itself says 1.58 works). Build option: TARGET_ARCHITECTURE=
# sandy-bridge, because the bundled Vc OptimizeForArchitecture.cmake does not
# know post-2017 CPUs and falls back to core2 with -mno-sse4.1, which breaks
# imwarp_init_sse4.cc (_mm_round_ps "target specific option mismatch").
# EIGEN_MAX_ALIGN_BYTES=16: the build always adds -mavx; with Eigen 3.3 (Ubuntu
# 16.04 ships 3.3-beta1) that requires 32-byte aligned fixed-size Eigen members,
# which this Eigen-3.2-era code does not provide -> segfault on the 2nd frame
# (Debug: "unaligned array assert"). Forcing 16-byte alignment = Eigen 3.2 behaviour.
#
# Build:
#   docker build --progress=plain -t osrr/halismai__bpvo:demo .
# Demo (KITTI odometry seq 04 = raw drive 2011_09_30_drive_0016; fetch with
# docker/fetch_kitti04.sh <data>, ~1.1 GB):
#   docker run --rm --cpus=3 -u $(id -u):$(id -g) --name osrr_bpvo -v <data>:/data osrr/halismai__bpvo:demo
# The demo runs stereo VO with raw Intensity and with Bit-Planes on the original
# images and on two copies with synthetic low light + per-frame nonlinear
# illumination changes (noise sigma 1 = seq 94, used for PASS; sigma 2 = seq 95),
# evaluates KITTI-style drift against ground truth and prints [demo] RESULT.
FROM ubuntu:16.04

ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      build-essential cmake git ca-certificates \
      libopencv-dev libopencv-contrib-dev \
      libeigen3-dev libboost-program-options-dev libtbb-dev \
      python python-numpy python-opencv unzip \
    && rm -rf /var/lib/apt/lists/*

COPY . /opt/bpvo
WORKDIR /opt/bpvo
# patch: Boost 1.58 (Ubuntu 16.04) instead of >= 1.59
RUN sed -i 's/find_package(Boost 1.59.0/find_package(Boost 1.58.0/' CMakeLists.txt \
 && mkdir -p build && cd build \
 && cmake .. -DCMAKE_BUILD_TYPE=Release -DWITH_TBB=ON -DTARGET_ARCHITECTURE=sandy-bridge \
          -DCMAKE_CXX_FLAGS=-DEIGEN_MAX_ALIGN_BYTES=16 \
 && make -j3

ENV PATH=/opt/bpvo/build/bin:$PATH
CMD ["bash", "/opt/bpvo/docker/run_demo.sh"]
