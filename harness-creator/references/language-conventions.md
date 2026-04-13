# Language Conventions

This file documents how harness-creator detects and configures each language. All language-specific info lives in `harness.config.json` (see [adding-a-language.md](adding-a-language.md) for the schema).

## Language Detection

The harness-creator detects the primary language and package manager from project root files:

| Language | Detected by | Package managers |
|---|---|---|
| TypeScript/JS | package.json + tsconfig.json | npm (package-lock.json), pnpm (pnpm-lock.yaml), bun (bun.lockb), yarn (yarn.lock) |
| Python | pyproject.toml / requirements.txt | pip, poetry (poetry.lock), uv (uv.lock), pipenv (Pipfile.lock) |
| Go | go.mod | go mod |
| Rust | Cargo.toml | cargo |
| Java | pom.xml / build.gradle / build.gradle.kts | maven (mvnw, pom.xml), gradle (gradlew, build.gradle) |
| C++ | CMakeLists.txt / Makefile (with .cpp/.cc/.cxx sources) | cmake + make/ninja, make, bazel (BUILD/WORKSPACE files) |

Detection priority: if multiple indicators are present, use the one with the most specific lock file. If tsconfig.json exists alongside package.json, treat as TypeScript (not plain JS).

## TypeScript / JavaScript

### validate.sh --init commands

```bash
npm install          # or pnpm install / bun install / yarn install
npm run build        # typecheck + compile
npm test             # verify tests pass
```

### Import regex for lint-deps

```
import .* from ['"](.+)['"]
require\(['"](.+)['"]\)
```

### Source directory to layer mapping

| Directory | Layer |
|---|---|
| src/types/ | 0 |
| src/utils/ or src/lib/ | 1 |
| src/config/ | 2 |
| src/core/ or src/services/ | 3 |
| src/api/ or src/cli/ or src/ui/ or src/components/ | 4 |

### Gotchas

- **Path aliases** (e.g., `@/utils/foo`) break simple regex matching. lint-deps.sh must resolve tsconfig.json `paths` before layer resolution. Prefer relative imports in harness-managed projects.
- **Barrel exports** (`index.ts` re-exports) can mask layer violations. A `utils/index.ts` that re-exports from `core/` is a hidden Layer 1 -> Layer 3 violation.
- **Dynamic imports** (`import()`) are not caught by the standard regex. Add a separate pattern if the project uses code splitting.

## Python

### validate.sh --init commands

```bash
python -m venv .venv && source .venv/bin/activate    # or poetry install / uv sync
pip install -e ".[dev]"                                # or poetry install / uv pip install -e .
python -m build                                        # verify build
pytest                                                 # verify tests pass
```

### Import regex for lint-deps

```
from (\S+) import
import (\S+)
```

### Source directory to layer mapping

| Directory | Layer |
|---|---|
| src/types/ or models/ | 0 |
| src/utils/ or src/helpers/ | 1 |
| src/config/ or src/settings/ | 2 |
| src/core/ or src/services/ | 3 |
| src/api/ or src/cli/ or src/ui/ | 4 |

### Gotchas

- **Relative imports** (`from .utils import foo`) need path resolution relative to the importing file's location before layer mapping.
- **`__init__.py` re-exports** can mask violations the same way TypeScript barrel exports do.
- **Namespace packages** (no `__init__.py`) may cause import resolution failures in lint-deps. Prefer explicit packages.

## Go

### validate.sh --init commands

```bash
go mod download
go build ./...
go test ./...
```

### Import regex for lint-deps

```
"module/path/(.+)"
```

Where `module/path` is the module path from go.mod. Only internal imports (matching the module path) are checked for layer violations.

### Source directory to layer mapping

| Directory | Layer |
|---|---|
| internal/types/ or pkg/types/ | 0 |
| internal/utils/ or pkg/utils/ | 1 |
| internal/config/ | 2 |
| internal/core/ or internal/services/ | 3 |
| cmd/ or internal/api/ or internal/handler/ | 4 |

### Gotchas

- **`internal/` vs `pkg/`**: Go enforces `internal/` visibility at the compiler level. Layer rules apply within `internal/` regardless.
- **Interface satisfaction**: Go interfaces are implicit. A Layer 1 utility implementing a Layer 3 service interface is not an import violation, but may indicate a design issue.

## Rust

### validate.sh --init commands

```bash
cargo build
cargo test
cargo clippy -- -D warnings
```

### Import regex for lint-deps

```
use crate::(\S+)
mod (\S+)
```

### Source directory to layer mapping

| Directory | Layer |
|---|---|
| src/types/ or src/models/ | 0 |
| src/utils/ | 1 |
| src/config/ | 2 |
| src/core/ or src/services/ | 3 |
| src/api/ or src/cli/ or src/bin/ | 4 |

### Gotchas

- **`mod.rs` and `lib.rs`** re-exports can mask layer violations. Check the actual `use` paths, not just the module declarations.
- **Feature flags** may conditionally include imports. lint-deps should scan all feature combinations or at minimum the default features.

## Java

### Detection

- **pom.xml** at project root indicates Maven
- **build.gradle** or **build.gradle.kts** at project root indicates Gradle
- Multi-module Maven: parent pom.xml with `<modules>` section
- Multi-module Gradle: settings.gradle with `include` directives

### Package manager variants

| Variant | Detected by | Install command |
|---|---|---|
| Maven | pom.xml, mvnw | `mvn dependency:resolve` (or `./mvnw dependency:resolve`) |
| Gradle | build.gradle, gradlew | `gradle dependencies` (or `./gradlew dependencies`) |

### Commands

| Action | Maven | Gradle |
|---|---|---|
| Install deps | `mvn dependency:resolve` | `./gradlew dependencies` |
| Build | `mvn compile` | `./gradlew build` |
| Test | `mvn test` | `./gradlew test` |
| Type check | `mvn compile` (compiler does type checking) | `./gradlew compileJava` |

### Import regex for lint-deps

```
^import\s+([^;]+);
```

Fully-qualified class names map to directories via the standard `src/main/java/` convention. Strip the class name (last segment) to get the package path, then map to layer.

### Source directory to layer mapping

| Directory | Layer |
|---|---|
| src/main/java/**/model/ or src/main/java/**/dto/ | 0 |
| src/main/java/**/util/ or src/main/java/**/common/ | 1 |
| src/main/java/**/config/ | 2 |
| src/main/java/**/service/ or src/main/java/**/core/ | 3 |
| src/main/java/**/controller/ or src/main/java/**/api/ or src/main/java/**/cli/ | 4 |

### Gotchas

- **Wildcard imports** (`import java.util.*`) obscure which classes are actually used. lint-deps should flag wildcard imports as unresolvable and recommend explicit imports.
- **Static imports** (`import static ...`) follow the same layer rules but use a different regex prefix.
- **Maven wrapper** (`mvnw`) and **Gradle wrapper** (`gradlew`) should be preferred over global installs when the wrapper scripts exist. Check for `mvnw`/`gradlew` before falling back to `mvn`/`gradle`.
- **Annotation processors** may generate source files in `target/generated-sources/`; these should be excluded from lint-deps scanning.
- **Multi-module projects** need per-module layer mapping, similar to monorepo handling.

## C++

### Detection

- **CMakeLists.txt** at project root indicates a CMake project
- **Makefile** with `.cpp`/`.cc`/`.cxx` source references indicates a Make-based project
- **BUILD** or **WORKSPACE** files indicate Bazel
- **meson.build** indicates Meson

### Package manager variants

| Variant | Detected by | Install command |
|---|---|---|
| CMake + make | CMakeLists.txt | `cmake -B build && cmake --build build` |
| CMake + ninja | CMakeLists.txt + ninja available | `cmake -B build -G Ninja && cmake --build build` |
| Make | Makefile (no CMakeLists.txt) | `make` |
| Bazel | BUILD, WORKSPACE | `bazel build //...` |

### Commands

| Action | CMake | Make | Bazel |
|---|---|---|---|
| Build | `cmake --build build` | `make` | `bazel build //...` |
| Test | `cd build && ctest` | `make test` | `bazel test //...` |
| Clean | `cmake --build build --target clean` | `make clean` | `bazel clean` |

### Import regex for lint-deps

```
#include\s+[<"]([^>"]+)[>"]
```

Headers using `<>` are typically system/third-party; headers using `""` are project-local. Only project-local includes (matching project source paths) are checked for layer violations.

### Source directory to layer mapping

| Directory | Layer |
|---|---|
| include/types/ or src/types/ | 0 |
| include/utils/ or src/utils/ | 1 |
| include/config/ or src/config/ | 2 |
| src/core/ or src/services/ | 3 |
| src/api/ or src/cli/ or src/main/ | 4 |

### Gotchas

- **Header vs source separation**: C++ typically splits declarations (`.h`/`.hpp` in `include/`) from definitions (`.cpp` in `src/`). Both must be considered for layer mapping. A header in `include/utils/` paired with `src/utils/` is Layer 1.
- **Forward declarations** can avoid `#include` and thus evade lint-deps. Acceptable for reducing compile-time coupling, but the actual definition must still respect layers.
- **Template implementations in headers**: Template code lives entirely in headers. A header with a template that internally includes a higher-layer header is a violation even though it compiles.
- **Precompiled headers** (PCH) aggregate many includes into one; lint-deps should scan the PCH source file, not the generated binary.
- **Build system diversity**: C++ lacks a universal package manager. Dependency management may use vcpkg, Conan, or manual vendoring. The `harness.config.json` install command should match whatever the project uses.

## Cross-reference

For adding new languages beyond the six documented here (e.g., Ruby, C#, Swift, Elixir), see [adding-a-language.md](adding-a-language.md), which provides the full config schema, starter templates, and a step-by-step walkthrough using Java and C++ as examples.

## Monorepo Detection

| Indicator | Type |
|---|---|
| lerna.json | Lerna |
| nx.json | Nx |
| turbo.json | Turborepo |
| pnpm-workspace.yaml | pnpm workspace |
| Cargo.toml [workspace] | Cargo workspace |
| go.work | Go workspace |

## Monorepo Handling

- Each package/crate/module gets its own layer mapping relative to its root.
- Shared types belong in a dedicated workspace package (e.g., `packages/types/`, `crates/common/`), mapped to Layer 0 workspace-wide.
- Cross-package imports are treated as Layer 0 (types package) or Layer 1 (shared utils package). A package importing another package's internal service is a violation.
- lint-deps.sh iterates over each package and applies layer rules within that package, plus cross-package rules at the workspace level.
