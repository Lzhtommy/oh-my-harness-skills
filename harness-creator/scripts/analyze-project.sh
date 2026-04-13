#!/bin/bash
# ============================================================
# Project Analyzer for Harness Creator
# Detects tech stack, existing harness, and project shape
# Usage: analyze-project.sh [TARGET_DIR]
# ============================================================

TARGET="${1:-.}"

if [ ! -d "$TARGET" ]; then
  echo "ERROR: Directory not found: $TARGET"
  exit 1
fi

TARGET="$(cd "$TARGET" && pwd)"

echo "=== Project Analysis: $TARGET ==="
echo ""

# --- Tech Stack Detection ---
echo "== Tech Stack =="

LANG="unknown"
PKG_MANAGER="unknown"
TEST_FRAMEWORK="unknown"
TYPE_CHECKER="unknown"

# Node.js / TypeScript
if [ -f "$TARGET/package.json" ]; then
  LANG="typescript"
  [ -f "$TARGET/tsconfig.json" ] || LANG="javascript"

  # Package manager
  PKG_MANAGER="npm"
  [ -f "$TARGET/pnpm-lock.yaml" ] && PKG_MANAGER="pnpm"
  [ -f "$TARGET/bun.lockb" ] && PKG_MANAGER="bun"
  [ -f "$TARGET/yarn.lock" ] && PKG_MANAGER="yarn"

  # Test framework (check package.json devDependencies)
  if grep -q '"vitest"' "$TARGET/package.json" 2>/dev/null; then
    TEST_FRAMEWORK="vitest"
  elif grep -q '"jest"' "$TARGET/package.json" 2>/dev/null; then
    TEST_FRAMEWORK="jest"
  elif grep -q '"mocha"' "$TARGET/package.json" 2>/dev/null; then
    TEST_FRAMEWORK="mocha"
  fi

  # Type checker
  if [ "$LANG" = "typescript" ]; then
    TYPE_CHECKER="tsc"
  fi
fi

# Python
if [ -f "$TARGET/pyproject.toml" ] || [ -f "$TARGET/requirements.txt" ] || [ -f "$TARGET/setup.py" ]; then
  LANG="python"
  PKG_MANAGER="pip"
  [ -f "$TARGET/poetry.lock" ] && PKG_MANAGER="poetry"
  [ -f "$TARGET/uv.lock" ] && PKG_MANAGER="uv"
  [ -f "$TARGET/Pipfile.lock" ] && PKG_MANAGER="pipenv"

  TEST_FRAMEWORK="pytest"
  TYPE_CHECKER="mypy"
  command -v pyright >/dev/null 2>&1 && TYPE_CHECKER="pyright"
fi

# Go
if [ -f "$TARGET/go.mod" ]; then
  LANG="go"
  PKG_MANAGER="go mod"
  TEST_FRAMEWORK="go test"
  TYPE_CHECKER="go vet"
fi

# Rust
if [ -f "$TARGET/Cargo.toml" ]; then
  LANG="rust"
  PKG_MANAGER="cargo"
  TEST_FRAMEWORK="cargo test"
  TYPE_CHECKER="cargo check"
fi

# Java
if [ -f "$TARGET/pom.xml" ] || [ -f "$TARGET/build.gradle" ] || [ -f "$TARGET/build.gradle.kts" ] || [ -f "$TARGET/settings.gradle" ]; then
  LANG="java"
  PKG_MANAGER="maven"
  [ -f "$TARGET/build.gradle" ] || [ -f "$TARGET/build.gradle.kts" ] && PKG_MANAGER="gradle"
  TEST_FRAMEWORK="junit"
  [ "$PKG_MANAGER" = "gradle" ] && TEST_FRAMEWORK="gradle test" || TEST_FRAMEWORK="mvn test"
  TYPE_CHECKER="javac"
fi

# C++
if [ -f "$TARGET/CMakeLists.txt" ] || [ -f "$TARGET/Makefile" ] && (ls "$TARGET"/*.cpp "$TARGET"/*.cc "$TARGET"/*.cxx "$TARGET"/src/*.cpp 2>/dev/null | head -1 >/dev/null); then
  LANG="cpp"
  PKG_MANAGER="cmake"
  [ ! -f "$TARGET/CMakeLists.txt" ] && [ -f "$TARGET/Makefile" ] && PKG_MANAGER="make"
  [ -f "$TARGET/conanfile.txt" ] || [ -f "$TARGET/conanfile.py" ] && PKG_MANAGER="conan"
  [ -f "$TARGET/vcpkg.json" ] && PKG_MANAGER="vcpkg"
  TEST_FRAMEWORK="ctest"
  [ "$PKG_MANAGER" = "make" ] && TEST_FRAMEWORK="make test"
  TYPE_CHECKER="compiler"
fi

echo "Language: $LANG"
echo "Package Manager: $PKG_MANAGER"
echo "Test Framework: $TEST_FRAMEWORK"
echo "Type Checker: $TYPE_CHECKER"

# --- Existing Harness Inventory ---
echo ""
echo "== Existing Harness =="

check_file() {
  local file="$1"
  local label="$2"
  if [ -f "$TARGET/$file" ]; then
    local lines
    lines=$(wc -l < "$TARGET/$file" 2>/dev/null | tr -d ' ')
    echo "$label: FOUND ($lines lines)"
  elif [ -d "$TARGET/$file" ]; then
    echo "$label: FOUND (directory)"
  else
    echo "$label: MISSING"
  fi
}

check_file "AGENTS.md" "AGENTS.md"
check_file "CLAUDE.md" "CLAUDE.md"
check_file "docs/exec-plans/active" "docs/exec-plans/active/"
check_file "docs/exec-plans/completed" "docs/exec-plans/completed/"
check_file "docs/ARCHITECTURE.md" "docs/ARCHITECTURE.md"
check_file "docs/DEVELOPMENT.md" "docs/DEVELOPMENT.md"
check_file "docs/PRODUCT_SENSE.md" "docs/PRODUCT_SENSE.md"
check_file "scripts/validate.sh" "scripts/validate.sh"
check_file "scripts/lint-deps.sh" "scripts/lint-deps.sh"
check_file "scripts/lint-quality.sh" "scripts/lint-quality.sh"
check_file ".claude/settings.json" ".claude/settings.json"
check_file "harness" "harness/"
check_file "harness/tasks" "harness/tasks/"
check_file "harness/trace" "harness/trace/"
check_file "harness/memory" "harness/memory/"

# --- Project Shape ---
echo ""
echo "== Project Shape =="

# Root directories
ROOT_DIRS=$(ls -d "$TARGET"/*/ 2>/dev/null | xargs -I{} basename {} | tr '\n' ', ' | sed 's/,$//')
echo "Root dirs: ${ROOT_DIRS:-none}"

# Monorepo detection
MONOREPO="no"
[ -f "$TARGET/lerna.json" ] && MONOREPO="lerna"
[ -f "$TARGET/nx.json" ] && MONOREPO="nx"
[ -f "$TARGET/turbo.json" ] && MONOREPO="turborepo"
[ -f "$TARGET/pnpm-workspace.yaml" ] && MONOREPO="pnpm workspace"
grep -q '\[workspace\]' "$TARGET/Cargo.toml" 2>/dev/null && MONOREPO="cargo workspace"
echo "Monorepo: $MONOREPO"

# Source layout
if [ -d "$TARGET/src" ]; then
  SRC_DIRS=$(ls -d "$TARGET/src"/*/ 2>/dev/null | xargs -I{} basename {} | tr '\n' ', ' | sed 's/,$//')
  echo "src/ layout: ${SRC_DIRS:-flat}"
fi

# Estimated size
FILE_COUNT=$(find "$TARGET" -type f \
  -not -path "*/node_modules/*" \
  -not -path "*/.git/*" \
  -not -path "*/vendor/*" \
  -not -path "*/target/*" \
  -not -path "*/__pycache__/*" \
  -not -path "*/dist/*" \
  -not -path "*/build/*" \
  -not -path "*/.next/*" \
  2>/dev/null | wc -l | tr -d ' ')

SRC_LOC=0
for ext in ts tsx js jsx py go rs; do
  count=$(find "$TARGET" -name "*.$ext" \
    -not -path "*/node_modules/*" \
    -not -path "*/.git/*" \
    -not -path "*/vendor/*" \
    -not -path "*/target/*" \
    -exec cat {} + 2>/dev/null | wc -l | tr -d ' ')
  SRC_LOC=$((SRC_LOC + count))
done

echo "Estimated size: $FILE_COUNT files, $SRC_LOC LOC (source only)"

echo ""
echo "=== Analysis Complete ==="
