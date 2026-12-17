#!/bin/bash
# PreToolUse (Read) — PROJECT_CONTEXT.md se lit PAR SECTION : un gros fichier de contexte lu en entier à chaque agent
# est le premier poste de jetons. Au-delà de CONTEXT_READ_MAX lignes (300), une lecture sans `limit` (ou avec un limit
# plus grand) est refusée et la table des sections est renvoyée : l'agent relit seulement la section utile.
INPUT=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
F=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')
case "$F" in */PROJECT_CONTEXT.md|PROJECT_CONTEXT.md) ;; *) exit 0 ;; esac
[ -f "$F" ] || exit 0
MAX="${CONTEXT_READ_MAX:-300}"
LIM=$(printf '%s' "$INPUT" | jq -r '.tool_input.limit // empty')
[ -n "$LIM" ] && [ "$LIM" -le "$MAX" ] 2>/dev/null && exit 0
N=$(wc -l < "$F" | tr -d ' ')
[ "$N" -le "$MAX" ] && exit 0
TOC=$(grep -nE '^#{1,3} ' "$F" | head -80)
{ echo "BLOQUÉ — PROJECT_CONTEXT.md fait $N lignes : ne le lis pas en entier (coût en jetons à chaque agent)."
  echo "Sections (ligne:titre) :"; echo "$TOC"
  echo "Relis UNIQUEMENT la ou les sections utiles à ta tâche : Read avec offset=<ligne du titre> et limit=<lignes jusqu'au titre suivant> (≤ $MAX)."; } >&2
exit 2
