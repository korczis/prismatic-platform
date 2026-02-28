#!/usr/bin/env bash
# Strict Compile Gate Script
# Mission: Deterministic strict compilation success on fresh checkout
# Authority: ARCHER SUPREME - COSMIC CLEARANCE
# Generated: 2026-02-03

set -euo pipefail

# ============================================================================
# ABSOLUTE RULES ENFORCEMENT
# ============================================================================
# 1) Works on fresh checkout (deps deleted)
# 2) No manual deps/ editing
# 3) Patch applied automatically every time
# 4) No bypassing --warnings-as-errors
# 5) Idempotent (run twice = same result)
# 6) Fail loudly and early

# ============================================================================
# STEP 1: Repository Root Verification
# ============================================================================

echo "=========================================="
echo "STRICT COMPILE GATE - ARCHER SUPREME"
echo "=========================================="
echo "Started at: $(date)"

# Check if we're in correct directory (must have mix.exs)
if [ ! -f "mix.exs" ]; then
    echo "❌ FATAL: mix.exs not found in current directory"
    echo "   Current: $(pwd)"
    echo "   Expected: Repository root with mix.exs"
    exit 1
fi

# Verify we're in perimeter_standalone
if [ ! -d "lib/prismatic_perimeter_web" ]; then
    echo "❌ FATAL: lib/prismatic_perimeter_web not found"
    echo "   This script must run from perimeter_standalone root"
    exit 1
fi

echo "✓ Repository root verified: $(pwd)"

# ============================================================================
# STEP 2: Current Git Commit Hash
# ============================================================================

COMMIT_HASH=$(git log --oneline -1 || echo "NO_GIT_INFO")
echo "📋 Current commit: $COMMIT_HASH"

# ============================================================================
# STEP 3: Clean Slate (Remove deps/ and _build/)
# ============================================================================

echo ""
echo "[STEP 3] Clean Slate"
echo "Command: rm -rf deps/ _build/"

if [ -d "deps/" ]; then
    rm -rf deps/
    echo "✓ Removed deps/ directory"
else
    echo "✓ deps/ directory not present"
fi

if [ -d "_build/" ]; then
    rm -rf _build/
    echo "✓ Removed _build/ directory"
else
    echo "✓ _build/ directory not present"
fi

# ============================================================================
# STEP 4: Fetch Dependencies
# ============================================================================

echo ""
echo "[STEP 4] Fetch Dependencies"
echo "Command: mix deps.get"

if ! mix deps.get; then
    echo "❌ FATAL: mix deps.get failed"
    echo "   Exit code: $?"
    exit 1
fi

echo "✓ Dependencies fetched successfully"

# ============================================================================
# STEP 5: Verify Patch File Exists
# ============================================================================

echo ""
echo "[STEP 5] Verify Patch File"

PATCH_FILE="../.claude/patches/cloak_ecto_strict_compile_fix.patch"
echo "Command: test -f $PATCH_FILE"

if [ ! -f "$PATCH_FILE" ]; then
    echo "❌ FATAL: Patch file not found"
    echo "   Expected: $PATCH_FILE"
    echo "   Absolute: $(cd ..; pwd)/.claude/patches/cloak_ecto_strict_compile_fix.patch"
    exit 1
fi

echo "✓ Patch file verified: $PATCH_FILE"

# ============================================================================
# STEP 6: Apply Patch with Idempotency
# ============================================================================

echo ""
echo "[STEP 6] Apply Cloak Ecto Patch"
echo "Command: git apply $PATCH_FILE"

# Check if cloak_ecto dependency exists
TARGET_FILE="deps/cloak_ecto/lib/cloak_ecto/types/binary.ex"

if [ ! -f "$TARGET_FILE" ]; then
    echo "✓ cloak_ecto dependency not present - patch not needed"
    echo "   (This is normal for projects that don't use cloak_ecto)"
else
    # Check if patch already applied (look for our comment)
    if grep -q "Removed unreachable cast/1 clauses to fix strict compile warnings" "$TARGET_FILE"; then
        echo "✓ Patch already applied (idempotent - no action needed)"
    else
        echo "📝 Applying patch for first time..."

        # Apply the patch
        if ! git apply "$PATCH_FILE"; then
            echo "❌ FATAL: git apply failed"
            echo "   Patch file: $PATCH_FILE"
            echo "   Exit code: $?"
            echo ""
            echo "--- Target file current state ---"
            head -20 "$TARGET_FILE" || true
            exit 1
        fi

        echo "✓ Patch applied successfully"
    fi
fi

# ============================================================================
# STEP 7: Clean Build Cache
# ============================================================================

echo ""
echo "[STEP 7] Clean Build Cache"
echo "Command: mix clean"

if ! mix clean; then
    echo "❌ FATAL: mix clean failed"
    echo "   Exit code: $?"
    exit 1
fi

echo "✓ Build cache cleaned"

# ============================================================================
# STEP 8: Strict Compilation
# ============================================================================

echo ""
echo "[STEP 8] Strict Compilation"
echo "Command: mix compile --warnings-as-errors"

if ! mix compile --warnings-as-errors; then
    echo "❌ FATAL: Strict compilation failed"
    echo "   Command: mix compile --warnings-as-errors"
    echo "   Exit code: $?"
    echo ""
    echo "   This means compilation warnings exist that must be fixed."
    echo "   Review the output above for specific warning details."
    exit 1
fi

echo "✓ Strict compilation successful"

# ============================================================================
# STEP 9: Success Declaration
# ============================================================================

echo ""
echo "=========================================="
echo "STRICT COMPILE: PASS"
echo "=========================================="
echo ""
echo "✅ All steps completed successfully:"
echo "   ✓ Repository root verified"
echo "   ✓ Git commit identified: $COMMIT_HASH"
echo "   ✓ Clean slate (deps/ + _build/ removed)"
echo "   ✓ Dependencies fetched"
echo "   ✓ Patch file verified"
echo "   ✓ Cloak Ecto patch applied (idempotent)"
echo "   ✓ Build cache cleaned"
echo "   ✓ Strict compilation passed (--warnings-as-errors)"
echo ""
echo "🚀 Platform ready for development with zero warnings"
echo "📅 Completed at: $(date)"

exit 0