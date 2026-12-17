#!/bin/bash
# PermissionDenied — journalise chaque blocage du MODE AUTO dans ISSUES.log du projet (boucle d'apprentissage).
# Ne change pas la décision : aucune sortie, exit 0. Valeurs ressemblant à des secrets masquées, ligne tronquée.
INPUT=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
printf '%s' "$INPUT" | jq -e 'type == "object"' >/dev/null 2>&1 || exit 0   # entrée illisible : on n'écrit rien
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; [ -d "$DIR" ] || exit 0
# Masquage dans jq (regex insensibles à la casse, portable Linux/macOS) : clé=valeur sensibles, en-têtes
# Authorization (Bearer/Basic), jetons reconnaissables (sk-…, ghp_…, xox…-, AKIA…, JWT), identifiants dans une URL.
read -r -d '' PROG << '__JQ__'
def clean: gsub("[\n\t\r]"; " ")
  | gsub("(?<k>(token|secret|password|passwd|pwd|api[_-]?key|access[_-]?key|authorization|auth)[^=:\\s]*[=:]\\s*(bearer\\s+|basic\\s+|token\\s+)?)[^\\s\"&]+"; "\(.k)***"; "i")
  | gsub("\\b(sk|pk|rk)-[A-Za-z0-9_-]{8,}"; "***")
  | gsub("(ghp|gho|ghs|ghu)_[A-Za-z0-9]{10,}|github_pat_[A-Za-z0-9_]{10,}|xox[abprs]-[A-Za-z0-9-]{10,}|AKIA[0-9A-Z]{16}"; "***")
  | gsub("eyJ[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}\\.[A-Za-z0-9_-]{5,}"; "***")
  | gsub("://[^/\\s:@]+:[^/\\s@]+@"; "://***@");
[ (.tool_name // "?"),
  ((.tool_input.command // .tool_input.file_path // .tool_input.url // (.tool_input | tostring) // "") | clean | .[0:200]),
  ((.reason // "raison non fournie") | clean | .[0:160]) ] | @tsv
__JQ__
LINE=$(printf '%s' "$INPUT" | jq -r "$PROG" 2>/dev/null) || exit 0
[ -n "$LINE" ] || exit 0
IFS=$'\t' read -r TOOL WHAT WHY <<< "$LINE"
printf '[%s] [AUTO-MODE] bloqué:%s — %s — %s\n' "$(date +%F)" "$TOOL" "$WHAT" "$WHY" >> "$DIR/ISSUES.log" 2>/dev/null
exit 0
