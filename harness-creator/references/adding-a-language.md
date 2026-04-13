# Adding a New Language

The harness skills originally hardcoded language-specific logic in `case "$LANG"` statements
across four shell files (`validate.sh`, `lint-deps.sh`, `lint-quality.sh`, `run-validation.sh`).
That approach was refactored to be fully config-driven. All language-specific information now
lives in a single `harness.config.json` at the project root. Adding a new language means
writing one config file -- no code changes required.

---

## Config Schema

Place `harness.config.json` at the **project root** (same directory as `AGENTS.md`), not
inside `harness/`.

```json
{
  "language": "name-of-language",
  "packageManager": "build-tool-name",
  "commands": {
    "install": "command to install dependencies",
    "build":   "command to compile",
    "test":    "command to run tests",
    "typecheck": "command to type-check (can be same as build)"
  },
  "sourceFiles": {
    "extensions":  ["list", "of", "file", "extensions"],
    "excludeDirs": ["dirs", "to", "skip"]
  },
  "imports": {
    "regex": "regex capturing import statements",
    "type":  "fqn | path | module | relative-or-package"
  },
  "quality": {
    "debugPattern": "regex matching debug-print statements",
    "maxFileLines":  300,
    "maxTodoFiles":  20,
    "warnTodoFiles": 10
  }
}
```

### Field reference

| Field | Purpose |
|---|---|
| `language` | Canonical lowercase name (e.g. `java`, `cpp`, `ruby`). Used in log messages. |
| `packageManager` | Build tool name (e.g. `maven`, `gradle`, `cmake`). Informational and used for auto-detection. |
| `commands.install` | Installs dependencies / resolves packages. |
| `commands.build` | Compiles source. Should fail on compile errors. |
| `commands.test` | Runs the test suite. |
| `commands.typecheck` | Runs static type checking. Often the same as `build` for compiled languages. |
| `sourceFiles.extensions` | File extensions to scan (without the dot). |
| `sourceFiles.excludeDirs` | Directories to skip during scanning (build output, VCS, IDE). |
| `imports.regex` | POSIX extended regex (`grep -E`) that captures import statements. Capture group 1 (or 2) should contain the imported module/path. |
| `imports.type` | One of: `fqn` (Java, Go), `path` (C++, Rust), `module` (Python, Ruby), `relative-or-package` (TypeScript/JavaScript). |
| `quality.debugPattern` | Regex matching debug-print statements that should be flagged. |
| `quality.maxFileLines` | Hard limit on lines per source file (default 300). |
| `quality.maxTodoFiles` | Maximum number of files containing TODOs before the gate fails (default 20). |
| `quality.warnTodoFiles` | Threshold for a warning about TODOs (default 10). |

---

## Worked Example 1: Java with Maven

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
  "sourceFiles": {
    "extensions":  ["java"],
    "excludeDirs": ["target", ".git", ".idea", "build"]
  },
  "imports": {
    "regex": "^import\\s+(static\\s+)?([^;]+);",
    "type":  "fqn"
  },
  "quality": {
    "debugPattern": "System\\.(out|err)\\.print(ln)?",
    "maxFileLines": 300
  }
}
```

**Layer mapping tip:** In `docs/ARCHITECTURE.md`, use patterns like
`src/main/java/com/company/types/**` for Layer 0, `src/main/java/com/company/service/**`
for Layer 1, etc.

## Worked Example 2: Java with Gradle

Only the `commands` and `packageManager` sections change:

```json
{
  "language": "java",
  "packageManager": "gradle",
  "commands": {
    "install": "./gradlew dependencies --refresh-dependencies",
    "build":   "./gradlew build -x test",
    "test":    "./gradlew test",
    "typecheck": "./gradlew compileJava"
  }
}
```

Everything else (`sourceFiles`, `imports`, `quality`) is the same as the Maven example.

## Worked Example 3: C++ with CMake

```json
{
  "language": "cpp",
  "packageManager": "cmake",
  "commands": {
    "install": "cmake -B build -DCMAKE_BUILD_TYPE=Debug",
    "build":   "cmake --build build --parallel",
    "test":    "cd build && ctest --output-on-failure",
    "typecheck": "cmake --build build --target all"
  },
  "sourceFiles": {
    "extensions":  ["cpp", "cc", "cxx", "c", "h", "hpp", "hxx"],
    "excludeDirs": ["build", "cmake-build-debug", ".git", "_deps"]
  },
  "imports": {
    "regex": "#include\\s+[<\"]([^>\"]+)[>\"]",
    "type":  "path"
  },
  "quality": {
    "debugPattern": "std::cout|std::cerr|printf\\(|fprintf\\(",
    "maxFileLines": 500
  }
}
```

**Layer mapping tip:** Use patterns like `include/types/**` or `src/types/**` for Layer 0.
Header files can be included in the layer pattern since they are often co-located with
their implementations.

## Worked Example 4: C++ with Make

Same as CMake except `packageManager` and `commands`:

```json
{
  "packageManager": "make",
  "commands": {
    "install": "echo 'No install step (Make-based project)'",
    "build":   "make -j",
    "test":    "make test",
    "typecheck": "make"
  }
}
```

---

## Step-by-Step: Adding a New Language

1. **Identify project markers.** What file indicates this language/build tool? (e.g. `pom.xml`
   for Maven, `CMakeLists.txt` for CMake). If you want auto-detection, add the marker to
   `harness-creator/scripts/analyze-project.sh` in a separate PR.

2. **Determine the four commands.** What do `install`, `build`, `test`, and `typecheck` look
   like in this ecosystem?

3. **List source file extensions.** e.g. `.py` for Python, `.rb` for Ruby, `.cpp`/`.h` for C++.

4. **Write the import regex.** Find the pattern your language uses for imports.
   - Capture group 1 (or 2 if there is alternation) should contain the imported module/path.
   - Use POSIX extended regex syntax (what `grep -E` understands).

5. **Choose an import type:**
   - `fqn` -- Fully qualified name (Java, Go): `com.company.util.Foo`
   - `path` -- File path (C++, Rust): `../types/user.h`
   - `module` -- Language module (Python, Ruby): `mypackage.submodule`
   - `relative-or-package` -- Either (TypeScript/JavaScript)

6. **Pick a debug pattern.** What is the idiomatic "print to stdout/stderr" statement?

7. **Write the config.** Fill in `harness.config.json` with the values from steps 1-6.

8. **Validate.** Run `./scripts/validate.sh`. If it executes without "No build command
   configured" messages, the config is being read correctly.

---

## Testing Your Config

```bash
# Quick sanity check -- should print your configured values
python3 -c "import json; print(json.dumps(json.load(open('harness.config.json')), indent=2))"

# Run the full pipeline
./scripts/validate.sh
```

If a gate fails with the wrong command, check:
- JSON is valid (no trailing commas).
- Keys are spelled exactly as in the schema (`commands.build`, not `build_cmd`).
- Regex escapes are double-escaped in JSON strings (`\\s` not `\s`).

---

## Starter Templates for Other Languages

### Ruby

```json
{
  "language": "ruby",
  "packageManager": "bundler",
  "commands": {
    "install": "bundle install",
    "build":   "echo 'No build step'",
    "test":    "bundle exec rspec",
    "typecheck": "bundle exec sorbet tc 2>/dev/null || echo 'No Sorbet'"
  },
  "sourceFiles": { "extensions": ["rb"] },
  "imports": { "regex": "^require\\s+['\"]([^'\"]+)['\"]", "type": "module" },
  "quality": { "debugPattern": "puts\\s|p\\s|pp\\s" }
}
```

### C# / .NET

```json
{
  "language": "csharp",
  "packageManager": "dotnet",
  "commands": {
    "install": "dotnet restore",
    "build":   "dotnet build --no-restore",
    "test":    "dotnet test --no-build",
    "typecheck": "dotnet build --no-restore"
  },
  "sourceFiles": { "extensions": ["cs"] },
  "imports": { "regex": "^using\\s+([^;]+);", "type": "fqn" },
  "quality": { "debugPattern": "Console\\.(WriteLine|Write|Error\\.WriteLine)" }
}
```

### Swift

```json
{
  "language": "swift",
  "packageManager": "spm",
  "commands": {
    "install": "swift package resolve",
    "build":   "swift build",
    "test":    "swift test",
    "typecheck": "swift build"
  },
  "sourceFiles": { "extensions": ["swift"] },
  "imports": { "regex": "^import\\s+(\\S+)", "type": "module" },
  "quality": { "debugPattern": "print\\(|debugPrint\\(" }
}
```

### Elixir

```json
{
  "language": "elixir",
  "packageManager": "mix",
  "commands": {
    "install": "mix deps.get",
    "build":   "mix compile",
    "test":    "mix test",
    "typecheck": "mix dialyzer"
  },
  "sourceFiles": { "extensions": ["ex", "exs"] },
  "imports": { "regex": "^\\s*(alias|import|use|require)\\s+(\\S+)", "type": "module" },
  "quality": { "debugPattern": "IO\\.(puts|inspect|write)" }
}
```

---

## Notes

- If `harness.config.json` is missing, the scripts fall back to auto-detecting
  TypeScript, Python, Go, and Rust via lockfiles. For any other language the config
  file is **required**.
- You can copy the full preset JSON from
  `harness-creator/templates/harness.config.json.tmpl`, which bundles all 6 supported
  languages under `_presets`.
