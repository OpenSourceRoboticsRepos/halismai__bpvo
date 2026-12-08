#!/usr/bin/env python
"""Create a low-light / changing-illumination copy of a KITTI sequence.

For every frame t the same photometric transform is applied to the left and
right images (as a camera with auto-exposure / on-board lights would do), so
stereo is still possible but brightness constancy between frames is broken:

  I'(x,t) = clip( a_t * 255 * (I(x)/255)^g_t * V(x,t) + n ),   n ~ N(0, sigma)

  a_t : global gain, low light (0.10 .. 0.45) varying per frame
  g_t : gamma (0.5 .. 2.0), nonlinear (monotonic) intensity deformation
  V   : radial "headlight" fall-off whose centre drifts across the image
  n   : sensor noise, sigma = ILLUM_NOISE grey levels (default 1)

Usage: make_illum.py <dataset_root> <src_seq> <dst_seq>
Env: ILLUM_NOISE (sigma, default 1.0), ILLUM_VIGNETTE (1/0, default 1),
     ILLUM_GAIN_MEAN (default 0.275), ILLUM_GAMMA_MAX (default 2.0)
"""
import os, sys, shutil
import numpy as np
import cv2

root, src, dst = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
S = os.path.join(root, 'sequences', '%02d' % src)
D = os.path.join(root, 'sequences', '%02d' % dst)
rng = np.random.RandomState(0)
SIG = float(os.environ.get('ILLUM_NOISE', '1.0'))
VIG = int(os.environ.get('ILLUM_VIGNETTE', '1'))
GM = float(os.environ.get('ILLUM_GAIN_MEAN', '0.275'))
GX = float(os.environ.get('ILLUM_GAMMA_MAX', '2.0'))
for cam in ('image_0', 'image_1'):
    if not os.path.isdir(os.path.join(D, cam)):
        os.makedirs(os.path.join(D, cam))
shutil.copy(os.path.join(S, 'calib.txt'), os.path.join(D, 'calib.txt'))
p = os.path.join(root, 'poses', '%02d.txt' % src)
if os.path.exists(p):
    shutil.copy(p, os.path.join(root, 'poses', '%02d.txt' % dst))

names = sorted(os.listdir(os.path.join(S, 'image_0')))
h, w = cv2.imread(os.path.join(S, 'image_0', names[0]), 0).shape
yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
for t, n in enumerate(names):
    a = GM + (0.175 * GM / 0.275) * np.sin(2 * np.pi * t / 37.0) + rng.uniform(-0.03, 0.03)
    g = float(np.exp(np.log(GX) * np.sin(2 * np.pi * t / 23.0 + 1.0)))   # 0.5..2
    cx = w * (0.5 + 0.3 * np.sin(2 * np.pi * t / 29.0))
    cy = h * (0.6 + 0.2 * np.cos(2 * np.pi * t / 41.0))
    V = 1.0 if not VIG else 0.35 + 0.65 * np.exp(-((xx - cx) ** 2 + (yy - cy) ** 2) / (2 * (0.35 * w) ** 2))
    noise_l = rng.normal(0, SIG, (h, w)) if SIG > 0 else 0.0
    noise_r = rng.normal(0, SIG, (h, w)) if SIG > 0 else 0.0
    for cam, nz in (('image_0', noise_l), ('image_1', noise_r)):
        I = cv2.imread(os.path.join(S, cam, n), 0).astype(np.float32) / 255.0
        J = a * 255.0 * np.power(I, g) * V + nz
        cv2.imwrite(os.path.join(D, cam, n), np.clip(J, 0, 255).astype(np.uint8))
print('wrote %d illumination-changed stereo pairs to %s' % (len(names), D))
