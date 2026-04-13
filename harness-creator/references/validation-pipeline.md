# Validation Pipeline

## Pipeline Stages

The validation pipeline runs 5 stages in strict order:

```
build -> lint-deps -> lint-quality -> test -> verify
```

Each stage gates the next. There is no value running tests if the build is broken, no value checking quality if the architecture is violated.

## Why This Order Matters

1. **build** -- Catches syntax errors, missing dependencies, type errors. Fastest feedback. If code does not compile, nothing else matters.
2. **lint-deps** -- Enforces the layered dependency system. Architectural violations must be fixed before quality checks because moving code between layers changes what quality rules apply.
3. **lint-quality** -- Checks code style, complexity, naming conventions. Runs after lint-deps because layer fixes may restructure code.
4. **test** -- Runs the test suite. Only meaningful after build and lint stages pass, since failing code or wrong architecture would cause misleading test failures.
5. **verify** -- End-to-end checks, smoke tests, integration verification. The final gate before work is considered done.

## Required vs Optional Stages

### Required (halt on failure)

- **build** -- No working artifact means nothing to validate.
- **lint-deps** -- Layer violations are architectural defects. They compound if ignored.
- **test** -- Untested code is unverified code.

### Optional (warn only)

- **lint-quality** -- Style issues are real but non-blocking. Agents should fix them when possible but not be stopped by them.
- **verify** -- E2E checks may depend on external services or test infrastructure that is not always available.

## Per-Language Commands

| Language | build | lint-deps | lint-quality | test | verify |
|---|---|---|---|---|---|
| TypeScript | `npm run build` | `bash scripts/lint-deps.sh` | `bash scripts/lint-quality.sh` | `npm test` | `npx tsx scripts/verify/e2e-check.ts` |
| Python | `python -m build` | `python scripts/lint-deps.py` | `python scripts/lint-quality.py` | `pytest` | `python scripts/verify/e2e_check.py` |
| Go | `go build ./...` | `bash scripts/lint-deps.sh` | `bash scripts/lint-quality.sh` | `go test ./...` | `go run scripts/verify/e2e_check.go` |
| Rust | `cargo build` | `bash scripts/lint-deps.sh` | `bash scripts/lint-quality.sh` | `cargo test` | `cargo run --example e2e_check` |

## validate.sh Orchestration

`validate.sh` is the single entry point for all validation. It supports three modes:

### Fail-fast mode (default)

```bash
bash scripts/validate.sh
```

Stops at the first required stage that fails. Reports which stage failed and the exit code.

### Continue mode

```bash
bash scripts/validate.sh --continue
```

Runs all stages regardless of failures. Collects all errors and reports them at the end. Useful for getting a complete picture of project health.

### Single stage mode

```bash
bash scripts/validate.sh --stage lint-deps
```

Runs only the specified stage. Useful for targeted fixes after a known failure.

### Internal structure

`validate.sh` uses a `run_stage` function for each stage:

```bash
run_stage "build" "npm run build" required
run_stage "lint-deps" "bash scripts/lint-deps.sh" required
run_stage "lint-quality" "bash scripts/lint-quality.sh" optional
run_stage "test" "npm test" required
run_stage "verify" "npx tsx scripts/verify/e2e-check.ts" optional
```

The third argument (`required` or `optional`) controls whether failure halts the pipeline in fail-fast mode.

## Error Quality

Lint messages are the primary way agents learn what went wrong. Good messages teach; bad messages waste context.

**Bad message:**
```
Error: layer violation
```

**Good message:**
```
LAYER VIOLATION: core/services/auth.ts:14
  Import: import { Router } from '../../api/routes'
  Source layer: 3 (core/services/)
  Target layer: 4 (api/)
  Rule: Layer 3 cannot import from Layer 4
  Fix: Extract the needed interface to types/ (Layer 0) or utils/ (Layer 1)
```

Every lint error should include: file path, line number, the offending code, why it is wrong, and how to fix it. This lets agents self-correct without additional context.

## Adding Custom Stages

To add a new validation stage:

1. Create the script (e.g., `scripts/lint-security.sh`)
2. Edit `validate.sh` and add a `run_stage` call at the appropriate position in the pipeline
3. Choose `required` or `optional` based on whether failures should block

Example -- adding a security lint after quality:

```bash
run_stage "lint-quality" "bash scripts/lint-quality.sh" optional
run_stage "lint-security" "bash scripts/lint-security.sh" required  # new
run_stage "test" "npm test" required
```

## CI Integration

`validate.sh` is designed to run identically in CI and locally. A GitHub Actions example:

```yaml
name: Validate
on: [push, pull_request]
jobs:
  validate:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
      - name: Setup
        run: bash scripts/validate.sh --init
      - name: Validate
        run: bash scripts/validate.sh
```

The exit code from `validate.sh` (0 = pass, 1 = fail) integrates directly with CI pass/fail status. No additional configuration needed.
