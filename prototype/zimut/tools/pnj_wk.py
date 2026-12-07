#!/usr/bin/env python3
"""Planches de PNJ de Mistral (prompts_sprites/pnj/<nation>.png : personnages de face sur fond uni, grille
variable) -> assets/sprites/npc/<nation>/pnj_NN.webp (ordre de lecture, détourés, pieds en bas de l'image).

    python3 tools/pnj_wk.py              # toutes les Nations
    python3 tools/pnj_wk.py sylvestre
"""
from __future__ import annotations

import os
import sys

import cv2
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REPO = os.path.normpath(os.path.join(ROOT, "..", ".."))
SRC = os.path.join(REPO, "prompts_sprites", "pnj")
DST = os.path.join(ROOT, "assets", "sprites", "npc")
OUT_H = 256
DROP = {"ombres": [31], "marees": [13]}     # objets découpés seuls (tonneau, sacs), pas des personnages          # hauteur de sortie (px) : assez pour un personnage de 1,6 m à l'écran


def mode_color(img: np.ndarray, region: np.ndarray | None = None) -> np.ndarray:
    px = img.reshape(-1, 3) if region is None else img[region]
    q = (px // 8).astype(np.int32)
    key = q[:, 0] * 1024 + q[:, 1] * 32 + q[:, 2]
    k = np.bincount(key).argmax()
    sel = px[key == k]
    return sel.mean(axis=0)


def dist(img: np.ndarray, col: np.ndarray) -> np.ndarray:
    return np.sqrt(((img.astype(np.float32) - col.astype(np.float32)) ** 2).sum(axis=2))


def cut_sheet(path: str) -> list[np.ndarray]:
    img = cv2.cvtColor(cv2.imread(path), cv2.COLOR_BGR2RGB)
    h, w = img.shape[:2]
    outer = mode_color(img[:40].reshape(-1, 1, 3).reshape(-1, 3).reshape(40, w, 3))
    inner = mode_color(img[h // 4: 3 * h // 4, w // 4: 3 * w // 4])
    fg = (dist(img, inner) > 48) & (dist(img, outer) > 40)
    m = cv2.morphologyEx(fg.astype(np.uint8), cv2.MORPH_OPEN, np.ones((3, 3), np.uint8))
    m = cv2.dilate(m, np.ones((15, 15), np.uint8))
    n, lab, st, cen = cv2.connectedComponentsWithStats(m, connectivity=8)
    boxes = []
    for i in range(1, n):
        x, y, bw, bh, area = st[i]
        if area < 6000 or bw > w * 0.5 or bh > h * 0.5 or bh < 60:
            continue                              # cadre, miettes
        boxes.append((x, y, bw, bh))
    # ordre de lecture : lignes (centres proches) puis colonnes
    boxes.sort(key=lambda b: b[1] + b[3] / 2)
    rows: list[list] = []
    for b in boxes:
        cy = b[1] + b[3] / 2
        if rows and abs(cy - rows[-1][0]) < 80:
            rows[-1][1].append(b)
        else:
            rows.append([cy, [b]])
    order = [b for _, r in rows for b in sorted(r, key=lambda b: b[0])]
    out = []
    med_h = float(np.median([b[3] for b in order])) if order else 0.0
    for (x, y, bw, bh) in order:
        if bh < med_h * 0.62 or bw > bh * 1.15:
            continue                              # objet isolé (outil, tonneau) ou deux éléments soudés

        pad = 4
        x0, y0 = max(0, x - pad), max(0, y - pad)
        crop = img[y0:y + bh + pad, x0:x + bw + pad]
        d = dist(crop, inner)
        # fond : pixels proches de la couleur du fond reliés au bord ; jours enfermés très proches : aussi
        cand = (d < 70).astype(np.uint8)
        nn, lb = cv2.connectedComponents(cand, connectivity=4)
        border = set(np.unique(np.concatenate([lb[0], lb[-1], lb[:, 0], lb[:, -1]])).tolist()) - {0}
        bg = np.isin(lb, list(border))
        tight = (d < 30).astype(np.uint8)
        n3, l3, s3, _ = cv2.connectedComponentsWithStats(tight, connectivity=4)
        for i in range(1, n3):
            if s3[i, cv2.CC_STAT_AREA] >= 40:
                bg |= l3 == i
        fgm = (~bg).astype(np.uint8)
        n2, l2, s2, _ = cv2.connectedComponentsWithStats(fgm, connectivity=8)
        if n2 > 1:
            big = s2[1:, cv2.CC_STAT_AREA].max()
            fgm = np.isin(l2, [i for i in range(1, n2) if s2[i, cv2.CC_STAT_AREA] >= big * 0.03]).astype(np.uint8)
        a = cv2.GaussianBlur(cv2.erode(fgm * 255, np.ones((2, 2), np.uint8)), (0, 0), 0.7)
        rgba = np.dstack([crop, a]).astype(np.uint8)
        ys, xs = np.nonzero(rgba[..., 3] > 10)
        if len(ys) < 500:
            continue
        rgba = rgba[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
        s = OUT_H / rgba.shape[0]
        rgba = cv2.resize(rgba, (max(1, round(rgba.shape[1] * s)), OUT_H), interpolation=cv2.INTER_AREA if s < 1 else cv2.INTER_CUBIC)
        out.append(rgba)
    return out


def main(nations: list[str]) -> None:
    if not nations:
        nations = sorted(f[:-4] for f in os.listdir(SRC) if f.endswith(".png"))
    for nat in nations:
        sprites = cut_sheet(os.path.join(SRC, nat + ".png"))
        out = os.path.join(DST, nat)
        os.makedirs(out, exist_ok=True)
        for f in os.listdir(out):
            if f.startswith("pnj_"):
                os.remove(os.path.join(out, f))
        sprites = [sp for i, sp in enumerate(sprites) if i not in DROP.get(nat, [])]
        for i, sp in enumerate(sprites):
            cv2.imwrite(os.path.join(out, "pnj_%02d.webp" % i), cv2.cvtColor(sp, cv2.COLOR_RGBA2BGRA),
                        [cv2.IMWRITE_WEBP_QUALITY, 92])
        print(f"  {nat} : {len(sprites)} PNJ -> {os.path.relpath(out, ROOT)}")


if __name__ == "__main__":
    main(sys.argv[1:])
