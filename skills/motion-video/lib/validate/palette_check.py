#!/usr/bin/env python3
import argparse
import json
import os
import re
import sys

from PIL import Image

PALETTE_DEFAUT = "0B0D13,FF6A1A,F2E9D8"
TOLERANCE_DEFAUTE = 95.0
COUVERTURE_MIN_DEFAUTE = 0.8
COULEURS_DOMINANTES = 5
COULEURS_QUANTIFIEES = 64
EXTENSIONS = (".png", ".jpg", ".jpeg")


def ecrire_erreur(message):
    print("[palette_check] ERREUR %s" % message, file=sys.stderr)


def ecrire_avertissement(message):
    print("[palette_check] AVERTISSEMENT %s" % message, file=sys.stderr)


def parser_palette(specification):
    couleurs = []
    for fragment in specification.split(","):
        fragment = fragment.strip().lstrip("#")
        if not fragment:
            continue
        if re.fullmatch(r"[0-9a-fA-F]{6}", fragment) is None:
            raise ValueError("couleur invalide %r (attendu RRGGBB)" % fragment)
        couleurs.append(
            (int(fragment[0:2], 16), int(fragment[2:4], 16), int(fragment[4:6], 16))
        )
    if not couleurs:
        raise ValueError("palette vide")
    return couleurs


def liste_images(dossier):
    fichiers = []
    for nom in sorted(os.listdir(dossier)):
        chemin = os.path.join(dossier, nom)
        if os.path.isfile(chemin) and nom.lower().endswith(EXTENSIONS):
            fichiers.append(chemin)
    return fichiers


def numero_frame(chemin, indice):
    groupes = re.findall(r"\d+", os.path.basename(chemin))
    if groupes:
        return int(groupes[-1])
    return indice


def distance_rgb(a, b):
    return (
        (a[0] - b[0]) ** 2 + (a[1] - b[1]) ** 2 + (a[2] - b[2]) ** 2
    ) ** 0.5


def moyenne_canal(canal):
    histogramme = canal.histogram()
    total = sum(histogramme)
    if total == 0:
        return 0.0
    return sum(index * compte for index, compte in enumerate(histogramme)) / total


def chaleur(image_rgb):
    rouge, _, bleu = image_rgb.split()
    return moyenne_canal(rouge) - moyenne_canal(bleu)


def dominantes(image_rgb, palette, tolerance):
    quantifiee = image_rgb.quantize(
        colors=COULEURS_QUANTIFIEES, method=Image.Quantize.FASTOCTREE
    )
    table = quantifiee.getpalette() or []
    histogramme = quantifiee.histogram()
    nb = len(table) // 3
    total = sum(histogramme[:nb])
    if total == 0:
        return [], 0.0
    hors_palette = 0.0
    candidats = []
    for index in range(nb):
        compte = histogramme[index] if index < len(histogramme) else 0
        if compte <= 0:
            continue
        couleur = (table[3 * index], table[3 * index + 1], table[3 * index + 2])
        proche = min(distance_rgb(couleur, permise) for permise in palette)
        if proche > tolerance:
            hors_palette += compte
        candidats.append((compte, couleur))
    candidats.sort(reverse=True)
    liste = ["#%02X%02X%02X" % couleur for _, couleur in candidats[:COULEURS_DOMINANTES]]
    return liste, hors_palette / total * 100.0


def main():
    parseur = argparse.ArgumentParser(
        description="Contrôle palette d'un jeu de frames (sortie JSONL sur stdout)."
    )
    parseur.add_argument("dir_frames", help="dossier contenant les frames png/jpg")
    parseur.add_argument(
        "--palette",
        default=PALETTE_DEFAUT,
        help="couleurs autorisees separees par des virgules (defaut %s)" % PALETTE_DEFAUT,
    )
    parseur.add_argument(
        "--tol",
        type=float,
        default=TOLERANCE_DEFAUTE,
        help="distance RGB maximale a une couleur autorisee (defaut %s)" % int(TOLERANCE_DEFAUTE),
    )
    parseur.add_argument(
        "--min-coverage",
        type=float,
        default=COUVERTURE_MIN_DEFAUTE,
        help="couverture minimale de la palette, 0-1 (defaut %s)" % COUVERTURE_MIN_DEFAUTE,
    )
    parseur.add_argument(
        "--min-warmth",
        type=float,
        default=None,
        help="chaleur minimale (moyenne R - moyenne B) attendue par frame",
    )
    parseur.add_argument(
        "--fail",
        action="store_true",
        help="code retour 1 si au moins une alerte",
    )
    args = parseur.parse_args()

    if not 0.0 <= args.min_coverage <= 1.0:
        ecrire_erreur("--min-coverage doit etre compris entre 0 et 1")
        return 2

    try:
        palette = parser_palette(args.palette)
    except ValueError as exception:
        ecrire_erreur(str(exception))
        return 2

    if not os.path.isdir(args.dir_frames):
        ecrire_erreur("dossier introuvable: %s" % args.dir_frames)
        return 2

    images = liste_images(args.dir_frames)
    if not images:
        ecrire_erreur("aucune image png/jpg dans %s" % args.dir_frames)
        return 2

    seuil = (1.0 - args.min_coverage) * 100.0
    alertes = 0

    for indice, chemin in enumerate(images, start=1):
        try:
            image_rgb = Image.open(chemin).convert("RGB")
        except OSError as exception:
            ecrire_erreur("image illisible %s: %s" % (chemin, exception))
            return 2
        couleurs_dominantes, hors_palette = dominantes(image_rgb, palette, args.tol)
        chaleur_frame = chaleur(image_rgb)
        frame = numero_frame(chemin, indice)
        print(
            json.dumps(
                {
                    "frame": frame,
                    "dominant": couleurs_dominantes,
                    "offpalette_pct": round(hors_palette, 1),
                    "warmth": round(chaleur_frame, 1),
                },
                ensure_ascii=False,
            )
        )
        if hors_palette > seuil:
            alertes += 1
            ecrire_avertissement(
                "frame=%d offpalette_pct=%.1f seuil=%.1f"
                % (frame, hors_palette, seuil)
            )
        if args.min_warmth is not None and chaleur_frame < args.min_warmth:
            alertes += 1
            ecrire_avertissement(
                "frame=%d warmth=%.1f minimum=%.1f"
                % (frame, chaleur_frame, args.min_warmth)
            )

    print(
        "[palette_check] frames=%d alertes=%d seuil_offpalette=%.1f"
        % (len(images), alertes, seuil),
        file=sys.stderr,
    )

    if args.fail and alertes:
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
