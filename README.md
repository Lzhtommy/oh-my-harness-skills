# oh-my-harness-skills

> Production-grade Harness Engineering skills for AI coding agents — build environments where agents reliably produce correct code.

[中文文档](./README.zh-CN.md)

## What is Harness Engineering?

Harness is an engineering framework that encodes architectural constraints, documentation standards, and automated validation into code repositories — forming **an operating system for AI agents**.

Core principle: **Don't teach agents how to behave — make them see and verify.**

Rather than relying on ever-better prompts, harness engineering accumulates **trajectory knowledge** (traces, memories, compiled patterns) that cannot be copied by switching models. Your competitive advantage shifts from prompt engineering to trajectory engineering.

Based on the [Qoder Harness Engineering Guide](https://developer.aliyun.com/article/1724843) by 泛圣伟.

## The Two Skills

This repository contains two complementary Claude Code skills:

### [`harness-creator`](./harness-creator/)

Bootstraps harness infrastructure into any code project.

- Analyzes existing repositories (TypeScript, Python, Go, Rust, Java, C++)
- Scores harness maturity across 5 subsystems
- Generates documentation, lint scripts, validation pipelines, and directory structures
- Produces everything the executor needs to operate

### [`harness-executor`](./harness-executor/)

Executes development tasks within a bootstrapped harness.

- 8-stage agentic loop with pre-action validation
- Three-tier progressive context loading
- Memory persistence (scenarios, processes, failures)
- Pattern compilation — turn 3+ successes into deterministic scripts
- Multi-agent delegation with complexity routing

## The Five-Subsystem Framework

Every harness consists of five subsystems. Both skills reason in these terms.

| # | Subsystem | Contains | Key Files |
|---|---|---|---|
| 1 | **Instructions** | Navigation, rules, architecture | `AGENTS.md`, `docs/ARCHITECTURE.md`, `docs/DEVELOPMENT.md` |
| 2 | **State** | Plans-as-tasks, session continuity | `docs/exec-plans/*`, `harness/memory/scenarios/`, `harness/tasks/checkpoints/` |
| 3 | **Verification** | Build, lint, test, e2e pipeline | `scripts/validate.sh`, `scripts/lint-deps.sh` |
| 4 | **Scope** | One-plan-at-a-time, definition of done | Encoded in `AGENTS.md`, enforced by plans in `docs/exec-plans/active/` |
| 5 | **Lifecycle** | Init, handoff, trace, memory | `scripts/validate.sh --init`, `harness/tasks/`, `harness/trace/`, `harness/memory/` |

## Language Support

Six languages are supported out-of-the-box with preset configs:

| Language | Build System | Preset |
|---|---|---|
| **TypeScript / JavaScript** | npm / pnpm / bun / yarn | ✓ |
| **Python** | pip / poetry / uv / pipenv | ✓ |
| **Go** | go mod | ✓ |
| **Rust** | cargo | ✓ |
| **Java** | Maven / Gradle | ✓ |
| **C++** | CMake / Make | ✓ |

Adding a new language is a config change, not a code change. All language-specific commands and patterns live in `harness.config.json` at the project root:

```json
{
  "language": "java",
  "packageManager": "maven",
  "commands": {
    "install": "mvn install -DskipTests -q",
    "build":   "mvn compile -q",
    "test":    "mvn test",
    "typecheck": "mvn compile -q"
  },
  "sourceFiles": { "extensions": ["java"] },
  "imports": { "regex": "^import\\s+([^;]+);", "type": "fqn" },
  "quality": { "debugPattern": "System\\.(out|err)\\.print(ln)?" }
}
```

See [`harness-creator/references/adding-a-language.md`](./harness-creator/references/adding-a-language.md) for the full schema and worked examples (Java Maven + Gradle, C++ CMake + Make, plus Ruby, C#, Swift, Elixir starters).

## The 8-Stage Execution Loop

Every task goes through this loop. Each stage is validated, traced, and remembered.

```
PRE-VALIDATE -> EXECUTE -> VALIDATE -> TRACE -> MEMORY -> COMPILE -> YIELD -> CHECKPOINT
     |                        |          |        |          |                     |
     v                        v          v        v          v                     v
  Layer                   Pipeline    Runs     Three      3+ wins              Resume
  checks                  of 5 gates           types      -> script           from crash
```

## Installation

### Option 1: Symlink into `~/.claude/skills/`

```bash
# Clone the repo somewhere stable
git clone https://github.com/YOUR_USERNAME/oh-my-harness-skills.git ~/projects/oh-my-harness-skills

# Symlink both skills into the user skills directory
ln -s ~/projects/oh-my-harness-skills/harness-creator ~/.claude/skills/harness-creator
ln -s ~/projects/oh-my-harness-skills/harness-executor ~/.claude/skills/harness-executor
```

### Option 2: Copy into a project's `.claude/skills/`

```bash
# Project-scoped installation
mkdir -p /path/to/your-project/.claude/skills
cp -r harness-creator harness-executor /path/to/your-project/.claude/skills/
```

### Option 3: Package and distribute via Claude Plugins

These skills follow the standard skill structure and can be packaged into a plugin for team distribution.

## Usage

### Creating a harness for an existing project

```
User: Use the harness-creator skill on /path/to/my-project
```

Claude Code will:
1. **Phase 1 — Context Gathering**: Run `analyze-project.sh` to detect tech stack and existing harness
2. **Phase 2 — Assessment**: Run `score-maturity.sh` to score all 5 subsystems (1-5)
3. **Phase 3 — Design**: Plan which files to generate based on gaps
4. **Phase 4 — Implementation**: Generate AGENTS.md, docs/, scripts/, harness/ tree
5. **Phase 5 — Verification**: Run `validate-harness.sh` to confirm completeness

### Executing a feature within a harness-equipped project

```
User: Use the harness-executor skill to implement user authentication
```

Claude Code will:
1. Load harness context (AGENTS.md, active plans in `docs/exec-plans/`, latest session memory)
2. Decompose intent into validated steps, classify complexity
3. Write execution plan to `docs/exec-plans/active/plan-{id}.md`
4. Run the 8-stage loop per step with auto-retry on failure
5. Record traces, save memories, write session memory, checkpoint for recovery

### Scoring an existing project

```
User: Score the harness maturity of /path/to/my-project
```

Output:
```
=== Harness Maturity Scorecard ===
Instructions:  3/5  (Full docs hierarchy with startup workflow)
State:         1/5  (No exec-plans or session memory found)
Verification:  2/5  (Basic verification exists)
Scope:         2/5  (Some scope guidance present)
Lifecycle:     1/5  (No validate.sh found)

Overall:       1.8/5
Level:         1 — No effective harness
Bottleneck:    State (1/5)
```

## Directory Structure

```
oh-my-harness-skills/
├── README.md                              <- This file
├── README.zh-CN.md                        <- Chinese documentation
├── harness-creator/
│   ├── SKILL.md                           <- Main skill (5-phase workflow)
│   ├── references/                        <- 5 deep-dive reference docs
│   ├── scripts/                           <- 3 executable helpers
│   └── templates/                         <- 9 file templates
└── harness-executor/
    ├── SKILL.md                           <- Main skill (8-stage loop)
    ├── references/                        <- 4 deep-dive reference docs
    ├── scripts/                           <- 4 executable helpers
    └── templates/                         <- 5 artifact templates
```

**Total: 32 files**

## Generated Project Structure

After running harness-creator on a project, the target looks like this:

```
your-project/
├── AGENTS.md                              <- Navigation (~100 lines)
├── harness.config.json                    <- Language commands + patterns
├── docs/
│   ├── ARCHITECTURE.md                    <- Layer rules
│   ├── DEVELOPMENT.md                     <- Build/test/lint commands
│   ├── PRODUCT_SENSE.md                   <- Business context
│   ├── design-docs/                       <- Per-component design docs
│   └── exec-plans/
│       ├── active/                        <- In-flight plans (== tasks/features)
│       └── completed/                     <- Archived plans
├── scripts/
│   ├── validate.sh                        <- 4-stage pipeline (use --init for first-time setup)
│   ├── lint-deps.sh                       <- Layer checker
│   └── lint-quality.sh                    <- Quality rules
├── harness/
│   ├── tasks/checkpoints/                 <- Step-level recovery state
│   ├── trace/{runs,failures}/             <- Execution traces
│   └── memory/
│       ├── scenarios/                     <- Session narratives + teachings
│       ├── processes/                     <- Successful patterns
│       ├── failures/                      <- Failure analysis
│       └── compiled/                      <- Auto-compiled deterministic scripts
└── .claude/
    └── settings.json                      <- Project-level security
```

Notice there's no `init.sh`, `feature_list.json`, or `progress.md` — their functions are absorbed into purpose-specific locations:

- **Init**: `scripts/validate.sh --init` (installs deps + runs pipeline)
- **Feature tracking**: each plan in `docs/exec-plans/` IS a feature/task
- **Session continuity**: `harness/memory/scenarios/session-{date}.md` (append-only session memories)

## Layered Dependency System

The core architectural constraint enforced by the harness:

```
Layer 0: types/         -> Pure type definitions (no internal deps)
Layer 1: utils/         -> Utility functions (imports Layer 0)
Layer 2: config/        -> Configuration (imports Layers 0-1)
Layer 3: core/services/ -> Business logic (imports Layers 0-2)
Layer 4: api/cli/ui/    -> Interface layer (imports Layers 0-3)
```

**Rule**: Layer N may only import from layers 0..N-1. Violations are caught automatically by `scripts/lint-deps.sh`.

## Self-Improvement Cycle

The harness gets smarter over time:

```
Agent executes -> Validation catches issues -> Failure memory saved
                                                       |
         Failure patterns accumulate -> Suggestions surface:
           - lint-deps failures -> "Update layer rules"
           - build failures -> "Check setup commands"
           - test failures -> "Add pre-test validation"
                                                       |
         Rules updated -> Next agent benefits -> Fewer failures
                                                       |
         3+ consecutive successes -> Pattern compiled to script
                                                       |
         Future agents run script instead of AI inference
```

## When to Use

**Use harness-creator when:**
- Starting a new project that AI agents will work on
- An existing project has unreliable agent behavior (forgotten context, broken tests, scope creep)
- Maturity score < 3 on any subsystem
- Preparing for multi-session agent work

**Use harness-executor when:**
- A project has harness infrastructure already (`AGENTS.md`, `docs/exec-plans/`, `scripts/validate.sh`)
- Implementing features with automatic validation
- Need execution traces and memory for continuous improvement
- Complex tasks benefit from multi-agent delegation

## Requirements

- [Claude Code](https://claude.com/claude-code) CLI installed
- Bash 4.0+ (macOS ships with 3.x — install with `brew install bash` if needed)
- For JSON validation: `python3` or `node` available in PATH

## Credits

- Core concepts from the [Qoder Harness Engineering Guide](https://developer.aliyun.com/article/1724843) by 泛圣伟
- Skill structure follows [Anthropic's Claude Code skill conventions](https://github.com/anthropics/skills)
- Informed by reference implementations in [learn-harness-engineering](https://github.com/)

## License

MIT
