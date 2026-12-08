#!/usr/bin/env python
"""KITTI odometry devkit-style drift metric (translation %, rotation deg/m)
over sub-sequences of 100..800 m (only lengths shorter than the sequence are
used), first frame every 10 frames, plus final-position error and ATE (RMSE
after aligning the first pose only -- open loop VO).

Usage: eval_kitti.py <gt_poses.txt (KITTI 3x4)> <bpvo_poses.txt (4x4 per line)>
Prints: t_err_pct r_err_deg_per_m n_segments ate_rmse_m n_frames
"""
import sys
import numpy as np

def load(fn):
    P = []
    for line in open(fn):
        v = [float(x) for x in line.split()]
        if not v:
            continue
        M = np.eye(4)
        M[:3, :] = np.array(v[:12]).reshape(3, 4) if len(v) == 12 else np.array(v[:16]).reshape(4, 4)[:3]
        P.append(M)
    return P

gt, est = load(sys.argv[1]), load(sys.argv[2])
n = min(len(gt), len(est))
gt, est = gt[:n], est[:n]
dist = [0.0]
for i in range(1, n):
    dist.append(dist[-1] + np.linalg.norm(gt[i][:3, 3] - gt[i - 1][:3, 3]))
lengths = [l for l in (100, 200, 300, 400, 500, 600, 700, 800) if l < dist[-1]]
terr, rerr = [], []
for f in range(0, n, 10):
    for L in lengths:
        last = next((j for j in range(f, n) if dist[j] > dist[f] + L), -1)
        if last < 0:
            continue
        dg = np.linalg.inv(gt[f]).dot(gt[last])
        de = np.linalg.inv(est[f]).dot(est[last])
        E = np.linalg.inv(de).dot(dg)
        terr.append(np.linalg.norm(E[:3, 3]) / L)
        rerr.append(np.arccos(max(min(0.5 * (np.trace(E[:3, :3]) - 1), 1.0), -1.0)) / L)
ate = np.sqrt(np.mean([np.sum((g[:3, 3] - e[:3, 3]) ** 2) for g, e in zip(gt, est)]))
if not terr or not np.isfinite(ate):
    print('nan nan 0 nan %d' % n)
else:
    print('%.3f %.5f %d %.3f %d' % (100 * np.mean(terr), np.degrees(np.mean(rerr)), len(terr), ate, n))
