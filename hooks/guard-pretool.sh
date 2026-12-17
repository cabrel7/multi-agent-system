#!/bin/bash
# PreToolUse (Write|Edit) — bloque une écriture qui violerait un invariant
# AVANT qu'elle touche le disque. Règles : $CLAUDE_PROJECT_DIR/.claude/guard-rules.tsv
# Format TSV : GLOBS_INCLUS <TAB> GLOBS_EXCLUS(- si aucun) <TAB> REGEX <TAB> MESSAGE
# exit 2 = blocage (le message stderr revient à l'agent qui doit corriger).
INPUT=$(cat)
FILE=$(printf '%s' "$INPUT" | jq -r '.tool_input.file_path // empty')
[ -z "$FILE" ] && exit 0
# Tests verrouillés par tdd.sh (spécification RED validée) : ni le test ni le verrou ne s'écrivent à la main.
PD="${CLAUDE_PROJECT_DIR:-$PWD}"; REL="${FILE#"$PD"/}"
case "$REL" in .claude/state/tdd-lock) echo "BLOQUÉ — .claude/state/tdd-lock est géré par tdd.sh (red / done / unlock), jamais à la main." >&2; exit 2 ;; esac
if [ -f "$PD/.claude/state/tdd-lock" ] && cut -f2 "$PD/.claude/state/tdd-lock" | grep -qxF -- "$REL"; then
  echo "BLOQUÉ — $REL est un test VERROUILLÉ (spécification RED validée). Fais-le passer en corrigeant le CODE. Si la spécification doit vraiment changer, arrête-toi et demande le déverrouillage humain : bash .claude/scripts/tdd.sh unlock $REL" >&2
  exit 2
fi
CONTENT=$(printf '%s' "$INPUT" | jq -r '.tool_input.content // .tool_input.new_string // empty')
[ -z "$CONTENT" ] && exit 0
RULES="$PD/.claude/guard-rules.tsv"
[ -f "$RULES" ] || exit 0
TMP=$(mktemp); printf '%s' "$CONTENT" > "$TMP"
VIOL=""
while IFS=$'\t' read -r globs excludes regex msg; do
  case "$globs" in ''|'#'*) continue ;; esac
  [ -z "$regex" ] && continue
  matched=0; IFS=',' read -ra GL <<< "$globs"
  for g in "${GL[@]}"; do g=$(echo "$g" | xargs); case "$FILE" in $g) matched=1; break ;; esac; done
  [ "$matched" -eq 0 ] && continue
  if [ -n "$excludes" ] && [ "$excludes" != "-" ]; then
    skip=0; IFS=',' read -ra EX <<< "$excludes"
    for e in "${EX[@]}"; do e=$(echo "$e" | xargs); case "$FILE" in $e) skip=1; break ;; esac; done
    [ "$skip" -eq 1 ] && continue
  fi
  if grep -nE "$regex" "$TMP" >/dev/null 2>&1; then
    L=$(grep -nE "$regex" "$TMP" | cut -d: -f1 | paste -sd, -)
    VIOL="${VIOL}
[${msg}] lignes: ${L}"
  fi
done < "$RULES"
rm -f "$TMP"
if [ -n "$VIOL" ]; then
  echo "BLOQUÉ — violations d'invariants dans $FILE. Corrige AVANT d'écrire :$VIOL" >&2
  exit 2
fi
exit 0
