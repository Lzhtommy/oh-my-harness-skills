#!/bin/bash
set -e

# ============================================================
# Trace Recorder
# Records execution traces to harness/trace/runs/ and failures/
# Usage: record-trace.sh --root /path --plan-id abc --step-id step-001 --status passed --duration 5000 [--validation-json '...']
# ============================================================

ROOT="."
PLAN_ID=""
STEP_ID=""
STATUS=""
DURATION=0
VALIDATION_JSON="null"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --root)            ROOT="$2";            shift 2 ;;
    --plan-id)         PLAN_ID="$2";         shift 2 ;;
    --step-id)         STEP_ID="$2";         shift 2 ;;
    --status)          STATUS="$2";          shift 2 ;;
    --duration)        DURATION="$2";        shift 2 ;;
    --validation-json) VALIDATION_JSON="$2"; shift 2 ;;
    *) echo "Unknown arg: $1"; exit 1 ;;
  esac
done

if [ -z "$PLAN_ID" ] || [ -z "$STEP_ID" ] || [ -z "$STATUS" ]; then
  echo "ERROR: --plan-id, --step-id, and --status are required"
  exit 1
fi

ROOT="$(cd "$ROOT" && pwd)"
NOW=$(date -u +"%Y-%m-%dT%H:%M:%S.000Z")

# Generate IDs
RUN_ID="run-$(cat /dev/urandom | LC_ALL=C tr -dc 'a-f0-9' | head -c 8)"

# Ensure directories exist
mkdir -p "$ROOT/harness/trace/runs"
mkdir -p "$ROOT/harness/trace/failures"

# Build trace record
SUCCESS="true"
[ "$STATUS" = "failed" ] && SUCCESS="false"

cat > "$ROOT/harness/trace/runs/$RUN_ID.json" << EOF
{
  "runId": "$RUN_ID",
  "planId": "$PLAN_ID",
  "startedAt": "$NOW",
  "completedAt": "$NOW",
  "steps": [
    {
      "stepId": "$STEP_ID",
      "status": "$STATUS",
      "duration": $DURATION,
      "validationResults": $VALIDATION_JSON
    }
  ],
  "success": $SUCCESS
}
EOF

# If failed, also write failure record
if [ "$STATUS" = "failed" ]; then
  FAILURE_ID="failure-$(cat /dev/urandom | LC_ALL=C tr -dc 'a-f0-9' | head -c 8)"

  cat > "$ROOT/harness/trace/failures/$FAILURE_ID.json" << EOF
{
  "failureId": "$FAILURE_ID",
  "runId": "$RUN_ID",
  "planId": "$PLAN_ID",
  "failedAt": "$NOW",
  "failedSteps": [
    {
      "stepId": "$STEP_ID",
      "duration": $DURATION,
      "validationResults": $VALIDATION_JSON
    }
  ],
  "rootCause": "Analysis pending"
}
EOF
fi

# Output the run ID
echo "$RUN_ID"
