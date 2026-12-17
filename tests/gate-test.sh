#!/bin/bash
# Tests du gate de tests (hooks/subagent-test-gate.sh) : lanceurs simulés, dépôt simple et workspace.
# Usage : bash tests/gate-test.sh [chemin du gate]   — code de sortie ≠ 0 si un cas échoue.
set -u
GATE="${1:-$(cd "$(dirname "$0")/.." && pwd)/hooks/subagent-test-gate.sh}"
T=$(mktemp -d); export HOME="$T/home"; mkdir -p "$HOME"; export TMPDIR="$T/tmp"; mkdir -p "$TMPDIR"
export FAKE_LOG="$T/runner.log"
PASS=0; FAIL=0
ok(){ PASS=$((PASS+1)); echo "  ok  $1"; }
ko(){ FAIL=$((FAIL+1)); echo "  KO  $1"; }
check(){ if eval "$2"; then ok "$1"; else ko "$1 [$2]"; fi; }

mk_runner(){ # $1 = dossier du paquet : faux vitest (journalise ses arguments)
  mkdir -p "$1/node_modules/.bin"
  printf '#!/bin/bash\necho "$PWD :: $*" >> "$FAKE_LOG"\n[ -n "${FAKE_OUT:-}" ] && echo "$FAKE_OUT"\nexit ${FAKE_RC:-0}\n' > "$1/node_modules/.bin/vitest"
  chmod +x "$1/node_modules/.bin/vitest"
  echo '{"name":"x","devDependencies":{"vitest":"1"}}' > "$1/package.json"
}
run_gate(){ # $1 = racine projet · $2 = JSON d'entrée
  : > "$FAKE_LOG"; rm -f "$TMPDIR"/claude-gate-*.sig
  printf '%s' "$2" | CLAUDE_PROJECT_DIR="$1" bash "$GATE" 2>"$T/stderr"
}
STOP='{"hook_event_name":"Stop"}'

echo "dépôt simple"
P="$T/single"; mkdir -p "$P/src"; git -C "$P" init -q 2>/dev/null || { mkdir -p "$P"; git -C "$P" init -q; }
mk_runner "$P"; echo 'export const a = 1' > "$P/src/a.ts"
OUT=$(FAKE_RC=0 run_gate "$P" "$STOP")
check "lance les tests liés au fichier modifié" 'grep -q "related --run.*src/a.ts" "$FAKE_LOG"'
check "tout vert : pas de blocage" '! printf "%s" "$OUT" | grep -q "\"block\""'
OUT=$(FAKE_RC=1 FAKE_OUT="FAIL boom" run_gate "$P" "$STOP")
check "échec : décision block" 'printf "%s" "$OUT" | grep -q "\"decision\":\"block\""'
OUT=$(FAKE_RC=0 FAKE_OUT="      Tests  1 skipped (1)" run_gate "$P" "$STOP")
check "test sauté = échec" 'printf "%s" "$OUT" | grep -q "SAUT"'
# incrémental : même état, deuxième passage = rien ne tourne
run_gate "$P" "$STOP" >/dev/null; : > "$FAKE_LOG"
printf '%s' "$STOP" | CLAUDE_PROJECT_DIR="$P" bash "$GATE" >/dev/null 2>&1
check "incrémental : état inchangé, aucun lancement" '[ ! -s "$FAKE_LOG" ]'

echo "tests verrouillés (tdd)"
mkdir -p "$P/.claude/state"; echo 'it("x")' > "$P/src/a.test.ts"
H=$(sha256sum "$P/src/a.test.ts" | cut -d' ' -f1); printf '%s\t%s\n' "$H" "src/a.test.ts" > "$P/.claude/state/tdd-lock"
OUT=$(run_gate "$P" "$STOP"); check "verrou intact : pas d'alerte" '! printf "%s" "$OUT" | grep -q "VERROUILL"'
echo 'it("modifié")' > "$P/src/a.test.ts"
OUT=$(run_gate "$P" "$STOP"); check "test verrouillé modifié : bloqué" 'printf "%s" "$OUT" | grep -q "VERROUILL"'
rm -rf "$P/.claude/state"

echo "zones (agent en parallèle)"
mkdir -p "$P/.claude/state" "$P/api" "$P/web"; echo x > "$P/api/s.ts"; echo y > "$P/web/v.ts"
printf 'backend\tapi/\n' > "$P/.claude/state/zones.tsv"
ATP="$T/agent.jsonl"
printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Write","input":{"file_path":"%s/web/v.ts"}}]}}\n' "$P" > "$ATP"
OUT=$(run_gate "$P" "{\"hook_event_name\":\"SubagentStop\",\"agent_type\":\"backend\",\"agent_transcript_path\":\"$ATP\"}")
check "écriture hors zone : bloquée" 'printf "%s" "$OUT" | grep -q "HORS ZONE"'
printf '{"type":"assistant","message":{"content":[{"type":"tool_use","name":"Write","input":{"file_path":"%s/api/s.ts"}}]}}\n' "$P" > "$ATP"
OUT=$(run_gate "$P" "{\"hook_event_name\":\"SubagentStop\",\"agent_type\":\"backend\",\"agent_transcript_path\":\"$ATP\"}")
check "écriture dans la zone : acceptée" '! printf "%s" "$OUT" | grep -q "HORS ZONE"'
check "agent hors liste (reviewer) ignoré" '[ -z "$(run_gate "$P" "{\"hook_event_name\":\"SubagentStop\",\"agent_type\":\"reviewer\"}")" ]'

echo "workspace (deux dépôts, racine sans .git)"
W="$T/ws"; mkdir -p "$W/front/src" "$W/back/src" "$W/.claude"
git -C "$W/front" init -q; git -C "$W/back" init -q
mk_runner "$W/front"; mk_runner "$W/back"
cat > "$W/.claude/workspace.json" <<J
{"managed-by":"claude-system","repos":[
 {"name":"front","path":"front","stack":["node"],"package_managers":["npm"],"tests":{"php":"","js":"vitest"}},
 {"name":"back","path":"back","stack":["node"],"package_managers":["npm"],"tests":{"php":"","js":"vitest"}}]}
J
echo 'export const f = 1' > "$W/front/src/f.ts"
OUT=$(run_gate "$W" "$STOP")
check "workspace : seul le dépôt modifié est testé" 'grep -q "/front " "$FAKE_LOG" && ! grep -q "/back " "$FAKE_LOG"'
echo 'export const b = 1' > "$W/back/src/b.ts"
OUT=$(FAKE_RC=1 FAKE_OUT="FAIL x" run_gate "$W" "$STOP")
check "workspace : échec d'un dépôt = blocage" 'printf "%s" "$OUT" | grep -q "\"decision\":\"block\""'
rm -rf "$W/front/node_modules" "$W/back/node_modules"
OUT=$(run_gate "$W" "$STOP")
check "workspace : outil manquant signalé (jamais silencieux)" 'printf "%s" "$OUT" | grep -qi "install requis\|non lancés"'

echo "verrou occupé"
LK="$T/busy.lock"; : > "$LK"; mk_runner "$P"; echo 'export const c = 2' >> "$P/src/a.ts"
( flock -x 9; sleep 5 ) 9>"$LK" & sleep 0.5
OUT=$(VITEST_LOCK="$LK" GATE_PENDING="$T/pending.txt" run_gate "$P" "$STOP")
check "verrou pris : pas un échec" '! printf "%s" "$OUT" | grep -q "\"block\""'
check "verrou pris : signalé" 'printf "%s" "$OUT" | grep -qi "verrou\|autre"'
check "verrou pris : fichiers mis en file" '[ -s "$T/pending.txt" ]'
wait

echo "Expo (alignement du SDK)"
E="$T/expo"; mkdir -p "$E"; git -C "$E" init -q; mk_runner "$E"
echo '{"name":"app","dependencies":{"expo":"~58.0.0"},"devDependencies":{"vitest":"1"}}' > "$E/package.json"
printf '#!/bin/bash\necho "expo mal aligné"; exit 1\n' > "$E/node_modules/.bin/expo"; chmod +x "$E/node_modules/.bin/expo"
OUT=$(run_gate "$E" "$STOP"); check "Expo non aligné : bloqué" 'printf "%s" "$OUT" | grep -q "EXPO"'

echo; echo "résultat : $PASS ok, $FAIL ko"; rm -rf "$T"; [ "$FAIL" -eq 0 ]
