# Session Memory — {{DATE}}

<!--
File: harness/memory/scenarios/session-{{DATE}}.md
Purpose: Narrative summary of what happened this session, so the next session
         (human or agent) can pick up context in 30 seconds.

This file replaces the old progress.md. State that lives elsewhere is NOT duplicated:
  - What changed: see `git log`
  - Current step: see harness/tasks/checkpoints/
  - Plan status: see docs/exec-plans/active/ or completed/
  - Success/failure patterns: see harness/memory/processes/ or failures/
-->

## What I worked on

**Plan**: [{{PLAN_ID}}](../../../docs/exec-plans/active/plan-{{PLAN_ID}}.md) — {{PLAN_TITLE}}
**Outcome**: {{OUTCOME}}  <!-- completed | in-progress | blocked -->

## One-paragraph narrative

<!-- The single most important section. Tell the story of the session in 3-5 sentences.
     What was the goal? What worked? What surprised you? What's the cliff-hanger? -->

{{NARRATIVE}}

## Next session should

1. {{NEXT_ACTION_1}}
2. {{NEXT_ACTION_2}}

## Context that would be painful to re-derive

<!-- Non-obvious things the next agent should know but can't easily find.
     If it's findable via grep or git log, DO NOT put it here.
     If it's a decision, put it in a separate scenario memory instead. -->

- {{NON_OBVIOUS_1}}
- {{NON_OBVIOUS_2}}

## Unresolved

<!-- Things I hit but didn't resolve. -->

- [ ] {{UNRESOLVED_1}}
- [ ] {{UNRESOLVED_2}}
