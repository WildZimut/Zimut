#!/usr/bin/env python3
"""V562 : finit les sprites cuits par tools/bake_sprites_3d.gd — recadrage commun (pieds au même niveau),
réduction à ~340 px de haut, contour sombre façon dessin.
Usage : python3 tools/finish_sprites_3d.py <dossier_brut> <nom> <dossier_sortie>"""
import glob, os, sys
import numpy as np
import cv2

src, name, out = sys.argv[1:4]
files = sorted(glob.glob(os.path.join(src, name + "*.png")))
ims = {f: cv2.imread(f, cv2.IMREAD_UNCHANGED) for f in files}
# boîte commune à toutes les poses (même échelle et même ligne des pieds)
x0 = y0 = 10 ** 9
x1 = y1 = 0
for im in ims.values():
    ys, xs = np.nonzero(im[..., 3] > 8)
    x0, y0, x1, y1 = min(x0, xs.min()), min(y0, ys.min()), max(x1, xs.max()), max(y1, ys.max())
pad = 12
TARGET_H = 340
for f, im in ims.items():
    crop = im[max(0, y0 - pad): y1 + pad, max(0, x0 - pad): x1 + pad]
    s = TARGET_H / crop.shape[0]
    small = cv2.resize(crop, (max(1, int(crop.shape[1] * s)), TARGET_H), interpolation=cv2.INTER_AREA)
    a = small[..., 3]
    ring = cv2.dilate((a > 40).astype(np.uint8), cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (5, 5)))
    ring = cv2.GaussianBlur(ring.astype(np.float32), (3, 3), 0)
    outa = np.maximum(a.astype(np.float32) / 255.0, ring)
    rgb = small[..., :3].astype(np.float32)
    ink = np.array([28, 18, 22], np.float32)   # BGR, contour brun très sombre
    fa = (a.astype(np.float32) / 255.0)[..., None]
    rgb = rgb * fa + ink * (1 - fa)
    res = np.dstack([rgb, outa * 255.0]).clip(0, 255).astype(np.uint8)
    cv2.imwrite(os.path.join(out, os.path.basename(f)), res)
    print(os.path.basename(f), res.shape[1], "x", res.shape[0])
