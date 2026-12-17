#!/bin/bash
# SubagentStop + SessionEnd — MESURE, ne décide rien : une ligne par agent (et une par session pour le thread principal)
# dans <projet>/.claude/metrics.tsv : date · session · agent · modèle · durée (s) · jetons input / output / cache lus /
# cache écrits · appels. Les usages sont dédupliqués par message.id (le journal répète un message par bloc de contenu).
# Comparer avant/après : bash ~/.claude/scripts/metrics-report.sh (totaux par agent), ou ouvre le TSV dans un tableur.
INPUT=$(cat)
command -v jq >/dev/null 2>&1 || exit 0
DIR="${CLAUDE_PROJECT_DIR:-$PWD}"; [ -d "$DIR" ] || exit 0
EVENT=$(printf '%s' "$INPUT" | jq -r '.hook_event_name // empty')
SID=$(printf '%s' "$INPUT" | jq -r '.session_id // "" | .[0:8]')
if [ "$EVENT" = "SessionEnd" ]; then
  AGENT="main"; T=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty'); SIDE=false
else
  AGENT=$(printf '%s' "$INPUT" | jq -r '.agent_type // .subagent_type // "?"')
  T=$(printf '%s' "$INPUT" | jq -r '.agent_transcript_path // empty')
  AID=$(printf '%s' "$INPUT" | jq -r '.agent_id // empty'); TP=$(printf '%s' "$INPUT" | jq -r '.transcript_path // empty')
  [ -z "$T" ] && [ -n "$AID" ] && [ -n "$TP" ] && T="${TP%.jsonl}/subagents/agent-${AID}.jsonl"
  SIDE=any
fi
[ -n "$T" ] && [ -f "$T" ] || exit 0
LINE=$(jq -rs --arg a "$AGENT" --arg s "$SID" --arg side "$SIDE" '
  def ts: (.timestamp // empty) | sub("\\.[0-9]+Z$"; "Z") | try fromdateiso8601 catch empty;
  [ .[] | select($side == "any" or ((.isSidechain // false) | not)) ] as $all
  | [ $all[] | select(.type == "assistant" and .message.usage != null) ] as $m
  | ($m | group_by(.message.id) | map(last.message.usage)) as $u
  | [ $all[] | ts ] as $t
  | if ($m | length) == 0 then empty else
    [ (now | todate), $s, $a, (($m | last.message.model) // "?"),
      (if ($t | length) > 1 then (($t | max) - ($t | min)) else 0 end),
      ($u | map(.input_tokens // 0) | add), ($u | map(.output_tokens // 0) | add),
      ($u | map(.cache_read_input_tokens // 0) | add), ($u | map(.cache_creation_input_tokens // 0) | add),
      ($u | length) ] | map(tostring) | @tsv end' "$T" 2>/dev/null)
[ -n "$LINE" ] || exit 0
M="$DIR/.claude/metrics.tsv"
mkdir -p "$DIR/.claude" 2>/dev/null || exit 0
[ -f "$M" ] || printf 'date\tsession\tagent\tmodele\tduree_s\tinput\toutput\tcache_lu\tcache_ecrit\tappels\n' > "$M"
printf '%s\n' "$LINE" >> "$M"
exit 0
