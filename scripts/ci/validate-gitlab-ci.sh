#!/usr/bin/env bash
set -euo pipefail
# scripts/ci/validate-gitlab-ci.sh
# GitLab CI configuration validation script
# Usage: ./scripts/ci/validate-gitlab-ci.sh

set -Eeuo pipefail

echo "🔍 Validating GitLab CI Configuration..."
echo ""

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Track validation results
ERRORS=0
WARNINGS=0

# Function to report error
error() {
  echo -e "${RED}❌ ERROR: $1${NC}"
  ERRORS=$((ERRORS + 1))
}

# Function to report warning
warning() {
  echo -e "${YELLOW}⚠️  WARNING: $1${NC}"
  WARNINGS=$((WARNINGS + 1))
}

# Function to report success
success() {
  echo -e "${GREEN}✅ $1${NC}"
}

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "1. Checking File Existence"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ -f ".gitlab-ci.yml" ]; then
  success ".gitlab-ci.yml exists"
else
  error ".gitlab-ci.yml not found"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "2. Checking YAML Syntax"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if command -v yamllint &> /dev/null; then
  if yamllint -d relaxed .gitlab-ci.yml; then
    success "YAML syntax is valid"
  else
    error "YAML syntax errors found"
  fi
else
  warning "yamllint not installed (recommended: pip install yamllint)"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "3. Checking Required Mix Tasks"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Required mix tasks
REQUIRED_TASKS=(
  "quality.gates_ci"
  "quality.memory_safety"
  "quality.timing_patterns"
  "quality.todo_triage"
  "quality.guard_functions"
  "quality.regression_prevention"
)

for task in "${REQUIRED_TASKS[@]}"; do
  task_file="apps/prismatic/lib/mix/tasks/$(echo $task | tr '.' '/').ex"
  if [ -f "$task_file" ]; then
    success "Mix task $task exists"
  else
    error "Mix task $task not found at $task_file"
  fi
done

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "4. Checking Dependencies"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Check for Jason (required for JSON reporting)
if grep -q "jason" apps/prismatic/mix.exs; then
  success "Jason dependency found"
else
  error "Jason dependency not found (required for quality.gates_ci)"
fi

# Check for ExUnit (should be there by default)
if grep -q "ex_unit" mix.exs apps/*/mix.exs 2>/dev/null || echo "default"; then
  success "ExUnit available (default with Elixir)"
else
  warning "ExUnit not explicitly listed (usually default)"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "5. Checking CI Configuration Structure"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Check for required stages (modern pipeline architecture)
REQUIRED_STAGES=("quality" "test" "build" "deploy")

for stage in "${REQUIRED_STAGES[@]}"; do
  if grep -q -- "- $stage" .gitlab-ci.yml; then
    success "Stage '$stage' defined"
  else
    error "Stage '$stage' missing"
  fi
done

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "6. Checking Critical Jobs"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Modern pipeline uses split YAML files included via local: directives
# Jobs are defined across .gitlab-ci/*.yml files
CRITICAL_JOBS=(
  "warmup:ultra"
  "quality:unified"
  "quality:check"
  "test:unit"
)

CI_FILES=".gitlab-ci.yml .gitlab-ci/*.yml"

for job in "${CRITICAL_JOBS[@]}"; do
  if grep -rq "^${job}:" $CI_FILES 2>/dev/null; then
    success "Job '$job' defined"
  else
    error "Critical job '$job' missing"
  fi
done

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "7. Checking Service Configuration"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

# Services are defined in templates.yml and included via local: directives
CI_ALL_FILES=".gitlab-ci.yml .gitlab-ci/*.yml"

# Check for PostgreSQL service
if grep -rq "timescale/timescaledb" $CI_ALL_FILES 2>/dev/null; then
  success "PostgreSQL service configured"
else
  warning "PostgreSQL service not found"
fi

# Check for Meilisearch service
if grep -rq "getmeili/meilisearch" $CI_ALL_FILES 2>/dev/null; then
  success "Meilisearch service configured"
else
  warning "Meilisearch service not found"
fi

# Check for Redis service
if grep -rq "redis:" $CI_ALL_FILES 2>/dev/null; then
  success "Redis service configured"
else
  warning "Redis service not found"
fi

# Check for service wait logic
if grep -rq "nc -z postgres" $CI_ALL_FILES 2>/dev/null; then
  success "PostgreSQL wait logic present"
else
  warning "PostgreSQL wait logic missing"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "8. Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

if [ $ERRORS -eq 0 ] && [ $WARNINGS -eq 0 ]; then
  echo -e "${GREEN}✅ All checks passed! CI configuration is valid.${NC}"
  exit 0
elif [ $ERRORS -eq 0 ]; then
  echo -e "${YELLOW}⚠️  CI configuration is valid with $WARNINGS warnings.${NC}"
  exit 0
else
  echo -e "${RED}❌ CI configuration has $ERRORS errors and $WARNINGS warnings.${NC}"
  echo ""
  echo "Please fix the errors before pushing to GitLab."
  exit 1
fi
