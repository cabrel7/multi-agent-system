#!/usr/bin/env python3
import argparse
import json
import os
import re
import sys

from PIL import Image

BANDE_RANGES = 6
LUM_CLAIRE = 190
LUM_SOMBRE = 70
MEDIANE_SOMBRE_MAX = 90
MEDIANE_CLAIRE_MIN = 160
RUN_MIN_PX = 120
MARGE_BORD_RATIO = 0.02
EXTENSIONS = (".png", ".jpg", ".jpeg")


def ecrire_erreur(message):
    print("[edge_bright] ERREUR %s" % message, file=sys.stderr)


def numero_frame(chemin, indice):
    groupes = re.findall(r"\d+", os.path.basename(chemin))
    if groupes:
        return int(groupes[-1])
    return indice


def lister_images(dossier):
    fichiers = []
    for nom in sorted(os.listdir(dossier)):
        chemin = os.path.join(dossier, nom)
        if not os.path.isfile(chemin):
            continue
        if not nom.lower().endswith(EXTENSIONS):
            continue
        fichiers.append(chemin)
    return fichiers


def bandes(bande, largeur, lignes):
    pixels = bande.tobytes()
    tri = sorted(pixels)
    mediane = tri[len(tri) // 2]
    colonnes = []
    for x in range(largeur):
        valeurs = [pixels[y * largeur + x] for y in range(lignes)]
        colonnes.append(valeurs)
    return mediane, colonnes


def plus_longue_run(valeurs, cible, sens):
    meilleur = 0
    courant = 0
    for valeur in valeurs:
        if sens(valeur, cible):
            courant += 1
            if courant > meilleur:
                meilleur = courant
        else:
            courant = 0
    if meilleur < RUN_MIN_PX:
        return 0
    return meilleur


def analyser_image(chemin, indice, pleine_largeur):
    image = Image.open(chemin)
    niveaux = image.convert("L")
    largeur, hauteur = niveaux.size
    lignes = min(BANDE_RANGES, max(1, hauteur // 2))
    if largeur < RUN_MIN_PX:
        return []
    marge = 0 if pleine_largeur else max(1, int(largeur * MARGE_BORD_RATIO))
    if largeur - 2 * marge < RUN_MIN_PX:
        marge = 0
    signalements = []
    frame = numero_frame(chemin, indice)
    for position in ("top", "bottom"):
        if position == "top":
            zone = niveaux.crop((0, 0, largeur, lignes))
        else:
            zone = niveaux.crop((0, hauteur - lignes, largeur, hauteur))
        mediane, colonnes = bandes(zone, largeur, lignes)
        tronc = colonnes[marge:largeur - marge]
        run_px = 0
        if mediane <= MEDIANE_SOMBRE_MAX:
            valeurs = [max(colonne) for colonne in tronc]
            run_px = plus_longue_run(valeurs, LUM_CLAIRE, lambda v, c: v >= c)
        elif mediane >= MEDIANE_CLAIRE_MIN:
            valeurs = [min(colonne) for colonne in tronc]
            run_px = plus_longue_run(valeurs, LUM_SOMBRE, lambda v, c: v <= c)
        if run_px:
            signalements.append(
                {"frame": frame, "edge": position, "run_px": run_px, "median": mediane}
            )
    return signalements


def main():
    parseur = argparse.ArgumentParser(
        description="Détecte du texte tranché par le bord haut ou bas d'une image."
    )
    parseur.add_argument("dir_frames", help="dossier contenant les frames png/jpg")
    parseur.add_argument(
        "--full",
        action="store_true",
        help="analyse la pleine largeur au lieu d'ignorer 2%% de chaque bord",
    )
    parseur.add_argument(
        "--fail",
        action="store_true",
        help="code retour 1 si au moins un signalement",
    )
    args = parseur.parse_args()

    dossier = args.dir_frames
    if not os.path.isdir(dossier):
        ecrire_erreur("dossier introuvable: %s" % dossier)
        return 2

    images = lister_images(dossier)
    if not images:
        ecrire_erreur("aucune image png/jpg dans %s" % dossier)
        return 2

    total_signalements = 0
    for indice, chemin in enumerate(images, start=1):
        try:
            signalements = analyser_image(chemin, indice, args.full)
        except OSError as exception:
            ecrire_erreur("image illisible %s: %s" % (chemin, exception))
            return 2
        for signalement in signalements:
            total_signalements += 1
            print(json.dumps(signalement, ensure_ascii=False))

    print(
        "[edge_bright] frames=%d signalements=%d"
        % (len(images), total_signalements),
        file=sys.stderr,
    )

    if args.fail and total_signalements:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
