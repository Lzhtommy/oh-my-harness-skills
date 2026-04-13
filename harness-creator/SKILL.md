---
name: harness-creator
description: >-
  Bootstrap harness infrastructure into any code project. Analyzes existing repos,
  generates documentation, lint scripts, validation pipelines, and directory structures
  for the Five-Subsystem Framework (Instructions, State, Verification, Scope, Lifecycle).
  Supports TypeScript, Python, Go, Rust, Java, and C++ projects.
  TRIGGER when: user asks to create/bootstrap a harness, set up agent infrastructure,
  generate AGENTS.md/CLAUDE.md, add validation pipelines, score harness maturity,
  initialize harness directories, or prepare a project for AI agent development.
when_to_use: >-
  Use when: bootstrapping harness from scratch, analyzing project for harness needs,
  generating AGENTS.md/CLAUDE.md, creating validation pipelines, setting up layered
  architecture docs, creating lint-deps/lint-quality scripts, scoring harness maturity,
  initializing harness/trace/memory directories, preparing handoff to harness-executor.
---

# Harness Creator

Bootstrap production-grade harness infrastructure for AI coding agents.

**For:** Engineers who want agents to work reliably — across sessions, within architectural boundaries, with automated validation.

**Not for:** Prompt engineering, model selection, one-off agent tasks, or generic software architecture unrelated to agent workflows.

Core principle: **Don't teach agents how to behave — make them see and verify.**

---

## Quick Decision Table

| If you want to... | Go to |
|---|---|
| Bootstrap a new project from scratch | [Phase 1-5 workflow](#phase-1-context-gathering) |
| Score an existing project's harness maturity | [Phase 2: Assessment](#phase-2-assessment) |
| Add a validation pipeline to an existing project | [Phase 3 Verification](#verification-design) + [validation-pipeline ref](references/validation-pipeline.md) |
| Understand the layered dependency system | [Layered Dependencies](#layered-dependency-system) + [ref](references/layered-dependency-system.md) |
| See language-specific conventions (TS/Python/Go/Rust/Java/C++) | [language-conventions ref](references/language-conventions.md) |
| Understand what harness-executor expects | [Handoff](#handoff-to-harness-executor) + [ref](references/executor-handoff.md) |
| See the full scoring rubric | [harness-maturity-model ref](references/harness-maturity-model.md) |

---

## The Five-Subsystem Framework

Every harness consists of five subsystems. Score each 1-5 to find your bottleneck.

| # | Subsystem | What it contains | Key files |
|---|---|---|---|
| 1 | **Instructions** | Navigation map, architecture rules, dev commands | `AGENTS.md`, `docs/ARCHITECTURE.md`, `docs/DEVELOPMENT.md` |
| 2 | **State** | Feature tracking, session continuity, progress | `docs/exec-plans/*`, `harness/memory/scenarios/`, `harness/tasks/checkpoints/` |
| 3 | **Verification** | Build, lint, test, e2e validation pipeline | `scripts/validate.sh`, `scripts/lint-deps.sh`, `scripts/lint-quality.sh` |
| 4 | **Scope** | One-feature-at-a-time policy, definition of done | `docs/exec-plans/*` plans-as-tasks approach, `AGENTS.md` Working Rules section |
| 5 | **Lifecycle** | Init scripts, session handoff, trace/memory dirs | `scripts/validate.sh --init`, `harness/tasks/`, `harness/trace/`, `harness/memory/` |

**Rule:** When improving a harness, fix the lowest-scoring subsystem first.

---

## Phase 1: Context Gathering

**Goal:** Understand the project before generating anything.

### Step 1: Run project analysis

```bash
bash "$(dirname "$0")/../scripts/analyze-project.sh" /path/to/project
```

This detects:
- **Language**: TypeScript, Python, Go, Rust, Java, C++ (via package.json, pyproject.toml, go.mod, Cargo.toml, pom.xml/build.gradle, CMakeLists.txt/Makefile)
- **Package manager**: npm/pnpm/bun/yarn, pip/poetry/uv, go mod, cargo
- **Existing harness files**: AGENTS.md, CLAUDE.md, docs/, scripts/, harness/, .claude/
- **Project shape**: monorepo vs single-package, src layout, estimated size

### Step 2: Gather project context

Ask or detect:
1. **Project purpose** — one sentence describing what this project does
2. **Agent tool** — Claude Code, Cursor, Codex, or other
3. **Team tolerance** — minimal (just AGENTS.md + validate.sh), standard (full 5-subsystem), or comprehensive (everything + e2e verify)
4. **Key directories** — which dirs map to which architectural layers
5. **Build/test commands** — what commands already exist in package.json/Makefile/etc.

### Step 3: Inventory existing harness

Check what already exists. Do NOT regenerate files that are already good — only fill gaps.

| File | Status | Action |
|---|---|---|
| AGENTS.md / CLAUDE.md | exists / missing | Enhance / Generate |
| docs/ARCHITECTURE.md | exists / missing | Enhance / Generate |
| docs/DEVELOPMENT.md | exists / missing | Enhance / Generate |
| docs/exec-plans/ | exists / missing | Keep / Generate |
| scripts/validate.sh | exists / missing | Keep / Generate |
| scripts/lint-deps.sh | exists / missing | Keep / Generate |
| harness/ directory | exists / missing | Keep / Generate |

---

## Phase 2: Assessment

**Goal:** Score current harness maturity to identify the bottleneck.

### Run maturity scoring

```bash
bash "$(dirname "$0")/../scripts/score-maturity.sh" /path/to/project
```

### Scoring rubric (compact)

| Score | Meaning |
|---|---|
| 1 | Missing or harmful — agent operates freestyle |
| 2 | Weak — some files exist but major gaps |
| 3 | Adequate — all subsystems present, needs polish |
| 4 | Good — comprehensive, automated validation |
| 5 | Exemplary — self-improving, pattern compilation |

**Composite levels:**
- Avg < 2: **Level 1** — No effective harness
- Avg 2-3: **Level 2** — Basic harness
- Avg 3-4: **Level 3** — Structured harness
- Avg > 4: **Level 4** — Production harness

Full rubric with concrete examples per subsystem: [harness-maturity-model.md](references/harness-maturity-model.md)

---

## Phase 3: Design

**Goal:** Plan what to generate based on assessment gaps.

### Instructions Design

Generate for the **Instructions** subsystem:

1. **AGENTS.md** — Root navigation file (~80-100 lines). Use [AGENTS.md.tmpl](templates/AGENTS.md.tmpl).
   - Startup Workflow (6 steps)
   - Working Rules (one-feature-at-a-time, verification required, update artifacts, stay in scope, leave clean)
   - Definition of Done (4 checks)
   - Verification Commands
   - Escalation guide
   - Links to docs/ hierarchy

2. **docs/ARCHITECTURE.md** — Layer definitions and dependency rules. Use [ARCHITECTURE.md.tmpl](templates/ARCHITECTURE.md.tmpl).
   - Layer 0-4 table with project-specific directory mappings
   - Import rules with examples
   - Technology stack overview

3. **docs/DEVELOPMENT.md** — Build/test/lint commands. Use [DEVELOPMENT.md.tmpl](templates/DEVELOPMENT.md.tmpl).

4. **docs/PRODUCT_SENSE.md** — Business context. Use [PRODUCT_SENSE.md.tmpl](templates/PRODUCT_SENSE.md.tmpl).

5. Create empty directories: `docs/design-docs/`, `docs/exec-plans/active/`, `docs/exec-plans/completed/`

### State Design

Generate for the **State** subsystem:

1. **docs/exec-plans/** directories — Create empty `active/` and `completed/` subdirectories for plans-as-tasks tracking.
2. **.claude/settings.json** — Project-level security. Use [settings.json.tmpl](templates/settings.json.tmpl).

Session state lives in `harness/memory/scenarios/` (session narratives) and `harness/tasks/checkpoints/` (step-level recovery).

### Verification Design

Generate for the **Verification** subsystem:

1. **scripts/lint-deps.sh** — Layer dependency checker. Use [lint-deps.sh.tmpl](templates/lint-deps.sh.tmpl).
   - Configure layer-to-directory mapping based on project's actual structure
   - Set import regex for detected language

2. **scripts/lint-quality.sh** — Code quality rules. Use [lint-quality.sh.tmpl](templates/lint-quality.sh.tmpl).
   - Configurable thresholds for file size, TODO count, etc.

3. **scripts/validate.sh** — Unified 4-stage pipeline. Use [validate.sh.tmpl](templates/validate.sh.tmpl).
   - Pipeline: build -> lint-deps -> lint-quality -> test
   - Fail-fast by default, optional `--continue` mode

See [validation-pipeline.md](references/validation-pipeline.md) for pipeline design rationale.

### Scope Design

Scope rules are encoded in AGENTS.md (Working Rules section):
- One task at a time (from `docs/exec-plans/active/` plans)
- Definition of Done checklist
- Stay-in-scope constraint
- Plan dependency tracking

### Lifecycle Design

Generate for the **Lifecycle** subsystem:

1. **harness/** directory tree (validate.sh now handles init via `--init` flag):
   ```
   harness/
   ├── tasks/
   │   └── checkpoints/
   ├── trace/
   │   ├── runs/
   │   └── failures/
   └── memory/
       ├── scenarios/
       ├── processes/
       ├── failures/
       └── compiled/
   ```

---

## Phase 4: Implementation

**Goal:** Generate files in dependency order.

### Generation order

1. **Directories first** — Create all missing directories
2. **AGENTS.md** — The root navigation; everything else links from here
3. **docs/** — Architecture, Development, Product Sense
4. **State setup** — Create empty `docs/exec-plans/active/` and `completed/`, `.claude/settings.json`
5. **Config file** — Generate `harness.config.json` from detected language preset (see [harness.config.json.tmpl](templates/harness.config.json.tmpl)). This is THE single source of truth for language-specific commands.
6. **Scripts** — lint-deps.sh, lint-quality.sh, validate.sh
7. **harness/ tree** — Create empty directory structure

### Per-language adaptation

Customize generated files based on detected language:

| Language | Pkg Manager | Type Check | Test | Build | Lint-deps Pattern |
|---|---|---|---|---|---|
| TypeScript | npm/pnpm/bun | `tsc --noEmit` | `vitest`/`jest` | `tsc`/`esbuild` | `import.*from` / `require\(` |
| Python | pip/poetry/uv | `mypy`/`pyright` | `pytest` | — | `^import ` / `^from .* import` |
| Go | go mod | `go vet` | `go test ./...` | `go build ./...` | `"[module]/` |
| Rust | cargo | `cargo check` | `cargo test` | `cargo build` | `use crate::` / `mod ` |
| Java | maven/gradle | `mvn compile` | `mvn test` | `mvn compile` | `^import\s+([^;]+);` |
| C++ | cmake/make | `cmake --build build` | `cd build && ctest` | `cmake --build build` | `#include\s+[<"]([^>"]+)[>"]` |

See [language-conventions.md](references/language-conventions.md) for full details.

### Template instantiation

Replace placeholders in all `.tmpl` files:
- `{{PROJECT_NAME}}` — project directory name or user-provided name
- `{{TECH_STACK}}` — detected language + framework
- `{{PKG_MANAGER}}` — detected package manager command
- `{{BUILD_CMD}}` — language-specific build command
- `{{TEST_CMD}}` — language-specific test command
- `{{CHECK_CMD}}` — language-specific type check command
- `{{INSTALL_CMD}}` — package manager install command
- `{{LANGUAGE}}` — canonical language name (typescript, python, go, rust, java, cpp)
- `{{SOURCE_EXT}}` — primary source file extension (ts, py, go, rs, java, cpp)
- `{{IMPORT_REGEX}}` — import pattern regex for this language
- `{{IMPORT_TYPE}}` — fqn | path | module | relative-or-package
- `{{DEBUG_PATTERN}}` — regex for debug-print statements

### Make scripts executable

```bash
chmod +x scripts/validate.sh scripts/lint-deps.sh scripts/lint-quality.sh
```

---

## Phase 5: Verification

**Goal:** Validate the generated harness is complete and functional.

### Run harness validation

```bash
bash "$(dirname "$0")/../scripts/validate-harness.sh" /path/to/project standard
```

Levels:
- **minimal** — AGENTS.md exists + docs/exec-plans/ directories exist + validate.sh executable
- **standard** — Above + docs/ hierarchy + scripts/ pipeline + .claude/settings.json
- **comprehensive** — Above + harness/ tree + live execution of validate.sh --init and validate.sh

### Self-test checklist

- [ ] AGENTS.md has Startup Workflow, Working Rules, Definition of Done sections
- [ ] scripts/validate.sh --init runs successfully
- [ ] docs/exec-plans/active/ exists
- [ ] harness/memory/scenarios/ exists
- [ ] validate.sh runs all 4 stages
- [ ] lint-deps.sh correctly detects a synthetic layer violation
- [ ] All scripts are executable (`chmod +x`)
- [ ] .claude/settings.json is valid JSON

### Post-verification

If all checks pass, report the maturity score improvement (before → after).
If any checks fail, fix the specific issue and re-run validation.

---

## Handoff to harness-executor

After the harness is created, the **harness-executor** skill operates within it.

### What creator produces → What executor consumes

| Created File | Executor Uses It For |
|---|---|
| `AGENTS.md` | First thing to read — navigation, rules, commands |
| `docs/exec-plans/active/*.md` | Executor picks first non-complete plan; resumes in-progress plans |
| `scripts/validate.sh --init` | Executor runs on session start to install deps and verify environment |
| `scripts/validate.sh` | Run before claiming any feature done |
| `harness/memory/scenarios/session-*.md` | Executor reads latest at start, writes new at end |
| `docs/ARCHITECTURE.md` | Layer rules for pre-action validation |
| `harness/` tree | Write traces, memories, checkpoints |
| `harness.config.json` | Executor reads commands and patterns; same source of truth as creator |

### Contract

The executor expects:
1. AGENTS.md at project root with a `Startup Workflow` section
2. docs/exec-plans/ with `active/` and `completed/` subdirectories for tracking tasks
3. scripts/validate.sh --init that exits 0 when the environment is healthy
4. scripts/validate.sh that runs the full pipeline and exits 0 on success
5. docs/ARCHITECTURE.md with a layer table (format: `| level | name | patterns |`)

See [executor-handoff.md](references/executor-handoff.md) for the full protocol.

---

## Layered Dependency System

The core architectural constraint enforced by the harness.

```
Layer 0: types/         -> Pure type definitions (no internal deps)
Layer 1: utils/         -> Utility functions (imports Layer 0)
Layer 2: config/        -> Configuration (imports Layer 0-1)
Layer 3: core/services/ -> Business logic (imports Layer 0-2)
Layer 4: api/cli/ui/    -> Interface layer (imports Layer 0-3, no mutual imports)
```

**Rule:** Layer N may only import from layers 0..N-1. Reverse imports are forbidden.

The `scripts/lint-deps.sh` enforces this by scanning import statements and resolving each to its layer. Violations are reported as `file:line: Layer N imports Layer M (violation)`.

Full specification: [layered-dependency-system.md](references/layered-dependency-system.md)

---

## Generated Directory Structure

After a full harness creation, the target project will contain:

```
project-root/
├── AGENTS.md                        <- Navigation map (~100 lines)
├── harness.config.json              <- Language commands + patterns (read by scripts)
├── docs/
│   ├── ARCHITECTURE.md              <- Layers, dependency rules
│   ├── DEVELOPMENT.md               <- Build/test/lint commands
│   ├── PRODUCT_SENSE.md             <- Business context
│   ├── design-docs/                 <- Component design docs
│   └── exec-plans/
│       ├── active/                  <- In-progress execution plans
│       └── completed/               <- Archived plans
├── scripts/
│   ├── validate.sh                  <- Unified 4-stage pipeline
│   ├── lint-deps.sh                 <- Layer dependency checker
│   └── lint-quality.sh              <- Code quality rules
├── harness/
│   ├── tasks/
│   │   └── checkpoints/             <- Step checkpoint files
│   ├── trace/
│   │   ├── runs/                    <- Execution trace records
│   │   └── failures/                <- Failure analysis records
│   └── memory/
│       ├── scenarios/               <- Event logs, teachings
│       ├── processes/               <- Successful operation sequences
│       ├── failures/                <- Failed operations for analysis
│       └── compiled/                <- Compiled deterministic patterns
└── .claude/
    └── settings.json                <- Project-level security config
```

---

## Bundled Resources

### References

| File | When to read |
|---|---|
| [layered-dependency-system.md](references/layered-dependency-system.md) | Customizing layer rules or debugging lint-deps |
| [validation-pipeline.md](references/validation-pipeline.md) | Customizing the 4-stage pipeline |
| [harness-maturity-model.md](references/harness-maturity-model.md) | Interpreting or improving maturity scores |
| [language-conventions.md](references/language-conventions.md) | Adapting harness to a specific language/framework |
| [executor-handoff.md](references/executor-handoff.md) | Understanding the creator-executor contract |
| [adding-a-language.md](references/adding-a-language.md) | Adding support for a new language (with Java/C++ examples) |

### Scripts

| Script | When to run |
|---|---|
| `scripts/analyze-project.sh [DIR]` | Phase 1: detect tech stack and existing harness |
| `scripts/score-maturity.sh [DIR]` | Phase 2: score 5-subsystem maturity |
| `scripts/validate-harness.sh [DIR] [LEVEL]` | Phase 5: validate generated harness |

### Templates

| Template | Generates |
|---|---|
| `AGENTS.md.tmpl` | Project root AGENTS.md |
| `ARCHITECTURE.md.tmpl` | docs/ARCHITECTURE.md |
| `DEVELOPMENT.md.tmpl` | docs/DEVELOPMENT.md |
| `PRODUCT_SENSE.md.tmpl` | docs/PRODUCT_SENSE.md |
| `settings.json.tmpl` | .claude/settings.json |
| `design-doc.md.tmpl` | Template for docs/design-docs/ entries |
| `lint-deps.sh.tmpl` | scripts/lint-deps.sh |
| `lint-quality.sh.tmpl` | scripts/lint-quality.sh |
| `validate.sh.tmpl` | scripts/validate.sh |
| `harness.config.json.tmpl` | harness.config.json (contains presets for 6 languages) |

---

## When to Use / When NOT to Use

**Use harness-creator when:**
- Starting a new project that agents will work on
- An existing project has unreliable agent behavior (forgotten context, broken tests, scope creep)
- You need to formalize architectural constraints for agent enforcement
- Preparing a project for multi-session agent work
- Maturity assessment shows score < 3 on any subsystem

**Do NOT use when:**
- The project already has a mature harness (score > 4 on all subsystems)
- You just need to execute a task (use harness-executor instead)
- The project is a one-off script that doesn't need agent infrastructure
- You need prompt engineering or model selection guidance
