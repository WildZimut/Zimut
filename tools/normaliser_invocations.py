#!/usr/bin/env python3
"""Normalise les sprites d'invocation (assets/sprites/summons/*.png).

Les sprites livrés en 1024x1024 ont de grandes marges transparentes : en jeu,
la texture est ancrée par son bord bas et mise à l'échelle par sa hauteur,
donc les marges rapetissent l'invocation et la font flotter au-dessus du sol.

Pour chaque PNG plus grand que --seuil :
  1. recadrage sur la boîte englobante de l'alpha (+ marge de quelques px) ;
  2. réduction pour que le grand côté fasse au plus --taille px ;
  3. suppression du liseré magenta (fond de détourage) sur les bords semi-transparents ;
  (option --redetourer : refait d'abord le détourage, l'alpha livré ayant
   parfois effacé des parties de l'objet — tronc d'arbre, socle du pilier…)
  4. « bleed » : les pixels totalement transparents prennent la couleur du
     pixel opaque le plus proche, pour éviter un halo au filtrage linéaire.

Usage : python3 tools/normaliser_invocations.py [--taille 384] [--seuil 400] [fichiers...]
"""
import argparse
import pathlib
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

DOSSIER = pathlib.Path(__file__).resolve().parent.parent / "prototype/zimut/assets/sprites/summons"


def despill_magenta(rgb: np.ndarray, a: np.ndarray) -> np.ndarray:
	"""Ramène le magenta des bords semi-transparents vers une teinte neutre."""
	r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
	edge = (a > 0) & (a < 250)
	spill = np.minimum(r, b) - g
	s = np.where(edge & (spill > 0), spill, 0)
	out = rgb.copy()
	out[..., 0] = r - s
	out[..., 2] = b - s
	return out


def bleed(rgb: np.ndarray, a: np.ndarray) -> np.ndarray:
	"""Copie dans chaque pixel transparent la couleur du pixel visible le plus proche."""
	vis = a > 16
	if not vis.any():
		return rgb
	_, (iy, ix) = ndimage.distance_transform_edt(~vis, return_indices=True)
	out = rgb[iy, ix]
	out[vis] = rgb[vis]
	return out


def rekey(rgb, hint=None):
	"""Re-détoure depuis le RVB d'origine (sous l'alpha) : le fond magenta relié aux bords
	devient transparent ; `hint` (masque de premier plan) écarte les ombres portées."""
	f=rgb.astype(float)/255
	r,g,b=f[...,0],f[...,1],f[...,2]
	mx=f.max(-1); mn=f.min(-1); d=mx-mn+1e-6
	h=np.where(mx==r,((g-b)/d)%6,np.where(mx==g,(b-r)/d+2,(r-g)/d+4))*60
	s=d/(mx+1e-6)
	H,W=r.shape
	edge_cols=np.concatenate([f[:,:12],f[:,-12:]],1)
	rowbg=np.median(edge_cols,1)			   # couleur de fond par ligne (dégradés verticaux)
	rowbg=ndimage.uniform_filter1d(rowbg,31,axis=0)
	dist=np.sqrt(((f-rowbg[:,None,:])**2).sum(-1))
	cand=(((h>=280)|(h<=8))&(s>0.12)&(dist<0.36))|(dist<0.10)
	lab,n=ndimage.label(cand,structure=np.ones((3,3)))
	border=set(np.unique(np.concatenate([lab[0],lab[-1],lab[:,0],lab[:,-1]])))-{0}
	bg=np.isin(lab,list(border))
	fg=~bg
	if hint is not None:
		fg&=ndimage.binary_dilation(hint,iterations=2)
	# enlève les miettes isolées
	lab2,n2=ndimage.label(fg)
	if n2:
		sz=ndimage.sum(fg,lab2,range(1,n2+1))
		keep=np.isin(lab2,np.nonzero(sz>=40)[0]+1)
		fg&=keep
	fg=ndimage.binary_fill_holes(fg)&(fg|~cand)  # trous non magenta comblés
	a=fg.astype(float)
	edge=fg&~ndimage.binary_erosion(fg)
	a[edge]=0.6
	out=f.copy()
	sp=np.clip(np.minimum(r,b)-g,0,None)
	m=edge|(ndimage.binary_dilation(edge)&fg)
	out[...,0]=np.where(m,r-sp,r); out[...,2]=np.where(m,b-sp,b)
	return (np.dstack([out,a])*255).clip(0,255).astype(np.uint8)


def masque_rembg(rgb: np.ndarray):
	try:
		from rembg import new_session, remove
	except ImportError:
		return None
	global _SESSION
	if "_SESSION" not in globals():
		_SESSION = new_session("isnet-general-use")
	m = remove(Image.fromarray(rgb.astype(np.uint8)), session=_SESSION, only_mask=True)
	return np.asarray(m) > 80


def traiter(p: pathlib.Path, taille: int, pad: int, redetourer: bool) -> str:
	im = Image.open(p).convert("RGBA")
	w0, h0 = im.size
	arr = np.asarray(im).astype(np.int32)
	if redetourer:
		hint = arr[..., 3] > 0
		mr = masque_rembg(arr[..., :3])
		if mr is not None:
			hint |= mr
		arr = rekey(arr[..., :3].astype(np.uint8), hint).astype(np.int32)
	a = arr[..., 3]
	ys, xs = np.nonzero(a > 8)
	if len(xs) == 0:
		return f"{p.name}: vide, ignoré"
	x0, x1 = max(0, xs.min() - pad), min(w0, xs.max() + 1 + pad)
	y0, y1 = max(0, ys.min() - pad), min(h0, ys.max() + 1 + pad)
	arr = arr[y0:y1, x0:x1]
	rgb = despill_magenta(arr[..., :3], arr[..., 3])
	# Prémultiplication pour un redimensionnement sans halo, puis bleed.
	alpha = arr[..., 3]
	rgb = bleed(rgb, alpha)
	crop = Image.fromarray(np.dstack([rgb, alpha]).clip(0, 255).astype(np.uint8), "RGBA")
	cw, ch = crop.size
	k = min(1.0, taille / max(cw, ch))
	if k < 1.0:
		crop = crop.resize((max(1, round(cw * k)), max(1, round(ch * k))), Image.LANCZOS)
	out = np.asarray(crop).astype(np.int32)
	rgb2 = bleed(out[..., :3], out[..., 3])
	final = Image.fromarray(np.dstack([rgb2, out[..., 3]]).clip(0, 255).astype(np.uint8), "RGBA")
	final.save(p, optimize=True)
	return f"{p.name}: {w0}x{h0} -> {final.size[0]}x{final.size[1]}"


def main() -> int:
	ap = argparse.ArgumentParser()
	ap.add_argument("fichiers", nargs="*")
	ap.add_argument("--taille", type=int, default=384)
	ap.add_argument("--seuil", type=int, default=400, help="ne traite que les PNG dont un côté dépasse ce seuil")
	ap.add_argument("--pad", type=int, default=6)
	ap.add_argument("--redetourer", action="store_true", help="refait le détourage depuis le RVB (fond magenta) ; utilise rembg s'il est installé")
	args = ap.parse_args()
	files = [pathlib.Path(f) for f in args.fichiers] or sorted(DOSSIER.glob("*.png"))
	for p in files:
		with Image.open(p) as im:
			if max(im.size) <= args.seuil:
				continue
		print(traiter(p, args.taille, args.pad, args.redetourer))
	return 0


if __name__ == "__main__":
	sys.exit(main())
