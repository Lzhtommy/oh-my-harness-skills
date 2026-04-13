#!/bin/bash
set -e

# ============================================================
# Validation Pipeline Runner
# Runs: build -> lint-deps -> lint-quality -> test -> verify
# Usage: run-validation.sh --root /path [--gate build|lint-deps|lint-quality|test|verify]
#
# Config-first pattern:
#   If harness.config.json exists in ROOT, commands are read
#   from it. Otherwise, falls back to auto-detection via
#   lockfiles/manifests (backward compat).
# ============================================================

ROOT="."
SINGLE_GATE=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) ROOT="$2"; shift 2 ;;
    --gate) SINGLE_GATE="$2"; shift 2 ;;
    *) echo "Unknown arg: $1"; exit 1 ;;
  esac
done

ROOT="$(cd "$ROOT" && pwd)"

# --- Config reader helpers ---
CONFIG_FILE="$ROOT/harness.config.json"

# Read a scalar value from harness.config.json
# Usage: value=$(read_config "commands.build" "default-value")
read_config() {
  local path="$1"
  local default="$2"
  if [ ! -f "$CONFIG_FILE" ]; then
    echo "$default"
    return
  fi
  local result
  result=$(CONFIG_FILE="$CONFIG_FILE" python3 - "$path" << 'PY' 2>/dev/null
import json, os, sys
try:
    with open(os.environ["CONFIG_FILE"]) as f: d = json.load(f)
    v = d
    for p in sys.argv[1].split('.'):
        v = v.get(p) if isinstance(v, dict) else None
        if v is None: break
    if v is not None: print(v)
except Exception: pass
PY
)
  if [ -z "$result" ]; then echo "$default"; else echo "$result"; fi
}

# Read an array value, return space-separated
# Usage: items=$(read_config_array "sourceFiles.extensions" "ts py go rs")
read_config_array() {
  local path="$1"
  local default="$2"
  if [ ! -f "$CONFIG_FILE" ]; then
    echo "$default"
    return
  fi
  local result
  result=$(CONFIG_FILE="$CONFIG_FILE" python3 - "$path" << 'PY' 2>/dev/null
import json, os, sys
try:
    with open(os.environ["CONFIG_FILE"]) as f: d = json.load(f)
    v = d
    for p in sys.argv[1].split('.'):
        v = v.get(p) if isinstance(v, dict) else None
        if v is None: break
    if isinstance(v, list): print(' '.join(str(x) for x in v))
except Exception: pass
PY
)
  if [ -z "$result" ]; then echo "$default"; else echo "$result"; fi
}

# --- Language and command resolution ---
if [ -f "$CONFIG_FILE" ]; then
  # Config-driven path
  LANG=$(read_config "language" "unknown")
  PM=$(read_config "packageManager" "npm")
  BUILD_CMD=$(read_config "commands.build" "echo 'No build configured'")
  TEST_CMD=$(read_config "commands.test" "echo 'No test configured'")
  VERIFY_CMD=$(read_config "commands.verify" "echo 'No verify configured'")
else
  # Fallback: auto-detect via lockfiles (existing logic)
  LANG="unknown"
  PM="npm"

  [ -f "$ROOT/package.json" ] && LANG="typescript"
  ([ -f "$ROOT/pyproject.toml" ] || [ -f "$ROOT/requirements.txt" ]) && LANG="python"
  [ -f "$ROOT/go.mod" ] && LANG="go"
  [ -f "$ROOT/Cargo.toml" ] && LANG="rust"

  [ -f "$ROOT/pnpm-lock.yaml" ] && PM="pnpm"
  [ -f "$ROOT/bun.lockb" ] && PM="bun"
  [ -f "$ROOT/yarn.lock" ] && PM="yarn"

  # Gate command resolution
  case "$LANG" in
    typescript)
      BUILD_CMD="$PM run build"
      TEST_CMD="$PM test"
      VERIFY_CMD="npx tsx $ROOT/scripts/verify/e2e-check.ts 2>/dev/null || echo 'No verify script'"
      ;;
    python)
      BUILD_CMD="python -m build 2>/dev/null || echo 'No build step'"
      TEST_CMD="pytest"
      VERIFY_CMD="python $ROOT/scripts/verify/e2e_check.py 2>/dev/null || echo 'No verify script'"
      ;;
    go)
      BUILD_CMD="go build ./..."
      TEST_CMD="go test ./..."
      VERIFY_CMD="echo 'No verify script configured'"
      ;;
    rust)
      BUILD_CMD="cargo build"
      TEST_CMD="cargo test"
      VERIFY_CMD="echo 'No verify script configured'"
      ;;
    *)
      BUILD_CMD="echo 'Unknown language'"
      TEST_CMD="echo 'Unknown language'"
      VERIFY_CMD="echo 'No verify'"
      ;;
  esac
fi

# Lint commands are always shell scripts, not language-specific
LINT_DEPS_CMD="bash $ROOT/scripts/lint-deps.sh $ROOT"
LINT_QUALITY_CMD="bash $ROOT/scripts/lint-quality.sh $ROOT"

# --- Gate definitions: name, command, required ---
GATES=(
  "build|$BUILD_CMD|true"
  "lint-deps|$LINT_DEPS_CMD|true"
  "lint-quality|$LINT_QUALITY_CMD|false"
  "test|$TEST_CMD|true"
  "verify|$VERIFY_CMD|false"
)

RESULTS="["
FIRST=true
ALL_PASSED=true
TOTAL_START=$(($(date +%s) * 1000 + $(date +%N | cut -c1-3 2>/dev/null || echo 0)))

for gate_def in "${GATES[@]}"; do
  IFS='|' read -r gate_type gate_cmd gate_required <<< "$gate_def"

  # Skip if running single gate and this isn't it
  if [ -n "$SINGLE_GATE" ] && [ "$SINGLE_GATE" != "$gate_type" ]; then
    continue
  fi

  GATE_START=$(date +%s)

  # Run gate with timeout
  OUTPUT=""
  PASSED=true
  if OUTPUT=$(cd "$ROOT" && timeout 120 bash -c "$gate_cmd" 2>&1); then
    PASSED=true
  else
    PASSED=false
    ALL_PASSED=false
  fi

  GATE_END=$(date +%s)
  DURATION=$(( (GATE_END - GATE_START) * 1000 ))

  # Truncate output for JSON
  OUTPUT=$(echo "$OUTPUT" | head -50 | sed 's/"/\\"/g' | tr '\n' ' ' | head -c 500)

  [ "$FIRST" = "true" ] && FIRST=false || RESULTS+=","
  RESULTS+="{\"type\":\"$gate_type\",\"passed\":$PASSED,\"duration\":$DURATION,\"required\":$gate_required,\"output\":\"$OUTPUT\"}"

  # Halt on required gate failure
  if [ "$PASSED" = "false" ] && [ "$gate_required" = "true" ]; then
    break
  fi
done

TOTAL_END=$(($(date +%s) * 1000 + $(date +%N | cut -c1-3 2>/dev/null || echo 0)))
TOTAL_DURATION=$((TOTAL_END - TOTAL_START))

RESULTS+="]"

echo "{\"gates\":$RESULTS,\"allPassed\":$ALL_PASSED,\"duration\":$TOTAL_DURATION}"

[ "$ALL_PASSED" = "true" ] && exit 0 || exit 1
