#!/bin/bash
# ============================================================
# Harness Maturity Scorer
# Scores each of the 5 harness subsystems (1-5)
# Usage: score-maturity.sh [TARGET_DIR]
# ============================================================

TARGET="${1:-.}"

if [ ! -d "$TARGET" ]; then
  echo "ERROR: Directory not found: $TARGET"
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"

echo "=== Harness Maturity Scorecard ==="
echo "Project: $TARGET"
echo ""

# --- Helper: check file exists ---
has_file() { [ -f "$TARGET/$1" ]; }
has_dir()  { [ -d "$TARGET/$1" ]; }

# --- Helper: check file contains pattern ---
has_pattern() {
  local file="$1"
  local pattern="$2"
  grep -qi "$pattern" "$TARGET/$file" 2>/dev/null
}

# --- Helper: count lines ---
line_count() {
  wc -l < "$TARGET/$1" 2>/dev/null | tr -d ' '
}

# ============================================================
# Subsystem 1: Instructions
# ============================================================
INSTRUCTIONS_SCORE=1

# Level 2: AGENTS.md or CLAUDE.md exists
if has_file "AGENTS.md" || has_file "CLAUDE.md"; then
  INSTRUCTIONS_SCORE=2
  INSTRUCTIONS_NOTE="Agent guide exists"

  # Level 3: has meaningful content (>30 lines) + docs/ directory
  AGENT_FILE="AGENTS.md"
  has_file "CLAUDE.md" && AGENT_FILE="CLAUDE.md"
  AGENT_LINES=$(line_count "$AGENT_FILE")

  if [ "$AGENT_LINES" -gt 30 ] && has_dir "docs"; then
    INSTRUCTIONS_SCORE=3
    INSTRUCTIONS_NOTE="Agent guide + docs/ present"

    # Level 4: has startup workflow + architecture doc + development guide
    if has_pattern "$AGENT_FILE" "startup workflow\|startup procedure\|before writing code" && \
       has_file "docs/ARCHITECTURE.md" && has_file "docs/DEVELOPMENT.md"; then
      INSTRUCTIONS_SCORE=4
      INSTRUCTIONS_NOTE="Full docs hierarchy with startup workflow"

      # Level 5: also has product sense + design docs
      if has_file "docs/PRODUCT_SENSE.md" && has_dir "docs/design-docs"; then
        INSTRUCTIONS_SCORE=5
        INSTRUCTIONS_NOTE="Comprehensive docs with product sense + design docs"
      fi
    fi
  fi
else
  INSTRUCTIONS_NOTE="No AGENTS.md or CLAUDE.md found"
fi

# ============================================================
# Subsystem 2: State
# ============================================================
STATE_SCORE=1

# Level 2: exec-plans directory exists OR memory scenarios dir exists
if has_dir "docs/exec-plans" || has_dir "harness/memory/scenarios"; then
  STATE_SCORE=2
  STATE_NOTE="Some state infrastructure found"

  # Level 3: both exec-plans (active + completed) structure exists
  if has_dir "docs/exec-plans/active" && has_dir "docs/exec-plans/completed"; then
    STATE_SCORE=3
    STATE_NOTE="Exec-plans directory structure present"

    # Level 4: + memory infrastructure for session continuity
    if has_dir "harness/memory/scenarios"; then
      STATE_SCORE=4
      STATE_NOTE="Full state management: exec-plans + session memory"

      # Level 5: active exec-plans OR existing session memories indicate active use
      local has_active_plans=false
      local has_session_memory=false
      [ -d "$TARGET/docs/exec-plans/active" ] && [ "$(ls -A "$TARGET/docs/exec-plans/active" 2>/dev/null | head -1)" ] && has_active_plans=true
      [ -d "$TARGET/harness/memory/scenarios" ] && [ "$(ls -A "$TARGET/harness/memory/scenarios" 2>/dev/null | head -1)" ] && has_session_memory=true
      if [ "$has_active_plans" = "true" ] || [ "$has_session_memory" = "true" ]; then
        STATE_SCORE=5
        STATE_NOTE="Active state tracking with live plans or session memory"
      fi
    fi
  fi
else
  STATE_NOTE="No exec-plans or session memory found"
fi

# ============================================================
# Subsystem 3: Verification
# ============================================================
VERIFICATION_SCORE=1

# Level 2: any verification script exists
if has_file "scripts/validate.sh" || has_file "scripts/validate.py" || has_file "Makefile"; then
  VERIFICATION_SCORE=2
  VERIFICATION_NOTE="Basic verification exists"

  # Level 3: validate.sh supports --init (absorbs former init.sh role)
  if has_file "scripts/validate.sh" && grep -q "\-\-init" "$TARGET/scripts/validate.sh" 2>/dev/null; then
    VERIFICATION_SCORE=3
    VERIFICATION_NOTE="Validate pipeline with --init support"

    # Level 4: + lint-deps script
    if has_file "scripts/lint-deps.sh" || has_file "scripts/lint-deps.ts" || has_file "scripts/lint-deps.py"; then
      VERIFICATION_SCORE=4
      VERIFICATION_NOTE="Full pipeline with layer dependency checking"

      # Level 5: + lint-quality + verify/e2e
      if (has_file "scripts/lint-quality.sh" || has_file "scripts/lint-quality.ts") && \
         has_dir "scripts/verify"; then
        VERIFICATION_SCORE=5
        VERIFICATION_NOTE="Comprehensive: build + lint-deps + lint-quality + test + verify"
      fi
    fi
  fi
else
  VERIFICATION_NOTE="No verification scripts found"
fi

# ============================================================
# Subsystem 4: Scope
# ============================================================
SCOPE_SCORE=1

AGENT_FILE="AGENTS.md"
has_file "CLAUDE.md" && AGENT_FILE="CLAUDE.md"

# Level 2: any scope-related content in agent guide
if has_pattern "$AGENT_FILE" "one feature\|one task\|scope\|definition of done"; then
  SCOPE_SCORE=2
  SCOPE_NOTE="Some scope guidance present"

  # Level 3: explicit one-feature rule + definition of done
  if has_pattern "$AGENT_FILE" "one feature at a time\|pick exactly one" && \
     has_pattern "$AGENT_FILE" "definition of done"; then
    SCOPE_SCORE=3
    SCOPE_NOTE="One-feature policy + definition of done"

    # Level 4: + active exec-plans have validation gates (structured task management)
    if [ -d "$TARGET/docs/exec-plans/active" ] && grep -rq "Validation Gates" "$TARGET/docs/exec-plans/" 2>/dev/null; then
      SCOPE_SCORE=4
      SCOPE_NOTE="Full scope management: plans with validation gates"

      # Level 5: + working rules + escalation
      if has_pattern "$AGENT_FILE" "working rules" && has_pattern "$AGENT_FILE" "escalation"; then
        SCOPE_SCORE=5
        SCOPE_NOTE="Comprehensive scope: rules + dependencies + escalation"
      fi
    fi
  fi
else
  SCOPE_NOTE="No scope constraints found"
fi

# ============================================================
# Subsystem 5: Lifecycle
# ============================================================
LIFECYCLE_SCORE=1

# Level 2: validate.sh exists (absorbs former init.sh role)
if has_file "scripts/validate.sh"; then
  LIFECYCLE_SCORE=2
  LIFECYCLE_NOTE="Validation script exists"

  # Level 3: + harness/ directory
  if has_dir "harness"; then
    LIFECYCLE_SCORE=3
    LIFECYCLE_NOTE="validate.sh + harness/ directory present"

    # Level 4: + tasks/ + trace/ subdirectories
    if has_dir "harness/tasks" && has_dir "harness/trace"; then
      LIFECYCLE_SCORE=4
      LIFECYCLE_NOTE="Full lifecycle: tasks + trace directories"

      # Level 5: + memory/ + checkpoints/ + compiled/
      if has_dir "harness/memory" && has_dir "harness/tasks/checkpoints" && has_dir "harness/memory/compiled"; then
        LIFECYCLE_SCORE=5
        LIFECYCLE_NOTE="Complete lifecycle: memory persistence + pattern compilation"
      fi
    fi
  fi
else
  LIFECYCLE_NOTE="No validate.sh found"
fi

# ============================================================
# Results
# ============================================================
echo "Instructions:  $INSTRUCTIONS_SCORE/5  ($INSTRUCTIONS_NOTE)"
echo "State:         $STATE_SCORE/5  ($STATE_NOTE)"
echo "Verification:  $VERIFICATION_SCORE/5  ($VERIFICATION_NOTE)"
echo "Scope:         $SCOPE_SCORE/5  ($SCOPE_NOTE)"
echo "Lifecycle:     $LIFECYCLE_SCORE/5  ($LIFECYCLE_NOTE)"
echo ""

# Calculate overall
TOTAL=$((INSTRUCTIONS_SCORE + STATE_SCORE + VERIFICATION_SCORE + SCOPE_SCORE + LIFECYCLE_SCORE))
# Integer division workaround: multiply by 10 for one decimal
AVG_X10=$((TOTAL * 10 / 5))
AVG_INT=$((AVG_X10 / 10))
AVG_DEC=$((AVG_X10 % 10))

echo "Overall:       $AVG_INT.$AVG_DEC/5"

# Determine level
if [ "$AVG_X10" -lt 20 ]; then
  echo "Level:         1 — No effective harness"
elif [ "$AVG_X10" -lt 30 ]; then
  echo "Level:         2 — Basic harness"
elif [ "$AVG_X10" -lt 40 ]; then
  echo "Level:         3 — Structured harness"
else
  echo "Level:         4 — Production harness"
fi

# Find bottleneck
MIN_SCORE=$INSTRUCTIONS_SCORE
BOTTLENECK="Instructions"

for sub in "State:$STATE_SCORE" "Verification:$VERIFICATION_SCORE" "Scope:$SCOPE_SCORE" "Lifecycle:$LIFECYCLE_SCORE"; do
  name="${sub%%:*}"
  score="${sub#*:}"
  if [ "$score" -lt "$MIN_SCORE" ]; then
    MIN_SCORE=$score
    BOTTLENECK=$name
  fi
done

echo "Bottleneck:    $BOTTLENECK ($MIN_SCORE/5)"
