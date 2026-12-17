#!/bin/bash
# SessionStart — injecte PROJECT_STATE.md (orientation ~0 recherche) + le tier du projet (pipeline à appliquer).
# Le tier n'est injecté ici que si le projet n'a pas son propre session-start (kit init-project, qui le fait déjà).
cat >/dev/null 2>&1
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"
CTX=""
if [ ! -f "$DIR/.claude/hooks/session-start.sh" ]; then
  TIER=$(grep -E '^tier_(domaine|codebase):' "$DIR/PROJECT_CONTEXT.md" 2>/dev/null | sed 's/[[:space:]]*#.*//' | paste -sd' ' -)
  [ -n "$TIER" ] && CTX="Tier du projet : ${TIER} (pipeline : voir PROTOCOLE dans ~/.claude/CLAUDE.md)."
fi
if [ -f "$DIR/PROJECT_STATE.md" ]; then
  CTX="${CTX:+$CTX

}État du projet (PROJECT_STATE.md) — source de vérité :
$(head -c 4000 "$DIR/PROJECT_STATE.md")"
fi
[ -n "$CTX" ] || exit 0
jq -cn --arg c "$CTX" '{hookSpecificOutput:{hookEventName:"SessionStart",additionalContext:$c}}'
exit 0
