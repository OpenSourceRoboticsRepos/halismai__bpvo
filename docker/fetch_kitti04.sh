#!/bin/bash
# Fetch KITTI odometry sequence 04 (= raw drive 2011_09_30_drive_0016, frames
# 0..270) without the 22 GB odometry archive: raw synced/rectified grayscale
# images (~1.1 GB zip), odometry calib (0.6 MB) and ground-truth poses (1.3 MB).
# Produces <data>/dataset/{sequences/04/{image_0,image_1,calib.txt,times.txt},poses/04.txt}
# Usage: docker/fetch_kitti04.sh <data>    (needs curl, unzip)
set -euo pipefail
D=${1:?usage: fetch_kitti04.sh <data>}
mkdir -p "$D/dl" && cd "$D/dl"
S3=https://s3.eu-central-1.amazonaws.com/avg-kitti
[ -s data_odometry_poses.zip ] || curl -L -o data_odometry_poses.zip $S3/data_odometry_poses.zip
[ -s data_odometry_calib.zip ] || curl -L -o data_odometry_calib.zip $S3/data_odometry_calib.zip
[ -s drive_0016_sync.zip ] || curl -L -o drive_0016_sync.zip \
   $S3/raw_data/2011_09_30_drive_0016/2011_09_30_drive_0016_sync.zip
unzip -oq data_odometry_poses.zip 'dataset/poses/04.txt' -d ..
unzip -oq data_odometry_calib.zip 'dataset/sequences/04/*' -d ..
unzip -oq drive_0016_sync.zip '2011_09_30/2011_09_30_drive_0016_sync/image_00/*' \
                              '2011_09_30/2011_09_30_drive_0016_sync/image_01/*' -d raw
SEQ="$D/dataset/sequences/04"
RAW=raw/2011_09_30/2011_09_30_drive_0016_sync
for c in 0 1; do
  mkdir -p "$SEQ/image_$c"
  for i in $(seq 0 270); do
    cp "$RAW/image_0$c/data/$(printf %010d $i).png" "$SEQ/image_$c/$(printf %06d $i).png"
  done
done
echo "KITTI seq 04: $(ls "$SEQ/image_0" | wc -l) stereo pairs, $(wc -l < "$D/dataset/poses/04.txt") GT poses"
