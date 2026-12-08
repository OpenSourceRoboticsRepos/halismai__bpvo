#!/bin/bash
# BPVO demo: stereo direct VO on KITTI odometry seq 04 with raw Intensity vs
# Bit-Planes, on the original images and on a synthetic low-light /
# changing-illumination copy (seq 94, made by make_illum.py, noise sigma 1),
# plus a "severe" copy with sigma 2 noise (seq 95, reported, not used for PASS).
# Expects /data/dataset/sequences/04 and /data/dataset/poses/04.txt
# (docker/fetch_kitti04.sh <data>). Results go to /data/results.
set -u
ROOT=${DATA_ROOT:-/data/dataset}
SRC=${SEQ:-4}; ILL=$((SRC + 90)); SEV=$((SRC + 91))
OUT=${OUT:-/data/results}; mkdir -p "$OUT"
HERE=$(dirname "$(readlink -f "$0")")
SRC2=$(printf %02d $SRC); ILL2=$(printf %02d $ILL); SEV2=$(printf %02d $SEV)

if [ ! -f "$ROOT/sequences/$SRC2/calib.txt" ]; then
  echo "[demo] no KITTI data in $ROOT (run docker/fetch_kitti04.sh <data> on the host)"
  echo "[demo] RESULT: FAIL"; exit 1
fi
[ -f "$ROOT/sequences/$ILL2/image_1/$(ls "$ROOT/sequences/$SRC2/image_1" | tail -1)" ] || \
  ILLUM_NOISE=1 python "$HERE/make_illum.py" "$ROOT" $SRC $ILL
[ -f "$ROOT/sequences/$SEV2/image_1/$(ls "$ROOT/sequences/$SRC2/image_1" | tail -1)" ] || \
  ILLUM_NOISE=2 python "$HERE/make_illum.py" "$ROOT" $SRC $SEV

declare -A T R ATE N MS
for s in $SRC $ILL $SEV; do
  for d in Intensity BitPlanes; do
    s2=$(printf %02d $s); tag=${d}_seq$s2
    cfg="$OUT/$tag.cfg"
    # parameters from the authors' scripts/eval_kitti (Descriptor swapped).
    # Bit-Planes channels are in [0,1], so the intensity saliency threshold 2.5
    # selects ~no pixel at coarse levels; for BitPlanes use the values of
    # conf/kitti_eval.cfg (minSaliency 0.001 = "non-zero gradient" as in the
    # paper, sigmaPriorToCensusTransform 0.75, sigmaBitPlanes 1.75).
    if [ $d = BitPlanes ]; then
      extra="minSaliency = 0.001
sigmaPriorToCensusTransform = 0.75
sigmaBitPlanes = 1.75"
    else
      extra="minSaliency = 2.5"
    fi
    cat > "$cfg" <<CFG
DataSet = kitti
DataSetRootDirectory = $ROOT
SequenceNumber = $s
Descriptor = $d
StereoAlgorithm = BlockMatching
minDisparity = 0
numberOfDisparities = 80
SADWindowSize = 9
textureThreshold = 5
uniquenessRatio = 15
trySmallerWindows = 1
minValidDisparity = 1
numPyramidLevels = 5
maxTestLevel = 0
lossFunction = Tukey
verbosity = Silent
maxIterations = 400
minTranslationMagToKeyFrame = 0.5
minRotationMagToKeyFrame = 5.0
parameterTolerance = 1e-6
functionTolerance = 1e-6
goodPointThreshold = 0.85
maxFractionOfGoodPointsToKeyFrame = 0.6
relaxTolerancesForCoarseLevels = 0
$extra
CFG
    echo "[demo] running vo: seq $s2 descriptor $d"
    vo -c "$cfg" -o "$OUT/$tag" -n -1 --store-timing --store-iterations -x \
       > "$OUT/$tag.log" 2>&1
    tr '\r' '\n' < "$OUT/$tag.log" | grep -v '^Frame' | tail -3
    read t r nseg ate nf < <(python "$HERE/eval_kitti.py" "$ROOT/poses/$s2.txt" "$OUT/${tag}_poses.txt")
    ms=$(python -c "import numpy as n;a=n.loadtxt('$OUT/${tag}_iter_time.txt');print('%.1f'%a.mean())" 2>/dev/null || echo nan)
    T[$tag]=$t; R[$tag]=$r; ATE[$tag]=$ate; N[$tag]=$nf; MS[$tag]=$ms
  done
done

echo
echo "[demo] KITTI seq $SRC2 (orig) / seq $ILL2 (synthetic low light + changing illumination, noise 1) / seq $SEV2 (same, noise 2)"
echo "[demo] host load: $(cat /proc/loadavg | cut -d' ' -f1-3) (container --cpus=3 recommended)"
printf "[demo] %-22s %7s %10s %9s %7s %9s\n" run "t_err%" "r_err°/m" "ATE[m]" frames "ms/frame"
for tag in Intensity_seq$SRC2 BitPlanes_seq$SRC2 Intensity_seq$ILL2 BitPlanes_seq$ILL2 Intensity_seq$SEV2 BitPlanes_seq$SEV2; do
  printf "[demo] %-22s %7s %10s %9s %7s %9s\n" $tag ${T[$tag]} ${R[$tag]} ${ATE[$tag]} ${N[$tag]} ${MS[$tag]}
done

python - "${T[BitPlanes_seq$SRC2]}" "${T[Intensity_seq$ILL2]}" "${T[BitPlanes_seq$ILL2]}" "${N[BitPlanes_seq$ILL2]}" \
        "$(ls "$ROOT/sequences/$SRC2/image_0" | wc -l)" <<'PY'
import sys
f = lambda s: float(s) if s not in ('', 'nan') else float('inf')
bp, int_ill, bp_ill = f(sys.argv[1]), f(sys.argv[2]), f(sys.argv[3])
# upstream VoApp stops when the loader thread ends and drops the frames still
# in its 16-frame buffer, so up to 16 trailing frames are not processed
nf, nimg = int(sys.argv[4] or 0), int(sys.argv[5])
full = nf >= nimg - 16
ok = full and bp < 5.0 and bp_ill < 5.0 and bp_ill < int_ill
print('[demo] checks: frames tracked (>= N-16)=%s, BP t_err(orig)<5%%=%s, BP t_err(illum)<5%%=%s, BP<Intensity under illum=%s'
      % (full, bp < 5.0, bp_ill < 5.0, bp_ill < int_ill))
print('[demo] RESULT: %s' % ('PASS' if ok else 'FAIL'))
PY
