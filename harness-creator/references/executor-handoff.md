# Executor Handoff Contract

## File Manifest

The harness-creator produces the following files. The harness-executor depends on all of them.

| Path | Purpose | Required |
|---|---|---|
| AGENTS.md | Top-level navigation and operating instructions | Yes |
| docs/exec-plans/active/*.md | Execution plans as task definitions | Yes |
| scripts/validate.sh --init | Environment setup and health check | Yes |
| scripts/validate.sh | 5-stage validation pipeline | Yes |
| scripts/lint-deps.sh | Layer dependency enforcement | Yes |
| scripts/lint-quality.sh | Code quality checks | No |
| scripts/verify/e2e-check.* | End-to-end verification | No |
| harness/memory/scenarios/session-{date}.md | Per-session append-only memory | Yes |
| docs/ARCHITECTURE.md | Layer rules and structural decisions | Yes |
| harness/ | Directory for traces, memories, checkpoints | Yes (directory) |

## What Executor Expects on Session Start

The executor reads and runs these files in a specific order. Missing or malformed files cause session failure.

1. **AGENTS.md** -- Read first and completely. This is the executor's operating manual. It tells the agent where everything is, what commands to run, and what rules to follow.
2. **docs/exec-plans/active/*.md** -- Scanned to select the next plan. Executor picks the first plan with incomplete steps, or resumes one already in progress.
3. **scripts/validate.sh --init** -- Executed to verify the environment is healthy. If validation fails, the session stops before any work begins.
4. **scripts/validate.sh** -- Executed before claiming any feature is done. All required stages must pass.
5. **harness/memory/scenarios/session-{date}.md** -- Read at session start for context from previous sessions. Appended at session end with a summary of work done.
6. **docs/ARCHITECTURE.md** -- Referenced during implementation for layer rules. The executor uses this for pre-action validation (checking that planned imports do not violate layers before writing code).
7. **harness/ tree** -- The executor writes traces (harness/traces/), memories (harness/memories/), and checkpoints (harness/checkpoints/) during and after each session.

## Executor Session Lifecycle

Every executor session follows this exact sequence:

1. **Read AGENTS.md** completely. Extract project structure, commands, and rules.
2. **Run scripts/validate.sh --init** to verify the environment. If it fails, stop and report the failure.
3. **Scan docs/exec-plans/active/*.md.** Select one plan: the first with incomplete steps, or resume one already in progress.
4. **Read harness/memory/scenarios/session-{date}.md** for context from the last session. Understand what was done, what was attempted, and what problems were encountered.
5. **Implement the feature** within the scope constraints defined in the feature (acceptance criteria, file list, layer boundaries).
6. **Run scripts/validate.sh.** All required gates (build, lint-deps, test) must pass.
7. **Move the completed plan** from `docs/exec-plans/active/` to `docs/exec-plans/completed/`, recording validation output or commit SHA as evidence.
8. **Append to harness/memory/scenarios/session-{date}.md** with a session summary: what was done, decisions made, issues encountered, and time spent.
9. **Commit changes** with a clear commit message referencing the feature.

## Error Recovery

When validate.sh fails, the executor follows this protocol:

1. **Read the error output.** The validation pipeline prints which stage failed, the exact error, and (for lint-deps) a suggested fix.
2. **Identify the failing stage.** Act on the specific failure -- do not re-run unrelated stages.
3. **Fix the specific issue.** Build error: fix the code. Layer violation: move the import. Test failure: fix the test or the code under test.
4. **Re-run validate.sh.** Confirm the fix resolved the issue and no new issues were introduced.
5. **If 2 retries fail, escalate.** Write the failure details to `harness/memory/scenarios/session-{date}.md` and stop. Do not continue making speculative fixes. The user or a future session with more context should address it.

## Quality Contract

Minimum harness quality for reliable executor operation:

- **Instructions score >= 3:** The executor needs adequate navigation and commands. Below 3, the executor spends most of its context budget figuring out the project rather than building features.
- **Verification score >= 3:** The executor needs build + lint-deps + test at minimum. Below 3, the executor cannot independently verify its own work, leading to false "done" claims.
- **State score >= 2:** Below 2, there is no session continuity. The executor cannot resume work or learn from previous sessions. Each session starts from scratch.

If these minimums are not met, the creator should improve the harness before handing off to the executor.

## Extension Points

The executor can request improvements to the harness by writing task files to `harness/tasks/`. Each task file describes a specific improvement needed:

```json
{
  "type": "harness-improvement",
  "subsystem": "verification",
  "description": "lint-deps.sh does not handle TypeScript path aliases",
  "evidence": "Layer violation false positive on @/utils/format import",
  "priority": "high"
}
```

The creator reads these task files on the next harness-improvement cycle and addresses them. This creates a feedback loop where the executor's operational experience improves the harness over time.
