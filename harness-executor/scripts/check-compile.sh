#!/bin/bash
set -e

# ============================================================
# Pattern Compilation Checker
# Checks if execution patterns are ready for deterministic scripts
# Usage: check-compile.sh --root /path
# ============================================================

ROOT="."

while [[ $# -gt 0 ]]; do
  case "$1" in
    --root) ROOT="$2"; shift 2 ;;
    *) echo "Unknown arg: $1"; exit 1 ;;
  esac
done

ROOT="$(cd "$ROOT" && pwd)"
MEMORY_DIR="$ROOT/harness/memory/processes"
COMPILED_DIR="$ROOT/harness/memory/compiled"

mkdir -p "$COMPILED_DIR"

if [ ! -d "$MEMORY_DIR" ]; then
  echo "[]"
  exit 0
fi

# Read all process memories and group by sorted tags
declare -A TAG_GROUPS  # sorted_tags -> space-separated list of memory file basenames
declare -A TAG_COUNTS  # sorted_tags -> count

for mem_file in "$MEMORY_DIR"/*.json; do
  [ -f "$mem_file" ] || continue

  # Extract tags array (simple parsing)
  TAGS=$(grep -o '"tags":\s*\[[^]]*\]' "$mem_file" 2>/dev/null | sed 's/"tags":\s*\[//;s/\]//' | tr -d '"' | tr ',' '\n' | sort | tr '\n' ',' | sed 's/,$//')

  if [ -z "$TAGS" ]; then
    continue
  fi

  # Check if this memory indicates success
  if grep -q '"success"\|"passed"\|"All gates passed"' "$mem_file" 2>/dev/null; then
    BASENAME=$(basename "$mem_file")
    TAG_GROUPS["$TAGS"]="${TAG_GROUPS[$TAGS]:-} $BASENAME"
    TAG_COUNTS["$TAGS"]=$(( ${TAG_COUNTS[$TAGS]:-0} + 1 ))
  fi
done

# Check for compilable patterns (3+ successes)
RESULTS="["
FIRST=true
NOW=$(date -u +"%Y-%m-%dT%H:%M:%S.000Z")

for tags in "${!TAG_COUNTS[@]}"; do
  count="${TAG_COUNTS[$tags]}"
  if [ "$count" -ge 3 ]; then
    PATTERN_ID="pattern-$(echo "$tags" | tr ',' '-' | tr -cd 'a-z0-9-' | head -c 32)"

    # Skip if already compiled
    if [ -f "$COMPILED_DIR/$PATTERN_ID.json" ]; then
      continue
    fi

    # Get source memory files
    SOURCES="${TAG_GROUPS[$tags]}"

    # Write compiled pattern metadata
    cat > "$COMPILED_DIR/$PATTERN_ID.json" << EOF
{
  "patternId": "$PATTERN_ID",
  "tags": "[$tags]",
  "consecutiveSuccesses": $count,
  "sourceMemories": "$(echo $SOURCES | tr ' ' ',')",
  "compiledAt": "$NOW"
}
EOF

    # Write skeleton script
    cat > "$COMPILED_DIR/$PATTERN_ID.sh" << 'SCRIPT_EOF'
#!/bin/bash
set -e
# ============================================================
# Compiled Pattern Script
# Auto-generated from 3+ consecutive successful executions
# Tags: PATTERN_TAGS
# ============================================================

echo "Running compiled pattern: PATTERN_ID"
echo "This script was compiled from repeated successful executions."
echo ""
echo "TODO: Fill in the deterministic steps that replace AI inference."
echo "The original steps can be found in the source memory files."

# Step 1: [extracted from memory]
# Step 2: [extracted from memory]
# Step 3: [extracted from memory]
SCRIPT_EOF

    sed -i '' "s/PATTERN_TAGS/$tags/g" "$COMPILED_DIR/$PATTERN_ID.sh" 2>/dev/null || true
    sed -i '' "s/PATTERN_ID/$PATTERN_ID/g" "$COMPILED_DIR/$PATTERN_ID.sh" 2>/dev/null || true
    chmod +x "$COMPILED_DIR/$PATTERN_ID.sh"

    [ "$FIRST" = "true" ] && FIRST=false || RESULTS+=","
    RESULTS+="{\"patternId\":\"$PATTERN_ID\",\"consecutiveSuccesses\":$count,\"compiledAt\":\"$NOW\"}"
  fi
done

RESULTS+="]"
echo "$RESULTS"
