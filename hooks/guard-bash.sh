#!/bin/bash
# PreToolUse (Bash) — garde-fou « pas d'opération en masse », ACTIVÉ PAR LE PROJET (`env.GARDE_MASSE=1` dans
# `.claude/settings.json`). Bloque : sed -i / perl -pi / rpl sur plusieurs fichiers ou un glob, xargs vers sed -i.
# exit 2 = blocage (message sur stderr). Sans l'option : ne fait rien (autres projets inchangés).
INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty')
[ -z "$CMD" ] && exit 0
ACTIF="${GARDE_MASSE:-$(jq -r '.env.GARDE_MASSE // empty' "${CLAUDE_PROJECT_DIR:-$PWD}/.claude/settings.json" 2>/dev/null)}"
[ "$ACTIF" = "1" ] || exit 0
if printf '%s' "$CMD" | grep -qE '(^|[;&|[:space:]])(sed|perl|rpl)[[:space:]]+(-[a-zA-Z]*i[a-zA-Z]*|-pi)'; then
  # Un seul fichier explicite sans glob : toléré. Plusieurs fichiers, glob, xargs/find -exec : bloqué.
  if printf '%s' "$CMD" | grep -qE '(xargs|find .* -exec|\*|\?)' ; then
    echo "BLOQUÉ — remplacement en masse interdit par le projet (sed -i / perl -pi sur plusieurs fichiers ou glob). Modifie les fichiers un par un après lecture." >&2; exit 2
  fi
  N=$(printf '%s' "$CMD" | grep -oE '[[:alnum:]_./-]+\.[A-Za-z]{1,6}([[:space:]]|$)' | sort -u | wc -l)
  if [ "$N" -gt 1 ]; then
    echo "BLOQUÉ — remplacement sur plusieurs fichiers interdit par le projet. Modifie les fichiers un par un après lecture." >&2; exit 2
  fi
fi
exit 0
