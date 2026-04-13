# Multi-Agent Delegation Reference

How and when to split work across agents.

---

## Complexity Routing

| Complexity | Signal | Approach | Model |
|---|---|---|---|
| Trivial | Single file, rename/typo | Direct execution | haiku |
| Standard | 2-5 files, same layer | Sequential execution | sonnet |
| Complex | Multiple layers involved | Sub-agent delegation | opus |
| Risky | Logic bugs, behavioral changes | Sub-agent + worktree | opus |

Use the simplest approach that fits. Over-delegation wastes tokens and adds latency.

---

## Three Delegation Patterns

### 1. Coordinator (Safest)

One coordinator agent plans and delegates. Sub-agents execute. The coordinator synthesizes results.

- Best for: most complex tasks, multi-layer changes, anything requiring architectural awareness.
- The coordinator maintains the overall plan and validates the combined result.

### 2. Fork (Fastest)

Parallel sub-agents for independent subtasks. All children report back to a single parent.

- Best for: independent changes across different modules (e.g., add logging to 3 separate services).
- **Rule:** Single-level only. Children must NOT fork further. Recursive forking creates chaos.

### 3. Swarm (Flat)

Flat roster of agents sharing a task list. Each agent picks the next available task.

- Best for: many similar, independent tasks (e.g., migrate 20 files from one pattern to another).
- All agents operate at the same level with no hierarchy.

---

## Coordinator Pattern in Detail

### Phase 1: Research

The coordinator reads context:
- `AGENTS.md` -- navigation map and rules
- `docs/ARCHITECTURE.md` -- layer definitions and boundaries
- `docs/exec-plans/active/*.md` -- current plan states
- Relevant source files for the task

### Phase 2: Decompose

The coordinator breaks the task into subtasks:
- Each subtask targets a specific set of files within a specific layer.
- Subtasks have explicit dependencies (which must complete before which).
- Independent subtasks can run in parallel via the Fork pattern.

### Phase 3: Delegate

The coordinator sends each subtask to a sub-agent with a precise spec (see prompt template below). The spec includes everything the sub-agent needs -- no ambiguity, no "figure it out."

### Phase 4: Synthesize

The coordinator:
- Collects results from all sub-agents
- Runs full validation pipeline on the combined result
- Updates state (checkpoints, memory, execution plans)
- Reports to the user

**Rule:** The coordinator NEVER edits source code. If you are writing code, you should be delegating instead.

---

## Sub-Agent Prompt Template

```
## Context
{Relevant files, layer constraints, existing patterns from coordinator's research}

## Your Role
{Specific task: "Implement X in file Y following pattern Z"}

## Constraints
- Layer boundaries: {which layers this agent can touch}
- Protected files: {list of files NOT to modify}
- Run validation: ./scripts/validate.sh before returning
- Scope: {specific files/directories to stay within}

## Tools Available
Read, Grep, Glob, Edit, Write, Bash

## Deliverable
{Exact output expected: "List of modified files + validate.sh output"}
```

Every field must be filled in. An incomplete spec leads to wasted work.

---

## Tool Filtering by Role

Different agent roles get different tool sets to enforce separation of concerns.

| Role | Tools | Access Level |
|---|---|---|
| Researcher | Read, Grep, Glob, WebFetch | Read-only |
| Implementer | Read, Grep, Glob, Edit, Write, Bash | Full access |
| Reviewer | Read, Grep, Glob | Read-only |

- Researchers gather information but cannot modify code.
- Implementers do the actual work.
- Reviewers check the result. Use a different model than the implementer to avoid shared blind spots.

---

## Git Worktree Isolation

For risky changes, sub-agents work in a temporary Git worktree.

**Flow:**
1. Create a worktree branch from the current HEAD.
2. Sub-agent operates entirely within the worktree directory.
3. Validation runs inside the worktree.
4. If all gates pass: merge the worktree branch back.
5. If any required gate fails: discard the worktree. No damage to the main branch.
6. Worktree is cleaned up automatically after merge or discard.

**When to use:**
- Refactoring that touches core modules
- Changes to shared interfaces or types
- Anything where a failed attempt could leave the repo in a broken state

---

## Cross-Model Review

Use a different model for review than for implementation.

- Implementation with sonnet -> review with opus (catches deeper issues)
- Implementation with opus -> review with sonnet (catches obvious oversights the implementer missed)

The reviewer checks:
- Logic correctness and edge cases
- Architecture consistency (layer boundaries respected)
- Test coverage for new code paths
- No regressions in existing behavior

---

## Anti-Patterns

### "Based on your findings, fix the bug"

Vague delegation pushes synthesis onto the sub-agent. The coordinator must do the analysis and provide a specific fix strategy.

**Instead:** "The bug is in `src/services/auth.ts:45` where the token expiry check uses `<` instead of `<=`. Change the comparison operator and add a test case for the boundary condition."

### Recursive Forking

Sub-agents spawning their own sub-agents creates uncontrollable depth, duplicated work, and context loss.

**Instead:** The coordinator decomposes everything upfront. Sub-agents execute leaf tasks only.

### Full Context Dump

Sending the entire conversation to a sub-agent wastes tokens and confuses the agent with irrelevant context.

**Instead:** Extract only the relevant facts and put them in the Context section of the prompt template.

### Coordinator Editing Code

If the coordinator is writing source code on a complex task, the delegation has failed.

**Instead:** The coordinator plans, delegates, and synthesizes. It edits only harness state files (plans, checkpoints, `harness/memory/scenarios/session-{date}.md`).

---

## Quick Reference

```
Trivial  -> Direct edit, haiku
Standard -> Sequential, sonnet
Complex  -> Coordinator + sub-agents, opus
Risky    -> Coordinator + sub-agents + worktree, opus
```
