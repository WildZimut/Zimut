#!/usr/bin/env python3
"""Lot 3 : corrections et compléments pour Mistral.

- sols_ombres_marees.md : tuiles de sol plus homogènes pour les Ombres et les Marées (rayures, patchwork) ;
- brasier_retouches.md : 4 éléments du Brasier trop « Sylve » à refaire en version volcanique ;
- rives/<nation>.md : planche « rives » (berges, escaliers, cascades, pontons en angle…) pour les 9 Nations à
  rivière (pas le Plateau des Vents).

    python3 prompts_sprites/mistral/lot3/generer.py
"""
from __future__ import annotations

import importlib.util
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))


def _load(name: str, path: str):
    spec = importlib.util.spec_from_file_location(name, path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


sol = _load("sol", os.path.join(HERE, "..", "generer.py"))
bat = _load("bat", os.path.join(HERE, "..", "batiments", "generer.py"))

SEND = bat.SEND


def elide(text: str) -> str:
    return re.sub(r"\b([dD])e ([aeéèiouœAEÉIOU])", r"\1'\2", text)


# ---------------------------------------------------------------------------------------------------------
# 1. Sols des Ombres et des Marées
# ---------------------------------------------------------------------------------------------------------
SOL_FIX = {
    "ombres": ("Les tuiles actuelles ont un dégradé de lumière d'un coin à l'autre et des stries : une fois "
               "répétées au sol elles forment des rayures en diagonale.",
               "les herbes 1 à 3 sont trois violets TRÈS proches (même luminosité, seule la teinte varie un peu)."),
    "marees": ("Les tuiles actuelles mélangent des verts, des jaunes et des sables trop différents : au sol, cela "
               "fait un patchwork chargé.",
               "les herbes 1 à 4 sont un même vert doux de bord de mer (aucun jaune vif) ; le sable n'apparaît "
               "QUE dans les tuiles 8 à 10."),
}
SOL_RULES = """Chaque tuile est un losange isométrique 2:1 parfait (largeur = 2 × hauteur), vu de dessus,
SANS épaisseur ni tranche, raccordable sans couture avec ses voisines.
TRÈS IMPORTANT pour cette nouvelle version :
- éclairage PARFAITEMENT uniforme sur toute la tuile : aucun dégradé, aucun coin plus clair ou plus sombre,
  aucun bord foncé ;
- aucun motif directionnel (pas de stries, de lignes, de planches ni de rayures diagonales) : seulement de
  petites touches réparties au hasard (brins, cailloux, fleurs) ;
- texture discrète et peu contrastée : vue de loin, chaque tuile doit paraître presque unie ;
- {homog}
Contraintes : image carrée 2048 × 2048, fond blanc pur #FFFFFF, grille 4 × 4 (une tuile centrée par case),
tuiles séparées par au moins 60 px de blanc, pas d'ombre portée, pas de texte.
Ordre exact ligne par ligne, de gauche à droite."""


def sols_md() -> str:
    out = ["# Lot 3 — Sols plus homogènes : Ombres et Marées\n",
           "Deux planches de sol à refaire (même ordre, même chemin : elles remplacent les actuelles). "
           "Joindre la planche actuelle de la Nation et `prompts_sprites/sols/sylvestre_tuiles_copie.jpg` "
           "(référence d'homogénéité).\n"]
    for nat in ("ombres", "marees"):
        d = sol.N[nat]
        why, homog = SOL_FIX[nat]
        path = f"prompts_sprites/sols/{nat}_tuiles.png"
        style = (sol.STYLE.format(refs=sol.REFS) + f"\nNation : {d['zone']} — {d['ambiance']}.\n"
                 f"Palette dominante : {d['palette']}.")
        items = " ; ".join(f"{i + 1} {t}" for i, t in enumerate(d["sol"]))
        body = (f"Correction de {path}. {why}\n\n" + SOL_RULES.format(homog=homog) + f"\n\n{items}.\n\n"
                + SEND.format(path=path))
        out.append(f"## {d['zone']} — `{path}`\n\n### Style commun\n\n```\n{style}\n```\n\n### Prompt\n\n```\n{body}\n```\n")
    return "\n".join(out)


# ---------------------------------------------------------------------------------------------------------
# 2. Retouches du Brasier
# ---------------------------------------------------------------------------------------------------------
BRASIER_RETOUCHES = [
    ("hab_arbre", "1×1", "maisonnette perchée dans un arbre calciné noir aux braises rougeoyantes, échelle de fer, petite cheminée qui fume"),
    ("pl_jardin", "2×2", "jardin de forgeron : parterre bordé de pierres de lave, plantes de feu rouges et orange, petit brasero, banc de fer forgé"),
    ("eau_pont_bois", "2×2", "pont de fer riveté à planches noircies, garde-corps en chaînes, pour franchir un ruisseau de lave (le pont SEUL, sans la lave)"),
    ("eau_cabane", "1×1", "cabane de mineur en tôle de cuivre et pierre sombre sur pilotis de fer, lanterne de feu, pioche appuyée"),
]


def brasier_md() -> str:
    d = bat.N["brasier"]
    path = "prompts_sprites/batiments/brasier_retouches.png"
    lst = [f"{t} [{f}]" for _, f, t in BRASIER_RETOUCHES]
    body = bat.RULES.format(g=2, px=1024) + "\n" + bat.FOOT
    body += ("\n\nCes 4 éléments remplacent des cases du Brasier qui ressemblaient trop à la Sylve (verdure, bois "
             "clair) : ils doivent être nettement VOLCANIQUES (pierre sombre, fer, braises, lueurs orange).\n\n")
    body += " ; ".join(f"{i + 1} {t}" for i, t in enumerate(lst)) + ".\n\n" + SEND.format(path=path)
    names = ", ".join(f"{i + 1} `{r}`" for i, (r, _, _) in enumerate(BRASIER_RETOUCHES))
    return (f"# Lot 3 — Retouches du Brasier\n\nUne petite planche 2 × 2. Joindre `prompts_sprites/batiments/"
            f"brasier_habitations.png` et `brasier_eau.png` (style à garder).\n\n## Style commun\n\n```\n"
            f"{bat.STYLE.format(**d)}\n```\n\n## Retouches — `{path}`\n\n```\n{body}\n```\n\n"
            f"<details><summary>Noms de fichiers produits par la découpe</summary>\n\n{names}\n\n</details>\n")


# ---------------------------------------------------------------------------------------------------------
# 3. Rives
# ---------------------------------------------------------------------------------------------------------
RIVES = [
    ("rive_escalier", "1×1", "escalier de pierre qui descend dans l'eau depuis la berge, marches moussues ; sans l'eau"),
    ("rive_ponton_angle", "2×2", "ponton de bois en L sur pilotis avec poteaux d'amarrage et cordages ; seul, sans l'eau"),
    ("rive_embarcadere", "2×2", "embarcadère couvert d'un petit toit de {toit}, banc et lanterne, sur pilotis ; sans l'eau"),
    ("rive_cascade", "2×2", "petite cascade qui tombe entre deux gros rochers moussus dans un bassin, écume blanche"),
    ("rive_digue", "2×2", "segment droit de berge maçonnée (muret de pierre de soutènement, couronnement de dalles) ; sans l'eau"),
    ("rive_digue_angle", "2×2", "angle de berge maçonnée (même muret que la case précédente, tournant à angle droit) ; sans l'eau"),
    ("rive_nenuphars", "1×1", "groupe de feuilles et fleurs de nénuphar flottantes, dessinées à plat comme posées sur l'eau, sans l'eau"),
    ("rive_massettes", "1×1", "grande touffe de roseaux, massettes et iris d'eau"),
    ("rive_souche", "1×1", "vieille souche moussue à demi immergée avec un champignon, sans l'eau"),
    ("rive_epave", "1×1", "petite barque échouée et retournée sur la berge, coque usée"),
    ("rive_balise", "1×1", "balise flottante ronde avec petit fanion, sans l'eau"),
    ("rive_nasses", "1×1", "nasses et casiers de pêche empilés sur la berge, cordage enroulé"),
    ("rive_carrelet", "1×1", "carrelet : grand filet de pêche carré suspendu à une perche sur une petite plateforme"),
    ("rive_pierres_gue", "1×1", "trois grosses pierres plates alignées pour traverser à gué, sans l'eau"),
    ("rive_arbre_penche", "1×1", "arbre penché au-dessus de l'eau, racines apparentes accrochées à la berge"),
    ("rive_source", "1×1", "source qui jaillit d'un rocher fendu et coule dans une vasque naturelle"),
]
RIVES_OVER = {
    "brasier": {
        "rive_embarcadere": "abri de fer à toit de tuiles rouge braise au bord d'un ruisseau de lave, banc et lanterne de feu ; sans la lave",
        "rive_cascade": "petite chute de lave qui coule entre deux rochers de basalte dans un bassin rougeoyant",
        "rive_nenuphars": "plaques de croûte de lave refroidie flottantes, fissurées d'orange, à plat",
        "rive_massettes": "touffe de plantes de feu aux feuilles rouges et tiges incandescentes",
        "rive_souche": "souche calcinée fumante à demi plongée dans la lave refroidie",
        "rive_epave": "wagonnet de mine renversé au bord de la lave",
        "rive_balise": "borne de fer avec une lanterne de feu, pour signaler la lave",
        "rive_nasses": "seaux de fer et pinces de forgeron posés au bord de la lave",
        "rive_carrelet": "grue de fer qui puise de la lave dans un creuset suspendu",
        "rive_pierres_gue": "trois dalles de basalte alignées pour traverser la lave refroidie",
        "rive_arbre_penche": "arbre calciné penché au-dessus de la lave, braises dans les branches",
        "rive_source": "geyser de vapeur qui jaillit d'un rocher fendu rougeoyant",
    },
    "cristaux": {"rive_massettes": "touffe de cristaux fins et de champignons lumineux au bord de l'eau",
                 "rive_arbre_penche": "champignon géant penché au-dessus de l'eau souterraine"},
    "sables": {"rive_massettes": "touffe de papyrus et de jeunes palmiers d'oasis",
               "rive_arbre_penche": "palmier penché au-dessus de l'eau de l'oasis"},
    "cimes": {"rive_nenuphars": "plaques de glace flottantes, à plat",
              "rive_cascade": "petite cascade à demi gelée entre deux rochers enneigés"},
    "ombres": {"rive_nenuphars": "nénuphars sombres aux fleurs vert spectral lumineux, à plat",
               "rive_source": "source d'eau sarcelle qui jaillit d'un rocher violet entre deux bougies"},
}
RIVER_NATIONS = ["sylvestre", "brasier", "brumes", "cimes", "ombres", "sables", "marees", "cristaux", "rouages"]


def rives_md(nat: str) -> str:
    d = bat.N[nat]
    path = f"prompts_sprites/batiments/{nat}_rives.png"
    over = RIVES_OVER.get(nat, {})
    lst = [over.get(r, t).format(**d) + f" [{f}]" for r, f, t in RIVES]
    eau = "de la lave" if nat == "brasier" else "de l'eau"
    body = bat.RULES.format(g=4, px=512) + "\n" + bat.FOOT
    body += (f"\n\nCes éléments se posent au bord {eau} d'une rivière ou d'un lac déjà dessinés par le jeu : ne dessine "
             f"PAS {eau} elle-même autour des objets (sauf la cascade et la source, qui en font partie).\n\n")
    body += " ; ".join(f"{i + 1} {t}" for i, t in enumerate(lst)) + ".\n\n" + SEND.format(path=path)
    names = ", ".join(f"{i + 1} `{r}`" for i, (r, _, _) in enumerate(RIVES))
    return (f"# Lot 3 — Rives — {d['titre']}\n\nDossier des outils : `{nat}`. Joindre les planches « eau » de la "
            f"Nation (`prompts_sprites/batiments/{nat}_eau.png`).\n\n## Style commun\n\n```\n{bat.STYLE.format(**d)}\n```\n\n"
            f"## Rives — `{path}`\n\n```\n{body}\n```\n\n<details><summary>Noms de fichiers produits par la découpe"
            f"</summary>\n\n{names}\n\n</details>\n")


README = """# Lot 3 : corrections et compléments (commandes Mistral)

Après le lot 2 (bâtiments), trois demandes. Fiches générées par `generer.py`.

| Demande | Fiche | Planches |
|---|---|---|
| Sols plus homogènes (rayures des Ombres, patchwork des Marées) | [sols_ombres_marees.md](sols_ombres_marees.md) | `prompts_sprites/sols/ombres_tuiles.png`, `marees_tuiles.png` (remplacent les actuelles) |
| Retouches du Brasier (4 éléments trop « Sylve ») | [brasier_retouches.md](brasier_retouches.md) | `prompts_sprites/batiments/brasier_retouches.png` (2 × 2) |
| Rives : berges, escaliers, cascades, pontons en angle… | [rives/](rives/) | `prompts_sprites/batiments/<nation>_rives.png` (4 × 4), 9 Nations (pas les Vents) |

**Priorité** : 1) sols, 2) retouches du Brasier, 3) rives (Sylve d'abord pour valider, puis les autres).

Règles habituelles : une planche à la fois, « Style commun » en tête, ordre des cases strict, un objet par case,
fond blanc pur sans plaque de sol ni d'eau, aucun texte, envoi en fichier PNG binaire 2048 × 2048 sur `main`.
"""


def main() -> None:
    def w(name: str, text: str) -> None:
        os.makedirs(os.path.dirname(os.path.join(HERE, name)), exist_ok=True)
        with open(os.path.join(HERE, name), "w", encoding="utf-8") as f:
            f.write(elide(text))
    w("README.md", README)
    w("sols_ombres_marees.md", sols_md())
    w("brasier_retouches.md", brasier_md())
    for nat in RIVER_NATIONS:
        w(f"rives/{nat}.md", rives_md(nat))
    print("lot 3 écrit")


if __name__ == "__main__":
    assert len(RIVES) == 16
    main()
