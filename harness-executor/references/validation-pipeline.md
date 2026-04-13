# Validation Pipeline Reference

Deep-dive on the validation pipeline from the executor's perspective.

---

## Gate Types

The validation pipeline consists of 5 sequential gates. Each gate is a discrete check that either passes (exit 0) or fails (non-zero exit).

| Gate | Purpose | Required | On Failure |
|---|---|---|---|
| `build` | Compile/transpile the project | Yes | Halt pipeline |
| `lint-deps` | Check layer dependency rules | Yes | Halt pipeline |
| `lint-quality` | Code style and quality checks | No | Warn and continue |
| `test` | Run the test suite | Yes | Halt pipeline |
| `verify` | End-to-end smoke check | No | Warn and continue |

### Required vs Optional

- **Required gates** (build, lint-deps, test): A failure here means the code is broken or violates architecture. The pipeline halts by default. No downstream gates run unless `--continue` is set.
- **Optional gates** (lint-quality, verify): A failure here is a quality signal, not a blocker. The pipeline always continues past these, marking them as warned.

---

## Per-Language Command Tables

### TypeScript

| Gate | Command |
|---|---|
| build | `npm run build` |
| lint-deps | `bash scripts/lint-deps.sh` |
| lint-quality | `bash scripts/lint-quality.sh` |
| test | `npm test` |
| verify | `npx tsx scripts/verify/e2e-check.ts` |

### Python

| Gate | Command |
|---|---|
| build | `python -m build` |
| lint-deps | `bash scripts/lint-deps.sh` |
| lint-quality | `bash scripts/lint-quality.sh` |
| test | `pytest` |
| verify | `python scripts/verify/e2e_check.py` |

### Go

| Gate | Command |
|---|---|
| build | `go build ./...` |
| lint-deps | `bash scripts/lint-deps.sh` |
| lint-quality | `bash scripts/lint-quality.sh` |
| test | `go test ./...` |
| verify | `bash scripts/verify/e2e-check.sh` |

### Rust

| Gate | Command |
|---|---|
| build | `cargo build` |
| lint-deps | `bash scripts/lint-deps.sh` |
| lint-quality | `bash scripts/lint-quality.sh` |
| test | `cargo test` |
| verify | `bash scripts/verify/e2e-check.sh` |

---

## Gate Timeout

Each gate has a default timeout of **120 seconds**. If a gate exceeds this, it is killed and treated as a failure. Adjust timeouts in `scripts/validate.sh` if your build or test suite is legitimately slower.

---

## Pipeline Execution Flow

Gates run sequentially in the order listed above: build -> lint-deps -> lint-quality -> test -> verify.

1. Run each gate in order.
2. If a **required** gate fails and `--continue` is **not** set: halt immediately, skip all remaining gates.
3. If a **required** gate fails and `--continue` **is** set: mark the gate as failed, continue to the next gate.
4. If an **optional** gate fails: mark the gate as warned, always continue to the next gate.
5. Return aggregated results as a JSON object.

---

## Customizing Gates

Edit `scripts/validate.sh` to add or remove `run_stage` calls. Each gate follows the same interface:

- **Exit 0** = pass
- **Non-zero exit** = fail
- All stdout/stderr output from the gate is captured and included in trace records.

To add a custom gate (e.g., `security-scan`):
1. Add a `run_stage "security-scan" "bash scripts/security-scan.sh"` call in `validate.sh`.
2. Decide if it is required or optional.
3. Place it in the correct position in the sequence.

---

## Handling Flaky Tests

- If a test is known-flaky, mark it in a `.flaky` file or skip list so it does not block required gates.
- Never ignore test failures silently. Log every failure and track its frequency.
- If a test fails intermittently 3 or more times, create a `harness/tasks/` entry for investigation. Flaky tests erode trust in the pipeline.

---

## Error Message Quality

Error messages from gates are fed directly to agents. Quality matters.

**Good:**
```
Layer violation: src/handlers/auth.ts:15 imports src/core/user.ts (Layer 4 -> Layer 3)
```

**Bad:**
```
lint-deps failed
```

Detailed messages teach agents automatically. They see the violation, the file, the line, and the direction. Vague messages waste context tokens and force the agent to re-investigate.

When writing custom gates, always include:
- The file and line number where the issue occurs
- What rule was violated
- The direction of the violation (if applicable)

---

## Pipeline Output Format

The pipeline produces a JSON result object:

```json
{
  "gates": [
    {
      "type": "build",
      "passed": true,
      "duration": 1234,
      "required": true,
      "output": "Build succeeded. 42 modules compiled."
    },
    {
      "type": "lint-deps",
      "passed": false,
      "duration": 567,
      "required": true,
      "output": "Layer violation: src/handlers/auth.ts:15 imports src/core/user.ts (Layer 4 -> Layer 3)"
    },
    {
      "type": "lint-quality",
      "passed": true,
      "duration": 312,
      "required": false,
      "output": "No issues found."
    },
    {
      "type": "test",
      "passed": true,
      "duration": 3100,
      "required": true,
      "output": "48 tests passed, 0 failed."
    },
    {
      "type": "verify",
      "passed": true,
      "duration": 2100,
      "required": false,
      "output": "E2E check passed."
    }
  ],
  "allPassed": false,
  "duration": 7313
}
```

Fields:
- `gates[]`: Ordered array of gate results.
- `gates[].type`: Gate identifier.
- `gates[].passed`: Whether the gate succeeded.
- `gates[].duration`: Execution time in milliseconds.
- `gates[].required`: Whether failure halts the pipeline.
- `gates[].output`: Captured stdout/stderr from the gate.
- `allPassed`: True only if every gate (required and optional) passed.
- `duration`: Total pipeline execution time in milliseconds.

---

## Quick Reference

```
validate.sh                    # Run full pipeline
validate.sh --init             # Environment setup and health check
validate.sh --stage build      # Run single gate
validate.sh --continue         # Run all gates even if required ones fail
validate.sh --timeout 180      # Override gate timeout (seconds)
```

---

## The --init Flag

`scripts/validate.sh --init` replaces the former standalone `init.sh` script. It performs environment setup and health checks before any validation gates run.

What `--init` does:
1. Installs or updates dependencies (language-appropriate: `npm install`, `pip install`, `go mod download`, etc.).
2. Verifies the runtime environment (correct language version, required tools present).
3. Runs a quick build to confirm the project compiles cleanly.

`--init` is **idempotent** -- safe to run multiple times. It is the required first step at session start, before any pipeline gates or plan execution. If `--init` fails, the session should stop immediately.
