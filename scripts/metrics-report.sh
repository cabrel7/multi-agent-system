#!/bin/bash
# metrics-report.sh [fichier] — totaux par agent de .claude/metrics.tsv (mesure avant/après du pipeline).
M="${1:-${CLAUDE_PROJECT_DIR:-$PWD}/.claude/metrics.tsv}"
[ -f "$M" ] || { echo "pas de mesures : $M (elles s'écrivent à chaque fin d'agent et de session)"; exit 0; }
awk -F'\t' 'NR>1 { n[$3]++; d[$3]+=$5; i[$3]+=$6; o[$3]+=$7; r[$3]+=$8; w[$3]+=$9; c[$3]+=$10 }
  END { printf "%-20s %5s %9s %10s %10s %12s %11s %7s\n", "agent", "runs", "durée_s", "input", "output", "cache_lu", "cache_écrit", "appels"
        for (a in n) printf "%-20s %5d %9d %10d %10d %12d %11d %7d\n", a, n[a], d[a], i[a], o[a], r[a], w[a], c[a] }' "$M"
