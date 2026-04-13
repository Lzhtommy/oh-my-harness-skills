# Checkpoint & Recovery Reference

Checkpoint architecture and crash recovery protocol.

---

## Checkpoint Storage

All checkpoints are stored at: `harness/tasks/checkpoints/{taskId}.json`

The task ID format is `task-{planId}-{stepId}`, linking each checkpoint to a specific step within a specific plan.

---

## Checkpoint Schema

```json
{
  "id": "task-{planId}-{stepId}",
  "planId": "plan-abc12345",
  "stepId": "step-003",
  "status": "completed|failed|running",
  "checkpoint": {
    "completedSteps": ["step-001", "step-002", "step-003"],
    "lastValidation": "2026-04-13T10:00:00.000Z"
  },
  "startedAt": "2026-04-13T09:30:00.000Z",
  "updatedAt": "2026-04-13T10:00:00.000Z"
}
```

- `id`: Unique checkpoint identifier.
- `planId`: Links to the execution plan in `docs/exec-plans/active/`.
- `stepId`: The step this checkpoint was written after.
- `status`: Current state -- `completed`, `failed`, or `running`.
- `checkpoint.completedSteps`: Cumulative list of all steps finished so far.
- `checkpoint.lastValidation`: Timestamp of the most recent validation run.
- `startedAt`: When this task began.
- `updatedAt`: When this checkpoint was last written.

---

## Writing Checkpoints

Checkpoints are written in **Stage 8** of the execution loop, after every other stage has completed.

Rules:
- Write a checkpoint after each step completes, whether it succeeded or failed.
- Always include the cumulative list of completed steps, not just the current step.
- Always include the timestamp of the last validation run.
- The checkpoint write is the last operation in the stage. If the process crashes before this point, the step is treated as incomplete on recovery.

---

## Recovery Protocol

When a session starts or resumes, run this protocol:

### Step 1: Scan for Incomplete Checkpoints

Scan `harness/tasks/checkpoints/` for entries where `status` is `running` or `failed` (anything other than `completed`).

### Step 2: Process Each Incomplete Task

For each incomplete checkpoint:

1. **Load the plan**: Read `docs/exec-plans/active/plan-{planId}.md`.
2. **Identify progress**: Read `checkpoint.completedSteps` to know which steps finished.
3. **Re-validate**: Run validation on the last completed step to verify the repo state is consistent with what the checkpoint claims.
4. **If validation passes**: Resume execution from the first step not in `completedSteps`.
5. **If validation fails**: Report the state inconsistency to the user. Do not blindly continue -- the repo may have been modified outside the harness.

### Step 3: Handle Orphaned Checkpoints

If a checkpoint references a plan that does not exist in `docs/exec-plans/active/` or `docs/exec-plans/completed/`:
- Mark the checkpoint as orphaned.
- Log a warning with the checkpoint ID and missing plan ID.
- Do not delete it -- it may contain useful context for investigation.

---

## Plan Lifecycle

Plans move through these locations:

| State | Location |
|---|---|
| Active | `docs/exec-plans/active/plan-{id}.md` |
| Completed | `docs/exec-plans/completed/plan-{id}.md` |

- A plan moves from active to completed only after all steps pass validation.
- Plans are never deleted, only archived to the completed directory.
- The move is a rename/move operation, not a copy.

---

## Handling Stale Checkpoints

A checkpoint is stale if its associated plan file does not exist in either `active/` or `completed/`.

- Log stale checkpoints as warnings during the scan phase.
- Do not blindly delete them -- they may contain context about work that was interrupted or manually cleaned up.
- Optionally prompt the user: "Found stale checkpoint {id} with no matching plan. Archive or delete?"

---

## Session Handoff Format

Append to `harness/memory/scenarios/session-{date}.md` before ending a session. This file is **append-only session memory** -- each session adds an entry; previous entries are never modified or deleted.

```markdown
## Session Entry -- {timestamp}

**Plan**: {planId} -- {title}
**Steps completed**: {N}/{total}
**Validation status**: PASSED|FAILED

### Completed Steps
- [x] step-001: description (passed, 1200ms)
- [x] step-002: description (passed, 3400ms)

### Remaining Steps
- [ ] step-003: description

### Decisions & Context
- {why a particular approach was chosen}
- {trade-offs considered}

### Next Session Should
1. Resume from step-003
2. {specific notes about what to watch for}
```

Key rules for session memory:
- **Append-only.** Never edit or remove previous session entries. Each entry is an immutable record.
- **One file per date.** All sessions on the same date append to the same file.
- **Not a running progress log.** Each entry is a self-contained snapshot, not a continuously updated status. The next session reads the latest entry for context without needing to parse the entire history.
- This gives the next session a clear starting point without needing to parse checkpoint files manually.

---

## Trace Records as Audit Trail

Every execution produces an immutable trace record.

| Type | Location | When Written |
|---|---|---|
| Run trace | `harness/trace/runs/{runId}.json` | After every step (Stage 4) |
| Failure trace | `harness/trace/failures/{failureId}.json` | On step failure (Stage 4) |

Rules:
- Traces are immutable. Never modify a written trace file.
- Failure traces include a `rootCause` field, initially set to `"Analysis pending"`.
- The `rootCause` field can be updated after investigation, but the rest of the trace must not change.
- Traces serve as the audit trail for what happened, when, and why. They are essential for failure analysis and pattern compilation.

---

## Quick Reference

```
harness/tasks/checkpoints/          # Checkpoint files
docs/exec-plans/active/             # Active plans
docs/exec-plans/completed/          # Archived plans
harness/trace/runs/                 # Execution traces (immutable)
harness/trace/failures/             # Failure traces (rootCause updatable)
harness/memory/scenarios/session-{date}.md  # Append-only session memory
```
