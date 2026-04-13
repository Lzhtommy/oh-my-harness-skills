#!/bin/bash
set -e

# ============================================================
# Pre-Action Validator
# Checks layer boundaries and safety before execution
# Usage: pre-validate.sh --action "create file src/handlers/auth.ts" --imports "src/core/types.ts" --root /path
# ============================================================

ACTION=""
IMPORTS=""
ROOT="."

while [[ $# -gt 0 ]]; do
  case "$1" in
    --action)  ACTION="$2";  shift 2 ;;
    --imports) IMPORTS="$2";  shift 2 ;;
    --root)    ROOT="$2";    shift 2 ;;
    *) echo "Unknown arg: $1"; exit 1 ;;
  esac
done

if [ -z "$ACTION" ]; then
  echo '{"allowed":false,"warnings":[],"blocked":["No action specified"]}'
  exit 1
fi

ROOT="$(cd "$ROOT" && pwd)"
WARNINGS=()
BLOCKED=()

# --- Parse layer definitions from ARCHITECTURE.md ---
declare -A LAYER_MAP  # dir_pattern -> level

if [ -f "$ROOT/docs/ARCHITECTURE.md" ]; then
  while IFS='|' read -r _ level _ patterns _; do
    level=$(echo "$level" | tr -d ' ')
    patterns=$(echo "$patterns" | tr -d ' \`')
    # Only process lines where level is a number
    if [[ "$level" =~ ^[0-4]$ ]] && [ -n "$patterns" ]; then
      IFS=',' read -ra PATTERN_ARR <<< "$patterns"
      for pat in "${PATTERN_ARR[@]}"; do
        pat=$(echo "$pat" | tr -d ' ')
        [ -n "$pat" ] && LAYER_MAP["$pat"]="$level"
      done
    fi
  done < "$ROOT/docs/ARCHITECTURE.md"
fi

# --- Resolve path to layer ---
get_layer() {
  local path="$1"
  for pattern in "${!LAYER_MAP[@]}"; do
    local clean="${pattern%/\*}"
    clean="${clean%\*}"
    if [[ "$path" == "$clean"* ]]; then
      echo "${LAYER_MAP[$pattern]}"
      return
    fi
  done
  echo "-1"
}

# --- Parse action ---
ACTION_TYPE=""
TARGET_PATH=""
COMMAND=""

if [[ "$ACTION" =~ ^(create|modify|delete)[[:space:]]file[[:space:]](.+) ]]; then
  ACTION_TYPE="${BASH_REMATCH[1]}"
  TARGET_PATH="${BASH_REMATCH[2]}"
elif [[ "$ACTION" =~ ^run[[:space:]]command[[:space:]](.+) ]]; then
  ACTION_TYPE="command"
  COMMAND="${BASH_REMATCH[1]}"
else
  ACTION_TYPE="unknown"
  TARGET_PATH="$ACTION"
fi

# --- Check 1: Layer boundary violations ---
if [ -n "$TARGET_PATH" ] && [ -n "$IMPORTS" ] && [ ${#LAYER_MAP[@]} -gt 0 ]; then
  TARGET_LAYER=$(get_layer "$TARGET_PATH")
  if [ "$TARGET_LAYER" != "-1" ]; then
    IFS=',' read -ra IMPORT_ARR <<< "$IMPORTS"
    for imp in "${IMPORT_ARR[@]}"; do
      imp=$(echo "$imp" | tr -d ' ')
      IMP_LAYER=$(get_layer "$imp")
      if [ "$IMP_LAYER" != "-1" ] && [ "$IMP_LAYER" -gt "$TARGET_LAYER" ]; then
        BLOCKED+=("Layer violation: $TARGET_PATH (L$TARGET_LAYER) imports $imp (L$IMP_LAYER)")
      fi
    done
  fi
fi

# --- Check 2: Protected file deletion ---
if [ "$ACTION_TYPE" = "delete" ] && [ -n "$TARGET_PATH" ]; then
  PROTECTED_PATHS=("AGENTS.md" "CLAUDE.md" "docs/ARCHITECTURE.md" "docs/DEVELOPMENT.md" "scripts/validate" "scripts/lint-deps")
  for pp in "${PROTECTED_PATHS[@]}"; do
    if [[ "$TARGET_PATH" == "$pp"* ]]; then
      BLOCKED+=("Cannot delete protected harness file: $TARGET_PATH")
    fi
  done
fi

# --- Check 3: Destructive commands ---
if [ "$ACTION_TYPE" = "command" ] && [ -n "$COMMAND" ]; then
  [[ "$COMMAND" =~ rm[[:space:]]+-rf ]] && WARNINGS+=("Destructive command: rm -rf detected")
  [[ "$COMMAND" =~ git[[:space:]]+reset[[:space:]]+--hard ]] && WARNINGS+=("Destructive command: git reset --hard")
  [[ "$COMMAND" =~ git[[:space:]]+push[[:space:]]+--force ]] && WARNINGS+=("Destructive command: git push --force")
  [[ "$COMMAND" =~ drop[[:space:]]+table ]] && BLOCKED+=("Destructive SQL: DROP TABLE")
  [[ "$COMMAND" =~ delete[[:space:]]+from ]] && WARNINGS+=("Potentially destructive SQL: DELETE FROM")
fi

# --- Check 4: Sensitive files ---
if [ -n "$TARGET_PATH" ]; then
  [[ "$TARGET_PATH" =~ \.env ]] && WARNINGS+=("Modifying sensitive file: $TARGET_PATH")
  [[ "$TARGET_PATH" =~ credential ]] && WARNINGS+=("Modifying sensitive file: $TARGET_PATH")
  [[ "$TARGET_PATH" =~ secret ]] && WARNINGS+=("Modifying sensitive file: $TARGET_PATH")
  [[ "$TARGET_PATH" =~ \.key$ ]] && WARNINGS+=("Modifying sensitive file: $TARGET_PATH")
  [[ "$TARGET_PATH" =~ \.pem$ ]] && WARNINGS+=("Modifying sensitive file: $TARGET_PATH")
fi

# --- Output JSON ---
WARN_JSON="["
for i in "${!WARNINGS[@]}"; do
  [ "$i" -gt 0 ] && WARN_JSON+=","
  WARN_JSON+="\"${WARNINGS[$i]}\""
done
WARN_JSON+="]"

BLOCK_JSON="["
for i in "${!BLOCKED[@]}"; do
  [ "$i" -gt 0 ] && BLOCK_JSON+=","
  BLOCK_JSON+="\"${BLOCKED[$i]}\""
done
BLOCK_JSON+="]"

ALLOWED="true"
[ ${#BLOCKED[@]} -gt 0 ] && ALLOWED="false"

echo "{\"allowed\":$ALLOWED,\"warnings\":$WARN_JSON,\"blocked\":$BLOCK_JSON}"

[ ${#BLOCKED[@]} -gt 0 ] && exit 1
exit 0
