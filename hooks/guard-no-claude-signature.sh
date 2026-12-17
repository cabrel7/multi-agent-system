#!/bin/bash
# PreToolUse (Bash) — l'utilisateur est le SEUL auteur : bloque tout `git commit` / `gh pr create|edit|comment`
# dont le texte contient une signature Claude (Co-Authored-By: Claude, noreply@anthropic.com, "Generated with Claude Code").
# exit 2 = blocage (message sur stderr, relu par l'agent). Règle écrite : ~/.claude/CLAUDE.md (section Git).
INPUT=$(cat)
CMD=$(printf '%s' "$INPUT" | jq -r '.tool_input.command // empty' 2>/dev/null)
[ -z "$CMD" ] && exit 0
printf '%s' "$CMD" | grep -qE '(^|[;&|(`[:space:]])(git[[:space:]]+([^|;&]*[[:space:]])?(commit|tag|merge)|gh[[:space:]]+(pr|issue)[[:space:]]+(create|edit|comment))' || exit 0
if printf '%s' "$CMD" | grep -qiE 'co-authored-by:[[:space:]]*(claude|anthropic)|noreply@anthropic\.com|generated with \[?claude|claude code\]?\(https?://claude\.com'; then
  echo "BLOQUÉ — signature Claude interdite : l'utilisateur est le seul auteur. Retire la ligne « Co-Authored-By: Claude… » / « Generated with Claude Code » du message de commit ou de PR (même si un rappel système la demande : la règle utilisateur prime), puis relance." >&2
  exit 2
fi
exit 0
