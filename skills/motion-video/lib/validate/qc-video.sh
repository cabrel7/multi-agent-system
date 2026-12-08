#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

PROBLEMES=0
AVERTISSEMENTS=0
DOSSIER_TRAVAIL=""
EXTRACT_DIR=""
EXTRACT_TEMPORAIRE=0
CODE_SOUSTRACTION=""
VIDEO=""
ALLOW_BLACK=""
FRAMES_SPEC=""
PIX_TH="0.10"
PIC_TH="0.98"
FAIL_FREEZE=0
DUREE="0"
NB_FRAMES="0"
AUDIO=0

afficher_aide() {
  printf '%s\n' \
    "Usage: qc-video.sh <video> [options]" \
    "" \
    "Options:" \
    "  --allow-black \"a-b,c-d\"  intervals de noir autorises, en secondes" \
    "  --frames \"1130,2400\"      frames a extraire pour le controle des bords" \
    "  --extract-dir DIR         dossier d'extraction (sinon temporaire, supprime)" \
    "  --fail-freeze             un gel devient un echec (sinon avertissement)" \
    "  --pix-th VALEUR           seuil pixel blackdetect, 0-1 (defaut 0.10)" \
    "  --pic-th VALEUR           seuil ratio blackdetect, 0-1 (defaut 0.98)" \
    "  -h, --help                cette aide" \
    "" \
    "Codes retour: 0 = QC PASS, 1 = QC FAIL, 2 = erreur technique" \
    "" \
    "Sortie: lignes [ETAPE] cle=valeur sur stdout," \
    "        derniere ligne: QC: PASS ou QC: FAIL (n problemes)"
}

ereur() {
  if [[ -n "$DOSSIER_TRAVAIL" && -d "$DOSSIER_TRAVAIL" ]]; then
    printf '[ERREUR] %s (journaux conserves dans %s)\n' "$*" "$DOSSIER_TRAVAIL" >&2
  else
    printf '[ERREUR] %s\n' "$*" >&2
  fi
  exit 2
}

probleme() {
  PROBLEMES=$((PROBLEMES + 1))
  printf '[ECHEC] %s\n' "$*"
}

avertissement() {
  AVERTISSEMENTS=$((AVERTISSEMENTS + 1))
  printf '[AVERTISSEMENT] %s\n' "$*"
}

nettoyer() {
  local statut=$?
  if [[ "$statut" -ne 2 && -n "$DOSSIER_TRAVAIL" && -d "$DOSSIER_TRAVAIL" ]]; then
    rm -rf "$DOSSIER_TRAVAIL"
  fi
  if [[ "$EXTRACT_TEMPORAIRE" -eq 1 && -n "$EXTRACT_DIR" && -d "$EXTRACT_DIR" ]]; then
    rm -rf "$EXTRACT_DIR"
  fi
  return 0
}

ecrire_soustraction() {
  CODE_SOUSTRACTION=$(cat <<'PY'
import sys

autorises = []
for specification in sys.argv[1:]:
    for fragment in specification.split(","):
        fragment = fragment.strip()
        if not fragment:
            continue
        gauche, droite = fragment.split("-")
        autorises.append((float(gauche), float(droite)))

detectes = []
for ligne in sys.stdin:
    ligne = ligne.strip()
    if not ligne:
        continue
    debut, fin = ligne.split()
    detectes.append((float(debut), float(fin)))

resultats = []
for debut, fin in detectes:
    morceaux = [(debut, fin)]
    for bas, haut in autorises:
        suivants = []
        for morceau_debut, morceau_fin in morceaux:
            if haut <= morceau_debut or bas >= morceau_fin:
                suivants.append((morceau_debut, morceau_fin))
                continue
            if bas > morceau_debut:
                suivants.append((morceau_debut, bas))
            if haut < morceau_fin:
                suivants.append((haut, morceau_fin))
        morceaux = suivants
    if morceaux:
        for reste_debut, reste_fin in morceaux:
            resultats.append(("R %.6f %.6f" % (reste_debut, reste_fin), debut))
    else:
        resultats.append(("A %.6f %.6f" % (debut, fin), debut))

for ligne, _ in sorted(resultats, key=lambda item: item[1]):
    print(ligne)
PY
)
}

lire_infos() {
  local json code=0
  json=$(ffprobe -v error -show_entries \
    stream=index,codec_type,codec_name,width,height,avg_frame_rate,r_frame_rate,nb_frames,duration \
    -show_entries format=duration -of json "$VIDEO") || code=$?
  if [[ "$code" -ne 0 || -z "$json" ]]; then
    printf 'ERREUR\n'
    return 0
  fi
  printf '%s' "$json" | python3 -c '
import json
import sys


def entier(valeur, defaut=0):
    try:
        return int(valeur)
    except Exception:
        return defaut


def flottant(valeur, defaut=0.0):
    try:
        return float(valeur)
    except Exception:
        return defaut


def taux(valeur):
    try:
        gauche, droite = str(valeur).split("/")
        if float(droite) == 0:
            return 0.0
        return float(gauche) / float(droite)
    except Exception:
        return 0.0


donnees = json.load(sys.stdin)
video = None
audio = False
for flux in donnees.get("streams", []):
    if flux.get("codec_type") == "video" and video is None:
        video = flux
    elif flux.get("codec_type") == "audio":
        audio = True
if video is None:
    print("NOFLUX")
    sys.exit(0)

fps = taux(video.get("avg_frame_rate", "0/0")) or taux(video.get("r_frame_rate", "0/0"))
format_info = donnees.get("format", {})
duree = flottant(format_info.get("duration")) or flottant(video.get("duration"))
nb_frames = video.get("nb_frames")
if isinstance(nb_frames, int) and nb_frames > 0:
    pass
elif isinstance(nb_frames, str) and nb_frames.isdigit():
    nb_frames = int(nb_frames)
else:
    nb_frames = 0
codec = str(video.get("codec_name") or "")
largeur = entier(video.get("width"))
hauteur = entier(video.get("height"))
print(
    "%s %d %d %.6f %.6f %d %d"
    % (codec, largeur, hauteur, fps, duree, nb_frames, 1 if audio else 0)
)' || printf 'INVALIDE\n'
}

etape_sanite() {
  local infos codec largeur hauteur fps duree nb_frames audio
  infos=$(lire_infos)
  if [[ -z "$infos" || "$infos" == "ERREUR" ]]; then
    ereur "ffprobe n'a pas pu lire $VIDEO"
  fi
  if [[ "$infos" == "INVALIDE" ]]; then
    ereur "analyse ffprobe invalide pour $VIDEO"
  fi
  if [[ "$infos" == "NOFLUX" ]]; then
    ereur "aucun flux video dans $VIDEO"
  fi
  read -r codec largeur hauteur fps duree nb_frames audio <<< "$infos"

  DUREE="$duree"
  NB_FRAMES="$nb_frames"
  AUDIO="$audio"

  printf '[SANITE] fichier=%s\n' "$VIDEO"
  printf '[SANITE] codec=%s\n' "$codec"
  printf '[SANITE] resolution=%sx%s\n' "$largeur" "$hauteur"
  printf '[SANITE] fps=%.3f\n' "$fps"
  printf '[SANITE] duree=%.3fs\n' "$duree"
  printf '[SANITE] frames=%s\n' "$nb_frames"
  if [[ "$audio" -eq 1 ]]; then
    printf '[SANITE] audio=oui\n'
  else
    printf '[SANITE] audio=non\n'
  fi

  if [[ "$codec" != "h264" ]]; then
    probleme "codec $codec != h264"
  fi
  if (( largeur % 2 != 0 )); then
    probleme "largeur impaire: $largeur"
  fi
  if (( hauteur % 2 != 0 )); then
    probleme "hauteur impaire: $hauteur"
  fi
  if awk -v v="$fps" 'BEGIN { exit !(v <= 0) }'; then
    avertissement "framerate illisible"
  fi
  if awk -v v="$duree" 'BEGIN { exit !(v <= 0) }'; then
    avertissement "duree illisible"
  fi
}

etape_noir() {
  local log="$DOSSIER_TRAVAIL/blackdetect.log"
  local lignes resultat etiquette debut fin
  local nb_detectes=0 nb_autorises=0 nb_restants=0

  printf '[NOIR] filtre=blackdetect:d=0.05:pix_th=%s:pic_th=%s\n' "$PIX_TH" "$PIC_TH"
  if [[ -n "$ALLOW_BLACK" ]]; then
    printf '[NOIR] autorises=%s\n' "$ALLOW_BLACK"
  else
    printf '[NOIR] autorises=aucun\n'
  fi
  if ! ffmpeg -nostdin -hide_banner -i "$VIDEO" \
    -vf "blackdetect=d=0.05:pix_th=$PIX_TH:pic_th=$PIC_TH" \
    -f null - 2>"$log"; then
    ereur "blackdetect a echoue"
  fi

  lignes=$(grep -oE 'black_start:[0-9]+([.][0-9]+)?[[:space:]]+black_end:[0-9]+([.][0-9]+)?' "$log" \
    | sed -E 's/black_start:([0-9.]+)[[:space:]]+black_end:([0-9.]+)/\1 \2/' || true)
  if [[ -z "$lignes" ]]; then
    printf '[NOIR] detectes=0 autorises=0 restants=0\n'
    return 0
  fi

  resultat=$(printf '%s\n' "$lignes" | python3 -c "$CODE_SOUSTRACTION" "$ALLOW_BLACK") \
    || ereur "soustraction des intervalles de noir impossible"

  while read -r etiquette debut fin; do
    [[ -n "$etiquette" ]] || continue
    if [[ "$etiquette" == "A" ]]; then
      nb_autorises=$((nb_autorises + 1))
      printf '[NOIR] autorise=%s-%s\n' "$debut" "$fin"
    else
      nb_restants=$((nb_restants + 1))
      probleme "noir non autorise: ${debut}s -> ${fin}s"
    fi
  done <<< "$resultat"

  nb_detectes=$((nb_autorises + nb_restants))
  printf '[NOIR] detectes=%d autorises=%d restants=%d\n' \
    "$nb_detectes" "$nb_autorises" "$nb_restants"
}

etape_gel() {
  local log="$DOSSIER_TRAVAIL/freezedetect.log"
  local paires debut fin nb=0

  printf '[GEL] filtre=freezedetect:n=-60dB:d=1.5\n'
  if ! ffmpeg -nostdin -hide_banner -i "$VIDEO" \
    -vf "freezedetect=n=-60dB:d=1.5" -f null - 2>"$log"; then
    ereur "freezedetect a echoue"
  fi

  paires=$(awk '
    {
      if (match($0, /freeze_start: *[0-9.]+/)) {
        valeur = substr($0, RSTART)
        sub(/freeze_start: */, "", valeur)
        debut = valeur + 0
        ouvert = 1
      } else if (match($0, /freeze_end: *[0-9.]+/)) {
        valeur = substr($0, RSTART)
        sub(/freeze_end: */, "", valeur)
        if (ouvert) {
          printf "%.6f %.6f\n", debut, valeur + 0
          ouvert = 0
        }
      }
    }
    END {
      if (ouvert) {
        printf "%.6f -1\n", debut
      }
    }' "$log") || ereur "lecture du journal freezedetect impossible"

  while read -r debut fin; do
    [[ -n "$debut" ]] || continue
    nb=$((nb + 1))
    if awk -v v="$fin" 'BEGIN { exit !(v < 0) }'; then
      fin="$DUREE"
    fi
    printf '[GEL] gel=%s-%s\n' "$debut" "$fin"
    if [[ "$FAIL_FREEZE" -eq 1 ]]; then
      probleme "gel non desire: ${debut}s -> ${fin}s"
    else
      avertissement "gel: ${debut}s -> ${fin}s (statique honore, --fail-freeze pour bloquer)"
    fi
  done <<< "$paires"

  printf '[GEL] detectes=%d\n' "$nb"
}

etape_son() {
  local log="$DOSSIER_TRAVAIL/ebur128.log"
  local integrale crete

  if [[ "$AUDIO" -ne 1 ]]; then
    avertissement "aucun flux audio, controle de loudness ignore"
    return 0
  fi
  if ! ffmpeg -nostdin -hide_banner -i "$VIDEO" -vn \
    -af "ebur128=framelog=verbose:peak=true" -f null - 2>"$log"; then
    ereur "ebur128 a echoue"
  fi

  integrale=$(grep -E '^[[:space:]]*I:[[:space:]]+-?[0-9]' "$log" | tail -n 1 \
    | grep -oE '\-?[0-9]+([.][0-9]+)?' | head -n 1 || true)
  crete=$(grep -E '^[[:space:]]*Peak:[[:space:]]+-?[0-9]' "$log" | tail -n 1 \
    | grep -oE '\-?[0-9]+([.][0-9]+)?' | head -n 1 || true)

  if [[ -z "$integrale" && -z "$crete" ]]; then
    avertissement "mesures ebur128 indisponibles"
    return 0
  fi
  printf '[SON] I=%s LUFS\n' "${integrale:-n/a}"
  printf '[SON] TP=%s dBFS\n' "${crete:-n/a}"
  if [[ -n "$integrale" ]]; then
    if awk -v v="$integrale" 'BEGIN { exit !(v < -16.5 || v > -15.5) }'; then
      avertissement "loudness ${integrale} LUFS hors plage -16.5..-15.5"
    fi
  fi
  if [[ -n "$crete" ]]; then
    if awk -v v="$crete" 'BEGIN { exit !(v > -1.0) }'; then
      avertissement "true peak ${crete} dBFS superieur a -1.0"
    fi
  fi
}

etape_frames() {
  local brut numero code=0 sortie ligne journal index src cible prefix expr
  local -a frames=()

  if [[ -z "$FRAMES_SPEC" ]]; then
    return 0
  fi

  IFS=',' read -ra brut <<< "$FRAMES_SPEC"
  for numero in "${brut[@]}"; do
    numero="${numero// /}"
    [[ -n "$numero" ]] || continue
    if [[ ! "$numero" =~ ^[0-9]+$ ]]; then
      ereur "frame invalide: $numero (entier attendu)"
    fi
    frames+=("$numero")
  done
  if [[ "${#frames[@]}" -eq 0 ]]; then
    ereur "--frames fourni mais vide"
  fi

  mapfile -t frames < <(printf '%s\n' "${frames[@]}" | sort -nu)

  if [[ "$NB_FRAMES" != "0" ]]; then
    for numero in "${frames[@]}"; do
      if (( numero >= NB_FRAMES )); then
        avertissement "frame $numero hors video ($NB_FRAMES frames au total)"
      fi
    done
  fi

  if [[ -n "$EXTRACT_DIR" ]]; then
    mkdir -p "$EXTRACT_DIR" || ereur "impossible de creer $EXTRACT_DIR"
  else
    EXTRACT_DIR=$(mktemp -d)
    EXTRACT_TEMPORAIRE=1
  fi

  printf '[FRAMES] demandees=%s\n' "$(IFS=,; printf '%s' "${frames[*]}")"
  printf '[FRAMES] dossier=%s\n' "$EXTRACT_DIR"

  expr=""
  for numero in "${frames[@]}"; do
    expr+="eq(n,${numero})+"
  done
  expr="${expr%+}"
  prefix="qc_tmp_"
  rm -f "$EXTRACT_DIR/${prefix}"*.png
  if ! ffmpeg -nostdin -hide_banner -loglevel error -i "$VIDEO" \
    -vf "select='$expr'" -fps_mode vfr \
    -frames:v "${#frames[@]}" -y "$EXTRACT_DIR/${prefix}%05d.png"; then
    ereur "extraction des frames impossible"
  fi

  for index in "${!frames[@]}"; do
    src="$EXTRACT_DIR/${prefix}$(printf '%05d' "$((index + 1))").png"
    cible="$EXTRACT_DIR/$(printf '%05d' "${frames[$index]}").png"
    if [[ ! -f "$src" ]]; then
      ereur "frame ${frames[$index]} non extraite (absent: $src)"
    fi
    mv -f "$src" "$cible"
  done

  journal="$DOSSIER_TRAVAIL/edge_bright.log"
  sortie=$(python3 "$SCRIPT_DIR/edge_bright.py" "$EXTRACT_DIR" 2>"$journal") || code=$?
  if [[ "$code" -eq 2 ]]; then
    [[ -s "$journal" ]] && cat "$journal" >&2
    ereur "edge_bright a echoue"
  fi
  if [[ -n "$sortie" ]]; then
    while IFS= read -r ligne; do
      [[ -n "$ligne" ]] || continue
      printf '%s\n' "$ligne"
      numero=$(printf '%s' "$ligne" | grep -oE '"frame": *[0-9]+' | grep -oE '[0-9]+' | head -n 1 || true)
      if [[ -n "$numero" ]]; then
        probleme "element coupe par le bord de la frame $numero"
      else
        probleme "element coupe par le bord d'une frame"
      fi
    done <<< "$sortie"
  fi
  if [[ -s "$journal" ]]; then
    while IFS= read -r ligne; do
      printf '[FRAMES] %s\n' "${ligne#\[edge_bright\] }"
    done < "$journal"
  fi
}

main() {
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --allow-black)
        [[ $# -ge 2 ]] || ereur "--allow-black requiert une valeur"
        [[ -n "$2" ]] || ereur "--allow-black ne peut pas etre vide"
        ALLOW_BLACK="$2"
        shift 2
        ;;
      --frames)
        [[ $# -ge 2 ]] || ereur "--frames requiert une valeur"
        [[ -n "$2" ]] || ereur "--frames ne peut pas etre vide"
        FRAMES_SPEC="$2"
        shift 2
        ;;
      --extract-dir)
        [[ $# -ge 2 ]] || ereur "--extract-dir requiert une valeur"
        [[ -n "$2" ]] || ereur "--extract-dir ne peut pas etre vide"
        EXTRACT_DIR="$2"
        shift 2
        ;;
      --pix-th)
        [[ $# -ge 2 ]] || ereur "--pix-th requiert une valeur"
        PIX_TH="$2"
        shift 2
        ;;
      --pic-th)
        [[ $# -ge 2 ]] || ereur "--pic-th requiert une valeur"
        PIC_TH="$2"
        shift 2
        ;;
      --fail-freeze)
        FAIL_FREEZE=1
        shift
        ;;
      -h | --help)
        afficher_aide
        exit 0
        ;;
      -*)
        ereur "option inconnue: $1"
        ;;
      *)
        if [[ -n "$VIDEO" ]]; then
          ereur "argument inattendu: $1"
        fi
        VIDEO="$1"
        shift
        ;;
    esac
  done

  if [[ -z "$VIDEO" ]]; then
    afficher_aide >&2
    ereur "video manquante"
  fi
  [[ -f "$VIDEO" ]] || ereur "fichier introuvable: $VIDEO"
  [[ -r "$VIDEO" ]] || ereur "fichier illisible: $VIDEO"
  command -v ffmpeg >/dev/null 2>&1 || ereur "ffmpeg absent du PATH"
  command -v ffprobe >/dev/null 2>&1 || ereur "ffprobe absent du PATH"
  command -v python3 >/dev/null 2>&1 || ereur "python3 absent du PATH"

  if [[ -n "$ALLOW_BLACK" ]]; then
    if [[ ! "$ALLOW_BLACK" =~ ^[0-9]+([.][0-9]+)?-[0-9]+([.][0-9]+)?(,[0-9]+([.][0-9]+)?-[0-9]+([.][0-9]+)?)*$ ]]; then
      ereur "--allow-black invalide: $ALLOW_BLACK (format attendu: 82.8-84.0,0-0.2)"
    fi
  fi
  if [[ ! "$PIX_TH" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    ereur "--pix-th invalide: $PIX_TH"
  fi
  if [[ ! "$PIC_TH" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    ereur "--pic-th invalide: $PIC_TH"
  fi
  if [[ -n "$FRAMES_SPEC" ]]; then
    local -a verification=()
    local cible_frame
    IFS=',' read -ra verification <<< "$FRAMES_SPEC"
    for cible_frame in "${verification[@]}"; do
      cible_frame="${cible_frame// /}"
      if [[ -z "$cible_frame" ]]; then
        continue
      fi
      if [[ ! "$cible_frame" =~ ^[0-9]+$ ]]; then
        ereur "frame invalide: $cible_frame (entier attendu)"
      fi
    done
  fi

  DOSSIER_TRAVAIL=$(mktemp -d)
  trap nettoyer EXIT
  ecrire_soustraction

  etape_sanite
  etape_noir
  etape_gel
  etape_son
  etape_frames

  printf '[RECAP] problemes=%d avertissements=%d\n' "$PROBLEMES" "$AVERTISSEMENTS"
  if [[ "$PROBLEMES" -eq 0 ]]; then
    printf 'QC: PASS\n'
    exit 0
  fi
  printf 'QC: FAIL (%d problemes)\n' "$PROBLEMES"
  exit 1
}

main "$@"
