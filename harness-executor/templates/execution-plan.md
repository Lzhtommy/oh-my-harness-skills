# Execution Plan: {{PLAN_TITLE}}

- **ID**: {{PLAN_ID}}
- **Created**: {{CREATED_AT}}
- **Intent**: {{USER_INTENT}}
- **Status**: active
- **Approved**: Pending

## Complexity Assessment

- **Level**: {{COMPLEXITY_LEVEL}}
- **Approach**: {{APPROACH}}
- **Model**: {{MODEL}}

## Steps

### step-001: {{STEP_1_DESCRIPTION}}

- **Status**: pending
- **Commands**:
  - `{{COMMAND_1}}`
- **Validation Gates**:
  - build (required): `{{BUILD_CMD}}`
  - lint-deps (required): `{{LINT_DEPS_CMD}}`
  - lint-quality (optional): `{{LINT_QUALITY_CMD}}`
  - test (required): `{{TEST_CMD}}`

### step-002: {{STEP_2_DESCRIPTION}}

- **Status**: pending
- **Commands**:
  - `{{COMMAND_2}}`
- **Validation Gates**:
  - build (required): `{{BUILD_CMD}}`
  - lint-deps (required): `{{LINT_DEPS_CMD}}`
  - test (required): `{{TEST_CMD}}`

## Notes

{{NOTES}}
