# Memory System Reference

How the three memory types work and feed self-improvement.

---

## Three Memory Types

### Scenario Memory

**Storage:** `harness/memory/scenarios/`

Event logs, platform quirks, and workarounds discovered during execution. These are contextual facts that help future agents avoid known pitfalls.

Examples:
- "macOS /var is symlink to /private/var -- use /private/var in path comparisons"
- "Node 20 requires --experimental-vm-modules flag for ESM test imports"
- "Docker build fails on M1 if platform not specified -- use --platform linux/amd64"

### Process Memory

**Storage:** `harness/memory/processes/`

Tested operation sequences that succeeded. These record the exact steps that worked, forming the basis for pattern compilation.

Examples:
- "Adding API endpoint: create type -> implement handler -> add route -> test -> validate. Success rate: 90%"
- "Database migration: write migration -> run migrate -> update model -> update queries -> test. Success rate: 85%"

### Failure Memory

**Storage:** `harness/memory/failures/`

What went wrong, with enough detail for critic analysis. These feed the self-improvement cycle.

Examples:
- "lint-deps failed: handler imported core service directly instead of through interface"
- "test failed: missing mock for external API call in unit test"
- "build failed: circular dependency between auth and user modules"

---

## Memory Entry Schema

Every memory entry follows this schema:

```json
{
  "id": "mem-{8-char-uuid}",
  "type": "scenario|process|failure",
  "title": "Short description",
  "content": "Detailed content with context",
  "tags": ["tag1", "tag2"],
  "createdAt": "ISO timestamp",
  "relatedPlanId": "plan-id (optional)"
}
```

- `id`: Unique identifier. Generate with 8 random hex characters.
- `type`: One of scenario, process, or failure.
- `title`: One-line summary. Start with the outcome: "Success: ...", "Failed: ...", or a factual statement for scenarios.
- `content`: Full context. Include file paths, commands, durations, error messages.
- `tags`: Array of strings for grouping and pattern detection.
- `createdAt`: ISO 8601 timestamp.
- `relatedPlanId`: Link back to the execution plan (omit if not plan-related).

---

## Tag Conventions

Tags drive pattern compilation and failure analysis. Use consistent conventions.

**Step-based tags:**
- `["success", "step-001"]` -- successful step completion
- `["failure", "step-002", "lint-deps"]` -- failed step with gate identifier

**Gate-based tags:**
- `["build", "failure"]` -- build gate failed
- `["test", "success"]` -- test gate passed

**Pattern-based tags:**
- `["add-endpoint", "success"]` -- for compilable operation patterns
- `["add-migration", "success"]` -- another compilable pattern

Keep tags lowercase, hyphen-separated, and consistent across entries. The compilation engine matches on sorted tag arrays.

---

## Pattern Compilation

When 3 or more consecutive process memories with identical sorted tags all indicate success, the pattern is eligible for compilation.

**How it works:**

1. The compile stage (`scripts/check-compile.sh`) scans process memories.
2. It groups entries by their sorted tag set.
3. If a tag group has 3+ consecutive successes with no intervening failures, it triggers compilation.
4. The pattern is compiled into a deterministic shell script.

**Storage:**
- Metadata: `harness/memory/compiled/{patternId}.json`
- Script: `harness/memory/compiled/{patternId}.sh`

**Execution shortcut:**
- Before AI inference, check compiled patterns for a tag match.
- If a compiled script exists for the current operation, run it directly.
- This bypasses AI inference entirely for known-good sequences.

This is how the harness accumulates "trajectory knowledge" that competitors cannot replicate by switching models. The knowledge lives in the compiled scripts, not in the model.

---

## Failure Analysis

Failures are grouped by tag to surface recurring problems.

**Threshold:** When 2 or more failures share the same tag, surface an improvement suggestion.

**Suggestion mapping:**

| Recurring Tag | Suggested Action |
|---|---|
| `lint-deps` | Update layer rules in `docs/ARCHITECTURE.md` |
| `build` | Check `docs/DEVELOPMENT.md` setup commands |
| `test` | Add pre-test fixtures or validation |
| `pre-action` | Review layer definitions for the affected directory |

Suggestions are surfaced during the YIELD stage so the user or a refiner agent can act on them.

---

## Self-Improvement Cycle

```
1. Agent executes task
2. Validation catches issues
3. Failure memory saved with tags
4. Critic analyzes patterns across failure memories
5. Refiner updates harness rules (lint scripts, ARCHITECTURE.md)
6. Next agent benefits from improved rules
```

This cycle is continuous. Every failure makes the harness smarter, provided the failure memory has good tags and detailed content.

---

## Memory Cleanup

- **Process memories** older than 30 days with no pattern compilation: archive to a dated subdirectory.
- **Failure memories** with a resolved root cause: move to scenarios as "lesson learned" entries.
- **Compiled patterns**: keep indefinitely. They represent hard-won knowledge and should never be deleted without explicit user approval.
- **Scenario memories**: keep indefinitely. They are lightweight and permanently useful.

---

## Quick Reference

```
harness/memory/scenarios/    # Platform quirks, workarounds, lessons learned
harness/memory/processes/    # Successful operation sequences
harness/memory/failures/     # Failed operations for analysis
harness/memory/compiled/     # Compiled pattern scripts (do not delete)
```
