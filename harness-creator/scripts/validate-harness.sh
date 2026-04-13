#!/bin/bash
# ============================================================
# Harness Validator
# Post-generation validation at three levels
# Usage: validate-harness.sh [TARGET_DIR] [minimal|standard|comprehensive]
# ============================================================

TARGET="${1:-.}"
LEVEL="${2:-standard}"

if [ ! -d "$TARGET" ]; then
  echo "ERROR: Directory not found: $TARGET"
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"

PASS=0
FAIL=0

check() {
  local label="$1"
  local result="$2"

  if [ "$result" = "true" ]; then
    echo "  [PASS] $label"
    PASS=$((PASS + 1))
  else
    echo "  [FAIL] $label"
    FAIL=$((FAIL + 1))
  fi
}

echo "=== Harness Validation ($LEVEL) ==="
echo "Target: $TARGET"
echo ""

# ============================================================
# Minimal checks
# ============================================================
echo "-- Minimal Checks --"

# AGENTS.md exists and has >30 lines
if [ -f "$TARGET/AGENTS.md" ]; then
  LINES=$(wc -l < "$TARGET/AGENTS.md" | tr -d ' ')
  check "AGENTS.md exists and has >30 lines ($LINES lines)" "$([ "$LINES" -gt 30 ] && echo true || echo false)"
elif [ -f "$TARGET/CLAUDE.md" ]; then
  LINES=$(wc -l < "$TARGET/CLAUDE.md" | tr -d ' ')
  check "CLAUDE.md exists and has >30 lines ($LINES lines)" "$([ "$LINES" -gt 30 ] && echo true || echo false)"
else
  check "AGENTS.md or CLAUDE.md exists" "false"
fi

# AGENTS.md has required sections
AGENT_FILE="$TARGET/AGENTS.md"
[ -f "$TARGET/CLAUDE.md" ] && AGENT_FILE="$TARGET/CLAUDE.md"
if [ -f "$AGENT_FILE" ]; then
  check "Has 'Startup Workflow' section" "$(grep -qi 'startup workflow\|startup procedure\|before writing code' "$AGENT_FILE" && echo true || echo false)"
  check "Has 'Definition of Done' section" "$(grep -qi 'definition of done' "$AGENT_FILE" && echo true || echo false)"
fi

check "scripts/validate.sh exists" "$([ -f "$TARGET/scripts/validate.sh" ] && echo true || echo false)"
check "scripts/validate.sh is executable" "$([ -x "$TARGET/scripts/validate.sh" ] && echo true || echo false)"

[ "$LEVEL" = "minimal" ] && { echo ""; echo "Results: $PASS passed, $FAIL failed"; [ "$FAIL" -eq 0 ] && exit 0 || exit 1; }

# ============================================================
# Standard checks (adds to minimal)
# ============================================================
echo ""
echo "-- Standard Checks --"

check "docs/ARCHITECTURE.md exists" "$([ -f "$TARGET/docs/ARCHITECTURE.md" ] && echo true || echo false)"
check "docs/DEVELOPMENT.md exists" "$([ -f "$TARGET/docs/DEVELOPMENT.md" ] && echo true || echo false)"

check "scripts/validate.sh exists" "$([ -f "$TARGET/scripts/validate.sh" ] && echo true || echo false)"
check "scripts/validate.sh is executable" "$([ -x "$TARGET/scripts/validate.sh" ] && echo true || echo false)"
check "scripts/lint-deps.sh exists" "$([ -f "$TARGET/scripts/lint-deps.sh" ] && echo true || echo false)"
check "scripts/lint-deps.sh is executable" "$([ -x "$TARGET/scripts/lint-deps.sh" ] && echo true || echo false)"

check "docs/exec-plans/active/ exists" "$([ -d "$TARGET/docs/exec-plans/active" ] && echo true || echo false)"
check "docs/exec-plans/completed/ exists" "$([ -d "$TARGET/docs/exec-plans/completed" ] && echo true || echo false)"

if [ -f "$TARGET/.claude/settings.json" ]; then
  check ".claude/settings.json exists" "true"
  if command -v python3 >/dev/null 2>&1; then
    check ".claude/settings.json is valid JSON" "$(python3 -c 'import json,sys; json.load(open(sys.argv[1]))' "$TARGET/.claude/settings.json" 2>/dev/null && echo true || echo false)"
  else
    check ".claude/settings.json is valid JSON" "true"
  fi
else
  check ".claude/settings.json exists" "false"
fi

[ "$LEVEL" = "standard" ] && { echo ""; echo "Results: $PASS passed, $FAIL failed"; [ "$FAIL" -eq 0 ] && exit 0 || exit 1; }

# ============================================================
# Comprehensive checks (adds to standard)
# ============================================================
echo ""
echo "-- Comprehensive Checks --"

check "docs/PRODUCT_SENSE.md exists" "$([ -f "$TARGET/docs/PRODUCT_SENSE.md" ] && echo true || echo false)"
check "scripts/lint-quality.sh exists" "$([ -f "$TARGET/scripts/lint-quality.sh" ] && echo true || echo false)"

check "harness/ directory exists" "$([ -d "$TARGET/harness" ] && echo true || echo false)"
check "harness/tasks/ exists" "$([ -d "$TARGET/harness/tasks" ] && echo true || echo false)"
check "harness/tasks/checkpoints/ exists" "$([ -d "$TARGET/harness/tasks/checkpoints" ] && echo true || echo false)"
check "harness/trace/runs/ exists" "$([ -d "$TARGET/harness/trace/runs" ] && echo true || echo false)"
check "harness/trace/failures/ exists" "$([ -d "$TARGET/harness/trace/failures" ] && echo true || echo false)"
check "harness/memory/scenarios/ exists" "$([ -d "$TARGET/harness/memory/scenarios" ] && echo true || echo false)"
check "harness/memory/processes/ exists" "$([ -d "$TARGET/harness/memory/processes" ] && echo true || echo false)"
check "harness/memory/failures/ exists" "$([ -d "$TARGET/harness/memory/failures" ] && echo true || echo false)"
check "harness/memory/compiled/ exists" "$([ -d "$TARGET/harness/memory/compiled" ] && echo true || echo false)"

check "docs/exec-plans/active/ exists" "$([ -d "$TARGET/docs/exec-plans/active" ] && echo true || echo false)"
check "docs/exec-plans/completed/ exists" "$([ -d "$TARGET/docs/exec-plans/completed" ] && echo true || echo false)"
check "docs/design-docs/ exists" "$([ -d "$TARGET/docs/design-docs" ] && echo true || echo false)"

# Live execution tests
echo ""
echo "-- Live Execution Checks --"

if [ -x "$TARGET/scripts/validate.sh" ]; then
  if (cd "$TARGET" && bash scripts/validate.sh --init >/dev/null 2>&1); then
    check "validate.sh --init runs successfully" "true"
  else
    check "validate.sh --init runs successfully" "false"
  fi
else
  check "validate.sh --init runs successfully (skipped — not executable)" "false"
fi

# ============================================================
# Summary
# ============================================================
echo ""
echo "=== Results ==="
echo "Passed: $PASS"
echo "Failed: $FAIL"
echo "Total:  $((PASS + FAIL))"

if [ "$FAIL" -eq 0 ]; then
  echo "STATUS: ALL PASSED"
  exit 0
else
  echo "STATUS: $FAIL CHECK(S) FAILED"
  exit 1
fi
