---
name: harness-executor
description: >-
  Execute development tasks within a bootstrapped harness environment using the
  8-stage agentic loop (pre-validate, execute, validate, trace, memory, compile,
  yield, checkpoint). Manages execution plans, validation pipelines, memory
  persistence, multi-agent delegation, and session handoff.
  TRIGGER when: user asks to implement a feature in a harness-equipped project,
  execute a development task with validation, run the harness execution loop,
  resume interrupted work from checkpoints, or delegate complex tasks to sub-agents.
when_to_use: >-
  Use when: implementing features within harness constraints, executing harness
  plans, running validation pipelines, handling execution failures with auto-retry,
  performing multi-step development with pre-action validation and memory persistence,
  resuming interrupted work from checkpoints, delegating complex tasks to sub-agents.
---

# Harness Executor

Execute development tasks reliably within a harness-managed environment.

**For:** Agents working inside a project that already has harness infrastructure (AGENTS.md, validate.sh, docs/exec-plans/).

**Not for:** Creating harness infrastructure from scratch (use harness-creator), projects without a harness, or general coding without constraints.

Core principle: **Every action is validated, traced, and remembered.**

---

## Prerequisites

This skill assumes harness-creator has already run. Verify readiness:

### Required files (executor will not start without these)

| File | Purpose |
|---|---|
| `AGENTS.md` | Navigation map, working rules, layer overview |
| `docs/ARCHITECTURE.md` | Layer definitions for pre-action validation |
| `docs/DEVELOPMENT.md` | Build/test/lint commands |
| `scripts/validate.sh` | Unified validation pipeline |
| `scripts/lint-deps.sh` | Layer dependency checker |

### Required directories (executor writes into these)

| Directory | Purpose |
|---|---|
| `docs/exec-plans/active/` | Active execution plans |
| `docs/exec-plans/completed/` | Archived completed plans |
| `harness/tasks/checkpoints/` | Step checkpoint files |
| `harness/trace/runs/` | Execution trace records |
| `harness/trace/failures/` | Failure analysis records |
| `harness/memory/scenarios/` | Event logs and teachings |
| `harness/memory/processes/` | Successful operation sequences |
| `harness/memory/failures/` | Failed operations for analysis |

### Optional files (used if present)

| File | Purpose |
|---|---|
| `docs/PRODUCT_SENSE.md` | Business context (Tier 3) |
| `scripts/lint-quality.sh` | Code quality rules (optional gate) |
| `.claude/settings.json` | Project-level security config |

**If required files are missing:** Stop and invoke harness-creator first.

---

## Startup: Load Harness Context

Load context using three-tier progressive disclosure:

### Tier 1 — Always load (every session start)

1. **Read AGENTS.md** completely — navigation, rules, commands
2. **Check for pending checkpoints** in `harness/tasks/checkpoints/` — resume if found
3. **Scan recent failures** in `harness/memory/failures/` — avoid repeating mistakes

### Tier 2 — Load on activation (when starting a task)

4. **Read docs/DEVELOPMENT.md** — build/test/lint commands
5. **Read docs/ARCHITECTURE.md** — layer definitions for pre-action validation
6. **Scan docs/exec-plans/active/** — pick first non-complete plan, or resume an in-progress one
7. **Read latest harness/memory/scenarios/session-*.md** — context from previous session

### Tier 3 — Load on demand (when needed)

8. **docs/PRODUCT_SENSE.md** — business context for ambiguous decisions
9. **docs/design-docs/** — component designs for complex features
10. **Specific memory files** — when similar work has been done before

### Detect project configuration

Extract from AGENTS.md or project files:
- Language and package manager
- Layer definitions from ARCHITECTURE.md (table format: `| level | name | patterns |`)
- Validation commands from DEVELOPMENT.md

---

## Planning: Decompose Intent

Accept user intent as natural language and decompose into executable steps.

### Step 1: Classify complexity

| Complexity | Signal | Approach |
|---|---|---|
| **Trivial** | Single file, small change (typo, rename) | Direct execution, no sub-agent |
| **Standard** | 2-5 files, same layer | Sequential execution with validation |
| **Complex** | Multiple layers, architecture touch | Sub-agent delegation |
| **Risky** | Logic bugs, behavioral changes | Sub-agent + Git Worktree isolation |

### Step 2: Decompose into steps

Split intent into ordered steps. For each step assign:
- **ID**: `step-001`, `step-002`, ...
- **Description**: what this step accomplishes
- **Commands**: specific commands to run (may be empty for coding steps)
- **Validation gates**: which pipeline stages to run after this step

### Step 3: Write execution plan

Write plan to `docs/exec-plans/active/plan-{id}.md` using the format:

```markdown
# Execution Plan: {title}

- **ID**: {8-char-id}
- **Created**: {ISO timestamp}
- **Intent**: {original user intent}
- **Status**: active
- **Approved**: Pending

## Complexity Assessment

- **Level**: trivial|standard|complex|risky
- **Approach**: direct|sequential|sub-agent|sub-agent+worktree

## Steps

### step-001: {description}
- **Status**: pending
- **Validation Gates**:
  - build (required): `{command}`
  - lint-deps (required): `{command}`
  - test (required): `{command}`
```

### Step 4: Select model allocation

| Complexity | Recommended Model |
|---|---|
| Trivial | haiku — lightweight, fast |
| Standard | sonnet — balanced |
| Complex | opus — deep reasoning |
| Risky | opus + worktree — isolated |

---

## The 8-Stage Execution Loop

For each step in the plan, execute this loop:

### Stage 1: PRE-VALIDATE

Check layer boundaries before acting.

```bash
bash scripts/pre-validate.sh --action "{action}" --imports "{imports}" --root .
```

- **BLOCKED** (exit 1): Record failure memory, stop step, report to user
- **WARNING**: Log warning, proceed with caution
- **ALLOWED** (exit 0): Continue to execution

What pre-validate checks:
- Layer boundary violations (file in Layer N importing from Layer N+1)
- Deletion of protected harness files (AGENTS.md, docs/ARCHITECTURE.md, scripts/*)
- Destructive commands (rm -rf, git reset --hard, git push --force)
- Sensitive file modifications (.env, credentials, *.key, *.pem)

### Stage 2: EXECUTE

Perform the actual work based on complexity classification:

- **Trivial**: Make the edit directly
- **Standard**: Execute commands sequentially, verify each
- **Complex**: Delegate to sub-agent with self-contained prompt:
  ```
  Agent(
    description="Execute: {step description}",
    model="opus",
    prompt="Context: ... Role: ... Constraints: ... Deliverable: ..."
  )
  ```
- **Risky**: Delegate to sub-agent in Git Worktree:
  ```
  Agent(
    description="Execute: {step description}",
    model="opus",
    isolation="worktree"
  )
  ```

**Critical rule**: The coordinator (this agent) synthesizes and delegates. It does NOT edit code directly for complex/risky tasks. Sub-agents receive precise specs and execute.

### Stage 3: VALIDATE

Run the validation pipeline:

```bash
bash scripts/run-validation.sh --root .
```

Pipeline: **build** -> **lint-deps** -> **lint-quality** -> **test**

- **Required gates** (build, lint-deps, test): Failure halts pipeline
- **Optional gates** (lint-quality): Failure logged as warning
- Each gate has 120s timeout

On required gate failure:
1. Read the error output
2. Attempt ONE automatic fix
3. Re-run validation
4. If retry fails → stop, record failure, escalate to user

### Stage 4: TRACE

Record execution trace:

```bash
bash scripts/record-trace.sh --root . --plan-id {planId} --step-id {stepId} \
  --status passed|failed --duration {ms}
```

- Writes to `harness/trace/runs/{runId}.json`
- On failure: also writes to `harness/trace/failures/{failureId}.json`
- Trace includes validation gate results and timing

### Stage 5: MEMORY

Save appropriate memory type:

**On success** → process memory (`harness/memory/processes/`):
```json
{
  "type": "process",
  "title": "Success: {step description}",
  "content": "Completed in {duration}ms. All gates passed.",
  "tags": ["success", "{stepId}"],
  "createdAt": "{ISO timestamp}",
  "relatedPlanId": "{planId}"
}
```

**On failure** → failure memory (`harness/memory/failures/`):
```json
{
  "type": "failure",
  "title": "Failed: {step description}",
  "content": "Failed gates: {gate names}. Error: {error summary}",
  "tags": ["failure", "{stepId}", "{failedGateType}"],
  "createdAt": "{ISO timestamp}",
  "relatedPlanId": "{planId}"
}
```

**On notable events** → scenario memory (`harness/memory/scenarios/`):
- Platform-specific issues ("macOS /var is symlink to /private/var")
- Workarounds discovered during execution
- Configuration quirks

See [memory-system.md](references/memory-system.md) for full memory operations.

### Stage 6: COMPILE

Check if execution patterns are ready for compilation:

```bash
bash scripts/check-compile.sh --root .
```

When the **same tag group** has **3+ consecutive successes**, the pattern is eligible for compilation into a deterministic script:

```
Pattern "success,step-add-endpoint" → 3 consecutive passes
→ Compile to: harness/memory/compiled/add-endpoint.sh
```

Subsequent agents use the compiled script instead of AI inference. This is how the harness learns and accelerates over time.

### Stage 7: YIELD

Report step status to user:

```
-> step-001: Add user authentication endpoint
  [PASS] build (1.2s)
  [PASS] lint-deps (0.3s)
  [WARN] lint-quality: 2 warnings (0.5s)
  [PASS] test (3.1s)
  done: step-001 (5.1s total)
```

### Stage 8: CHECKPOINT

Write checkpoint for crash recovery:

```json
{
  "id": "task-{planId}-{stepId}",
  "planId": "{planId}",
  "stepId": "{stepId}",
  "status": "completed|failed|running",
  "checkpoint": {
    "completedSteps": ["step-001", "step-002"],
    "lastValidation": "{ISO timestamp}"
  },
  "startedAt": "{ISO timestamp}",
  "updatedAt": "{ISO timestamp}"
}
```

Saved to `harness/tasks/checkpoints/{taskId}.json`.

On next session start, scan checkpoints → find incomplete tasks → resume from last completed step.

See [checkpoint-recovery.md](references/checkpoint-recovery.md) for full recovery protocol.

---

## Failure Handling

### Auto-retry strategy

On validation gate failure:
1. Read the gate output to identify the specific error
2. Apply a targeted fix (not a broad change)
3. Re-run the failing gate only: `./scripts/validate.sh --stage {gate}`
4. If fix succeeds → continue pipeline from where it failed
5. If fix fails → escalate to user with full context

### Escalation path

When to escalate (ask user):
- Two consecutive auto-fix attempts failed on the same gate
- Pre-action validation blocked the intended approach
- Ambiguous architectural decision (multiple valid layer placements)
- Feature requirements are unclear

### Self-improvement cycle

```
Agent executes → Validation catches issues → Failure memory saved
                                                    ↓
Failure patterns accumulate → Suggestions surfaced:
  - lint-deps failures → "Update layer rules in ARCHITECTURE.md"
  - build failures → "Check docs/DEVELOPMENT.md for missing setup"
  - test failures → "Add pre-test validation or fixtures"
  - pre-action blocks → "Review layer definitions"
                                                    ↓
Next execution benefits from updated rules
```

When 2+ failures share the same tag, the executor surfaces improvement suggestions. The harness gets smarter over time.

---

## Session Handoff

### Before ending a session

1. **Write session memory** to `harness/memory/scenarios/session-{date}.md` using [session-memory.md](templates/session-memory.md) template:
   - Plan ID and title
   - Steps completed vs remaining
   - Memory highlights (successes, failures, compiled patterns)
   - What next session should do first

2. **Update plan status**: If plan is complete, move it from `docs/exec-plans/active/` to `docs/exec-plans/completed/`

3. **Ensure checkpoints written** for all completed steps

4. **Leave repo clean**: next session must be able to run `./scripts/validate.sh --init` immediately

5. **Commit changes** with descriptive message

### On session resume

1. Run `./scripts/validate.sh --init` to verify environment
2. Read latest `harness/memory/scenarios/session-*.md` for previous session context
3. Scan `harness/tasks/checkpoints/` for incomplete tasks
4. Re-validate last completed step (ensure state is still consistent)
5. Resume from first non-completed step

---

## Multi-Agent Delegation

For complex and risky tasks, delegate to sub-agents.

### Coordinator pattern

The coordinator (this agent):
- Reads harness context and plans
- Synthesizes research into precise specs
- Delegates specific subtasks to sub-agents
- Summarizes results and updates state

**Critical:** The coordinator NEVER edits code directly for complex tasks.

### Sub-agent prompt structure

```
## Context
{What the coordinator learned — file paths, layer constraints, existing patterns}

## Your Role
{Specific task: "Implement the authentication middleware in src/services/auth.ts"}

## Constraints
- Stay within Layer 3 (core/services) — do not import from Layer 4
- Run ./scripts/validate.sh before returning
- Do not modify files outside src/services/

## Tools Available
Read, Grep, Glob, Edit, Write, Bash

## Deliverable
{Specific output: "Modified files list + validate.sh output showing all gates pass"}
```

### Model allocation

| Task type | Model | Rationale |
|---|---|---|
| File search, simple edits | haiku | Fast, cheap, sufficient |
| Multi-file implementation | sonnet | Balanced capability |
| Architecture-touching changes | opus | Deep reasoning needed |
| Risky refactoring | opus + worktree | Isolated, reversible |

### Anti-patterns to avoid

- **"Based on your findings, fix it"** — vague delegation pushes synthesis onto sub-agent
- **Recursive forking** — sub-agents must NOT spawn their own sub-agents
- **Full context dump** — sub-agents get precise specs, not the entire conversation
- **Coordinator editing code** — if you're editing source code on a complex task, you should delegate

See [multi-agent-delegation.md](references/multi-agent-delegation.md) for full patterns.

---

## Bundled Resources

### References

| File | When to read |
|---|---|
| [validation-pipeline.md](references/validation-pipeline.md) | Customizing gates, understanding failure modes |
| [memory-system.md](references/memory-system.md) | Memory operations, pattern compilation, failure analysis |
| [multi-agent-delegation.md](references/multi-agent-delegation.md) | Complex task delegation, model allocation |
| [checkpoint-recovery.md](references/checkpoint-recovery.md) | Crash recovery, session resume protocol |

### Scripts

| Script | When to run |
|---|---|
| `scripts/pre-validate.sh --action "..." --root .` | Before any file creation/modification/deletion |
| `scripts/run-validation.sh --root .` | After executing a step (Stage 3) |
| `scripts/record-trace.sh --root . --plan-id ... --step-id ... --status ... --duration ...` | After validation (Stage 4) |
| `scripts/check-compile.sh --root .` | After saving memory (Stage 6) |

### Templates

| Template | When to use |
|---|---|
| [execution-plan.md](templates/execution-plan.md) | Writing plans to docs/exec-plans/active/ |
| [trace-record.json](templates/trace-record.json) | Understanding trace record format |
| [session-memory.md](templates/session-memory.md) | Writing session-end memory to harness/memory/scenarios/ |
| `memory-entry.json` | Schema for harness/memory/*/*.json entries |
| `checkpoint.json` | Schema for harness/tasks/checkpoints/*.json |

---

## When to Use / When NOT to Use

**Use harness-executor when:**
- A project has harness infrastructure (AGENTS.md, validate.sh, docs/exec-plans/)
- You need to implement a feature with validation at every step
- You want execution traces and memory for continuous improvement
- Complex tasks need multi-agent delegation with architectural constraints
- You need to resume interrupted work from checkpoints

**Do NOT use when:**
- The project has no harness (use harness-creator first)
- The task is a quick one-off edit with no need for validation
- You need to design or modify the harness itself (use harness-creator)
- The task is purely exploratory (reading code, understanding architecture)
