# Layered Dependency System (Layers 0-4)

## Problem Statement

Unconstrained imports cause architectural rot. When any file can import any other file, you get:

- Circular dependencies that break builds and confuse agents
- God modules that accumulate unrelated responsibilities
- Hidden coupling that makes changes cascade unpredictably
- Agents importing deep internals instead of stable interfaces

The layered dependency system prevents this by enforcing a single rule: **Layer N may only import from layers < N.** This is checkable by static analysis, requires no runtime overhead, and teaches agents correct architecture through lint feedback.

## The Five Layers

### Layer 0: `types/`

Pure type definitions. No runtime imports, no side effects, no function bodies. This layer defines the shared vocabulary of the project.

- Contains: interfaces, type aliases, enums, constants, schemas
- May import: nothing
- Examples: `types/feature.ts`, `types/config.py`, `types/models.go`

### Layer 1: `utils/`

Utility functions with no business logic. Stateless, deterministic, easily testable.

- Contains: string helpers, date formatters, validators, parsers
- May import: Layer 0 only
- Examples: `utils/format.ts`, `utils/hash.py`, `utils/strings.go`

### Layer 2: `config/`

Configuration loading, environment resolution, and default values. Reads external state but contains no business logic.

- Contains: config loaders, environment adapters, feature flags, default values
- May import: Layers 0-1
- Examples: `config/settings.ts`, `config/env.py`, `config/flags.go`

### Layer 3: `core/services/`

Business logic and domain services. The heart of the application.

- Contains: service classes, domain logic, orchestration, state machines
- May import: Layers 0-2
- Examples: `core/services/auth.ts`, `core/services/billing.py`, `core/engine.go`

### Layer 4: `api/cli/ui/`

Interface layer. Entry points that wire everything together and expose functionality to the outside world.

- Contains: HTTP handlers, CLI commands, UI components, middleware
- May import: Layers 0-3
- Examples: `api/routes.ts`, `cli/main.py`, `ui/App.tsx`, `cmd/server.go`

## Core Rule

**Layer N may only import from layers < N.** No exceptions. No "just this once."

- Layer 0 imports nothing from the project
- Layer 1 imports only from Layer 0
- Layer 2 imports from Layers 0 and 1
- Layer 3 imports from Layers 0, 1, and 2
- Layer 4 imports from Layers 0, 1, 2, and 3
- Same-layer imports are allowed (a util can import another util)

## Per-Language Import Patterns

`lint-deps.sh` scans source files using these regex patterns to extract imports:

### TypeScript / JavaScript

```
import .* from ['"](.+)['"]
require\(['"](.+)['"]\)
```

### Python

```
from (\S+) import
import (\S+)
```

### Go

```
import "(.+)"
import \([\s]*"(.+)"
```

### Rust

```
use crate::(\S+)
mod (\S+)
```

## How lint-deps.sh Works

1. **Walk source files** in the project, skipping `node_modules`, `vendor`, `target`, `__pycache__`, and other build directories.
2. **Extract imports** from each file using the language-appropriate regex patterns above.
3. **Resolve each import to a layer** by matching the import path against the layer directory mapping (e.g., `types/` = Layer 0, `utils/` = Layer 1).
4. **Determine the source file's layer** from its own path.
5. **Flag violations** where the imported layer >= the source file's layer (excluding same-layer imports).
6. **Output a clear message** per violation: file path, line number, the offending import, the source layer, the target layer, and why it is illegal.

Exit code 0 = no violations. Exit code 1 = violations found.

## Common Violations and Fixes

**Violation 1: Service imports a route handler**
`core/services/user.ts` imports `api/middleware/auth.ts` (Layer 3 importing Layer 4).
Fix: Extract the auth logic into `core/services/auth.ts` (Layer 3) and have both the service and the middleware use it.

**Violation 2: Utility imports config**
`utils/logger.ts` imports `config/settings.ts` (Layer 1 importing Layer 2).
Fix: Make the logger accept a config object as a parameter instead of importing it directly. Wire the config at the Layer 4 entry point.

**Violation 3: Type file imports a utility**
`types/validation.ts` imports `utils/regex.ts` (Layer 0 importing Layer 1).
Fix: Move runtime validation logic to `utils/validation.ts`. Keep `types/validation.ts` as pure type definitions only.

**Violation 4: Config imports a service**
`config/defaults.py` imports `core/services/feature_flags.py` (Layer 2 importing Layer 3).
Fix: Have the config module export static defaults. Let the service layer merge those defaults with dynamic feature flag state.

## When to Customize Layers

The 5-layer model fits most projects. Customize when:

- **Adding Layer 5 (infrastructure/deployment):** For Terraform, Docker configs, CI pipelines that import app config. Layer 5 can import all other layers.
- **Splitting Layer 3:** Large domains may need `core/domain/` (pure domain models, Layer 3a) and `core/services/` (orchestration, Layer 3b where 3b can import 3a but not vice versa).
- **Collapsing layers:** Small projects may merge Layers 0-1 (types + utils) or Layers 2-3 (config + services) if the distinction adds no value.

To customize, edit the `LAYER_MAP` variable in `lint-deps.sh` to add, remove, or remap directory-to-layer assignments.
