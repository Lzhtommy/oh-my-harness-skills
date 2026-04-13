# Harness Maturity Model

## Scoring Rubric

Each of the 5 subsystems is scored 1-5. The scores are based on observable artifacts, not intentions.

---

### 1. Instructions

How well does the harness tell the agent what to do, where things are, and how to work?

- **Score 1 (Missing/harmful):** No AGENTS.md. Agent must guess project structure, conventions, and workflows. Or worse, outdated instructions that actively mislead. Example: AGENTS.md says "run `make build`" but the project uses npm.
- **Score 2 (Weak):** AGENTS.md exists but is vague or incomplete. Lists some files but no workflows. Example: "This is a TypeScript project. See package.json." -- no architecture, no conventions, no validation steps.
- **Score 3 (Adequate):** AGENTS.md covers project structure, key commands (build, test, lint), and basic conventions. Agent can navigate and build without guessing. Example: directory map, build commands, test commands, coding style notes.
- **Score 4 (Good):** AGENTS.md includes architecture diagram, layer rules, validation pipeline, common pitfalls, and scope constraints. Agent rarely needs to ask clarifying questions. Example: full directory tree with layer annotations, pre-action checklist, file-by-file purpose descriptions.
- **Score 5 (Exemplary):** AGENTS.md is a complete operating manual. Includes decision trees for common scenarios, error recovery procedures, and links to all supporting docs. Agent operates at near-human quality on first session. Example: "If build fails with error X, check Y. If lint-deps fails, the violation message tells you exactly which import to move and where."

### 2. State

How well does the harness maintain context across sessions?

- **Score 1 (Missing/harmful):** No state files. Each session starts from zero. Agent re-discovers project state every time, often duplicating or contradicting previous work. Example: no execution plans, no session memory files.
- **Score 2 (Weak):** Execution plans exist but no session memory. Agent knows what to build but not what was already done or attempted. Example: `docs/exec-plans/active/*.md` with steps but no checkpoint tracking.
- **Score 3 (Adequate):** Execution plans with step-level tracking and `harness/memory/scenarios/session-{date}.md` for session summaries. Agent can resume work without repeating completed tasks. Example: plan steps marked complete, session memory appended each session.
- **Score 4 (Good):** Structured state with evidence fields, session timestamps, and checkpoint files. Agent can verify previous work and understand why decisions were made. Example: execution plans include evidence (test output, commit SHA), session memory files have per-session sections with dates.
- **Score 5 (Exemplary):** Full state machine with harness/traces for debugging, harness/memories for cross-session learning, and harness/checkpoints for rollback. Agent improves over sessions. Example: memories capture "path aliases broke lint-deps, switched to relative imports" so future sessions avoid the same mistake.

### 3. Verification

How well does the harness check that work is correct?

- **Score 1 (Missing/harmful):** No validation script. Agent self-reports "done" with no independent check. Or a validate.sh that always exits 0 regardless of actual state. Example: no scripts/ directory.
- **Score 2 (Weak):** validate.sh exists but only runs build. No lint, no tests, no dependency checking. Agent can produce code that compiles but violates architecture and has no test coverage. Example: validate.sh contains only `npm run build`.
- **Score 3 (Adequate):** validate.sh runs build + lint-deps + test. The three required stages are present and functional. Agent cannot claim done without passing all three. Example: full pipeline with fail-fast, clear error messages.
- **Score 4 (Good):** Full 5-stage pipeline (build, lint-deps, lint-quality, test, verify) with detailed error messages that teach the agent how to fix issues. Example: lint-deps outputs exact file, line, import, source layer, target layer, and fix suggestion.
- **Score 5 (Exemplary):** Pipeline plus custom stages for the project's specific needs (security lint, performance benchmarks, API contract checks). Error messages include context-specific fix instructions. verify stage runs actual E2E scenarios. Example: lint-security checks for hardcoded secrets, verify stage tests the real API endpoints.

### 4. Scope

How well does the harness constrain agent work to appropriate boundaries?

- **Score 1 (Missing/harmful):** No scope constraints. Agent may refactor the entire codebase when asked to add a button. No feature list, no file restrictions. Example: agent rewrites the database layer while implementing a UI feature.
- **Score 2 (Weak):** Feature list exists but features are vaguely defined. No file-level scope constraints. Example: feature "improve authentication" with no acceptance criteria or file boundaries.
- **Score 3 (Adequate):** Features have clear acceptance criteria and suggested file paths. Agent knows what "done" looks like for each feature. Example: feature includes acceptance criteria list and `files` array listing which files to create or modify.
- **Score 4 (Good):** Features have acceptance criteria, file scope, estimated complexity, and dependency ordering. Layer rules in ARCHITECTURE.md prevent structural drift. Example: features are ordered so dependencies are built first, each feature lists max 5-8 files.
- **Score 5 (Exemplary):** Scope is machine-enforced. lint-deps prevents out-of-layer imports. Feature file lists are checked against actual changes. Agent cannot accidentally exceed scope without a validation failure. Example: validate.sh checks that modified files match the feature's declared file list.

### 5. Lifecycle

How well does the harness support the full creation-to-maintenance arc?

- **Score 1 (Missing/harmful):** No `scripts/validate.sh --init`. Agent must figure out how to set up the environment. No distinction between creation and maintenance phases. Example: agent runs `npm install` in a Python project.
- **Score 2 (Weak):** `scripts/validate.sh --init` exists but only installs dependencies. No environment verification, no idempotency. Example: `--init` runs `npm install` but does not check Node version or verify the install succeeded.
- **Score 3 (Adequate):** `scripts/validate.sh --init` installs dependencies and verifies the environment (correct runtime version, all tools present). Idempotent -- safe to run multiple times. Example: checks Node >= 18, installs deps, runs typecheck to verify.
- **Score 4 (Good):** Full lifecycle support: `scripts/validate.sh --init` for setup, `scripts/validate.sh` for verification, `harness/memory/scenarios/session-{date}.md` for state, and clear phase transitions (creation -> iteration -> maintenance). Example: execution plans track which phase the project is in, `--init` adapts behavior accordingly.
- **Score 5 (Exemplary):** Self-improving lifecycle. Harness compiles patterns from completed work into reusable templates. Memories feed back into instructions. Failed approaches are recorded to prevent repetition. Example: after completing 3 features, harness auto-generates a "lessons learned" section in AGENTS.md.

---

## Composite Maturity Levels

Calculate the average score across all 5 subsystems:

- **Level 1 (average < 2): No Harness** -- Agent freestyles. Results are unpredictable, non-reproducible, and often require significant human cleanup. Not suitable for autonomous operation.
- **Level 2 (average 2-3): Basic** -- AGENTS.md exists and provides some guidance, but gaps in verification or state mean the agent can produce incorrect work or lose context between sessions. Suitable for supervised operation.
- **Level 3 (average 3-4): Structured** -- All subsystems are present and functional. Agent can operate autonomously on well-defined features. Needs automation polish and better error messages to reach production quality.
- **Level 4 (average > 4): Production** -- Comprehensive, self-improving harness. Agent operates reliably across sessions, self-corrects on validation failures, and the harness improves over time through pattern compilation and memory.

## Bottleneck Identification

The lowest-scoring subsystem is the bottleneck. A harness with Instructions=4, State=4, Verification=1, Scope=4, Lifecycle=4 is effectively Level 1 for reliability because unverified work cannot be trusted.

**Always fix the lowest-scoring subsystem first.** Raising a score from 1 to 3 has more impact than raising a score from 4 to 5.

## Improvement Priority

When multiple subsystems share the lowest score, improve them in this order:

1. **Verification** -- Without checks, nothing else is trustworthy
2. **Instructions** -- Without guidance, the agent cannot use the other subsystems
3. **Scope** -- Without boundaries, the agent may do correct but unwanted work
4. **State** -- Without memory, multi-session work degrades
5. **Lifecycle** -- Without lifecycle support, setup is manual but work can still proceed
