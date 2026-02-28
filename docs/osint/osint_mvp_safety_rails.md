# OSINT MVP: Safety Rails and Constraints

**Datum**: 2025-11-17
**Verze**: 1.0 (Run #4 Output)
**Typ**: Protection Rules and Implementation Constraints
**Cíl**: Prevent breaking the 90% complete platform during OSINT MVP implementation

---

## 🚨 Executive Summary

**Critical Context**: Platform is **90% complete** with ~40K LOC already working. The OSINT MVP requires only **~1,050 LOC of new code** across 11 tasks.

**Core Principle**: **ADDITIVE ONLY** - Add new code, do NOT modify existing working systems except for minimal integration points.

**Risk Profile**:
- **HIGH RISK**: Breaking existing investigations system, MCP integration, LiveView navigation
- **MEDIUM RISK**: Database migrations without rollback plan, test coverage gaps
- **LOW RISK**: Adding new LiveView pages, new GenServer modules

**Protection Strategy**: Define immutable contracts, establish rollback points, require comprehensive tests.

---

## 🔒 Part 1: IMMUTABLE CONTRACTS (DO NOT MODIFY)

### 1.1 Database Schemas (FROZEN - NO BREAKING CHANGES)

**Protected Tables** (existing schema MUST remain compatible):

```elixir
# ✅ ALLOWED: Add new columns with defaults/null
# ❌ FORBIDDEN: Rename columns, change types, remove columns, add NOT NULL without default

# investigation_cases table
Schema: apps/prismatic/priv/repo/migrations/*_create_investigation_cases.exs
Columns: id, identifier, identifier_type, status, priority, metadata, inserted_at, updated_at
Contract: MUST NOT change column names, types, or remove columns
Migration Strategy: Only ADD nullable columns or columns with defaults

# epistemic_runs table
Schema: apps/prismatic/priv/repo/migrations/*_create_epistemic_runs.exs
Columns: id, case_id, run_number, status, mcp_context, results, inserted_at, updated_at
Contract: MUST NOT change case_id foreign key, status values, mcp_context structure
Migration Strategy: Only ADD optional fields to mcp_context JSONB

# ir_results table
Schema: apps/prismatic/priv/repo/migrations/*_create_ir_results.exs
Columns: id, epistemic_run_id, pipeline_stage, hir_ast, mir_ast, lir_code, pvm_bytecode
Contract: MUST NOT change pipeline_stage enum, AST structures
Migration Strategy: Read-only for MVP

# epistemic_reports table
Schema: apps/prismatic/priv/repo/migrations/*_create_epistemic_reports.exs
Columns: id, epistemic_run_id, report_format, content, visibility, published_at
Contract: MUST NOT change report_format values
Migration Strategy: Only ADD new report_format types
```

**Enforcement**:
```bash
# Before ANY migration
mix ecto.rollback --step 1  # Test rollback works
mix ecto.migrate           # Apply migration
mix test                   # Verify no breaks
mix ecto.rollback --step 1  # Rollback
mix ecto.migrate           # Re-apply (verify idempotency)
```

### 1.2 Context APIs (STABLE INTERFACES)

**Protected Modules** (public function signatures MUST remain stable):

```elixir
# Prismatic.Investigations context
Module: apps/prismatic/lib/prismatic/investigations.ex
Protected Functions:
  - create_case/1          :: (map()) -> {:ok, Case.t()} | {:error, Ecto.Changeset.t()}
  - get_case!/1            :: (id()) -> Case.t()
  - update_case/2          :: (Case.t(), map()) -> {:ok, Case.t()} | {:error, Ecto.Changeset.t()}
  - list_cases/0           :: () -> [Case.t()]
  - create_epistemic_run/1 :: (map()) -> {:ok, EpistemicRun.t()} | {:error, Ecto.Changeset.t()}

Contract: MUST NOT change function arities, return types, or remove functions
Extension Strategy: Add NEW functions with different names (e.g., create_case_with_mcp/2)

# Prismatic.OSINT.InvestigationOrchestrator (Legacy - READ ONLY)
Module: apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex
Status: LEGACY SYSTEM - DO NOT MODIFY
Protected: ALL public functions
Strategy: Use as reference only, route through Modern Epistemic system
```

**Enforcement**:
```elixir
# Run Dialyzer BEFORE and AFTER changes
mix dialyzer
# Compare outputs - MUST NOT introduce new type errors in protected modules
```

### 1.3 MCP Blackboard Protocol (STRICT CONTRACT)

**Protected MCP Tools** (27 production tools MUST remain functional):

```elixir
# Blackboard CRUD operations
Tools: mcp__prismatic_blackboard__create, read, update, delete, query, batch_create
Contract: JSON Schema validation MUST pass
Protection: DO NOT change tool parameters, return formats, or error structures

# Platform Diagnostic Tools
Tools: mcp__claude__compile, test, health, metrics, quality
Contract: Output format MUST remain parseable
Protection: DO NOT change return JSON structure

# Coordination Tools
Tools: mcp__prismatic_blackboard__subscribe, broadcast, list_keys
Contract: PubSub topics MUST remain stable
Protection: DO NOT rename topics or change message payloads
```

**Required Validation**:
```bash
# BEFORE any MCP-related changes
mix mcp.status --detailed
mix test test/prismatic_mcp/

# AFTER changes
mix mcp.status --detailed  # All tools MUST still be "available"
mix test test/prismatic_mcp/  # All tests MUST pass
```

### 1.4 Phoenix LiveView Navigation (CRITICAL - ZERO TOLERANCE)

**Protected Components**:

```elixir
# Navigation component (ABSOLUTE PROTECTION)
File: apps/prismatic_web/lib/prismatic_web/components/navigation.ex
Lines: ALL
Protection Level: CRITICAL - Navigation MUST work 100% of the time

Forbidden Actions:
  ❌ Remove phx-click handlers from dropdowns
  ❌ Change navigation link structure
  ❌ Modify dropdown JavaScript behavior
  ❌ Remove or rename CSS classes used by navigation
  ❌ Change route paths without updating all nav links

Required Validation:
  ✅ Start server: mix phx.server
  ✅ Manual test ALL dropdown menus (OSINT, Intelligence, Admin, etc.)
  ✅ Verify ALL navigation links work
  ✅ Test on Chrome, Firefox, Safari
  ✅ Test mobile responsive behavior
```

**Enforcement**: Navigation changes require **MANUAL APPROVAL** from user before commit.

---

## 🛡️ Part 2: IMPLEMENTATION CONSTRAINTS

### 2.1 File Creation Rules (ADDITIVE ONLY)

**ALLOWED - Create New Files**:
```elixir
# New files in designated directories
✅ apps/prismatic/lib/prismatic/run_coordinator.ex        # New module
✅ apps/prismatic_web/lib/prismatic_web/live/osint_*.ex  # New LiveViews
✅ apps/prismatic_web/test/integration/osint_e2e_test.exs # New tests

# Constraints for new files:
- MUST follow existing module naming conventions
- MUST include @moduledoc and @doc for all public functions
- MUST pass mix format --check-formatted
- MUST compile with zero warnings
- MUST have corresponding test file
```

**RESTRICTED - Modify Existing Files**:
```elixir
# Minimal modifications only for integration
⚠️  apps/prismatic/lib/prismatic/investigations.ex
    - MAY add new public functions (e.g., start_run_coordinated/2)
    - MUST NOT modify existing function signatures
    - MUST NOT change module behavior for existing callers

⚠️  apps/prismatic_web/router.ex
    - MAY add new routes under /osint scope
    - MUST NOT remove or rename existing routes
    - MUST use consistent route naming: /osint/cases, /osint/runs/:id, etc.

⚠️  apps/prismatic_web/lib/prismatic_web/live/osint_investigate_live.ex
    - MAY add new handle_event handlers for new features
    - MUST NOT break existing "start_investigation" handler
    - MUST maintain existing socket assigns structure
```

**FORBIDDEN - Do Not Touch**:
```elixir
# Files that MUST remain unchanged
❌ apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex  # Legacy system
❌ apps/prismatic_web/lib/prismatic_web/components/navigation.ex     # Critical navigation
❌ apps/prismatic/lib/prismatic/application.ex                       # App supervisor tree
❌ config/config.exs, config/prod.exs                                # Production config
❌ Any file in apps/prismatic_storage_*/                             # Storage layer
```

### 2.2 Code Size Limits (PREVENT MONOLITHS)

**Per-Task Limits** (from backlog):
```
Maximum LOC per task: 300 LOC
Recommended range: 100-200 LOC per file

Examples:
- RunCoordinator: ~200 LOC ✅
- LiveView pages: ~150-220 LOC each ✅
- E2E test: ~150 LOC ✅

Enforcement:
  # Check LOC before commit
  wc -l apps/prismatic/lib/prismatic/run_coordinator.ex
  # Must be <= 300 LOC, reject if larger
```

**Per-Module Limits**:
```elixir
# Maximum function length
max_function_loc: 50 LOC
# Credo will flag functions > 50 LOC

# Maximum module complexity
cyclomatic_complexity: 15
# Credo will flag complex functions

# Minimum test coverage
coverage_threshold: 90%  # For new code
# mix test.coverage.check --threshold 90
```

### 2.3 Dependency Constraints (NO NEW EXTERNAL DEPS)

**ALLOWED**:
```elixir
# Use existing dependencies ONLY
✅ Phoenix.LiveView (already in mix.exs)
✅ Phoenix.PubSub (already in mix.exs)
✅ Ecto (already in mix.exs)
✅ Jason (already in mix.exs)
✅ Telemetry (already in mix.exs)
```

**FORBIDDEN**:
```elixir
# DO NOT add new external dependencies for MVP
❌ Adding new hex packages
❌ Adding new git dependencies
❌ Upgrading existing dependency versions (unless critical security fix)

Exception Process:
  1. Document WHY new dependency is required
  2. Evaluate alternatives using existing deps
  3. Get user approval BEFORE adding to mix.exs
```

### 2.4 Testing Requirements (100% COVERAGE FOR NEW CODE)

**Mandatory Test Coverage**:
```elixir
# EVERY new function MUST have tests
Coverage Requirement: 100% for new code (ARCHER SUPREME protocol)

Test Types Required:
1. Unit Tests (per module)
   - Test each public function
   - Test error cases
   - Test edge cases
   File: test/prismatic/{module}_test.exs

2. Integration Tests (cross-module)
   - Test context interactions
   - Test database operations
   - Test MCP coordination
   File: test/integration/{feature}_integration_test.exs

3. LiveView Tests (UI)
   - Test event handlers
   - Test socket state
   - Test template rendering
   File: test/prismatic_web/live/{view}_test.exs

4. E2E Tests (full flow)
   - Test complete user journey
   - Test all integration points
   - Test error recovery
   File: test/integration/osint_e2e_test.exs
```

**Test Execution Gates**:
```bash
# BEFORE marking task complete
mix test                              # All tests MUST pass
mix test --cover                      # Generate coverage
mix test.coverage.check --threshold 90 # Enforce 90%+ coverage
mix test test/integration/osint_e2e_test.exs  # E2E MUST pass
```

**Test Requirements for Run #5-#9**:
```markdown
Run #5 (Backend Core): Unit + Integration tests required
Run #6 (LiveView Cockpit): LiveView + E2E tests required
Run #7 (Telemetry): Telemetry event tests required
Run #8 (AIAD Integration): AIAD indexer tests required
Run #9 (Hardening): Regression test suite required
```

---

## 🚦 Part 3: VALIDATION GATES (MANDATORY CHECKS)

### 3.1 Pre-Implementation Gates

**BEFORE starting ANY implementation task (Runs #5-#9)**:

```bash
# Gate 1: Clean baseline
✅ mix clean
✅ mix deps.get
✅ mix compile --warnings-as-errors --force  # MUST pass with 0 warnings
✅ mix test                                  # MUST pass 100%
✅ mix credo --strict                        # MUST pass

# Gate 2: Branch protection
✅ git checkout -b task/M1-OSINT-E2E-StepX-TaskY
✅ git log -1  # Verify on correct branch

# Gate 3: Baseline metrics
✅ mix test --cover > baseline_coverage.txt
✅ mix credo --strict > baseline_credo.txt
✅ wc -l apps/prismatic/lib/**/*.ex > baseline_loc.txt
```

### 3.2 During-Implementation Gates

**AFTER each file creation/modification**:

```bash
# Gate 1: Incremental compilation
mix compile --warnings-as-errors  # MUST pass IMMEDIATELY

# Gate 2: Format check
mix format path/to/changed/file.ex
mix format --check-formatted

# Gate 3: Incremental test
mix test test/path/to/test_file.exs  # New tests MUST pass
```

### 3.3 Pre-Commit Gates (COMPREHENSIVE)

**BEFORE git commit** (enforced by pre-commit hook):

```bash
# Standard quality gates (from .githooks/pre-commit)
✅ mix format --check-formatted
✅ mix compile --warnings-as-errors --force (dev, test, prod)
✅ mix credo --strict
✅ mix quality.gates  # Static analysis
✅ mix test

# OSINT-specific gates (additional)
✅ mix test test/integration/osint_e2e_test.exs  # E2E MUST pass
✅ mix test.coverage.check --threshold 90        # Coverage MUST be 90%+
✅ mix mcp.status                                # MCP tools MUST be available

# Navigation validation (if navigation touched)
✅ mix phx.server
✅ Manual test ALL navigation dropdowns
✅ Confirm with user: "Navigation tested and working"
```

### 3.4 Pre-Push Gates (FINAL VERIFICATION)

**BEFORE git push** (enforced by pre-push hook):

```bash
# Comprehensive verification
./scripts/verify-osint-mvp.sh

# Script contents:
#!/bin/bash
set -e

echo "🔍 OSINT MVP Pre-Push Verification"

# 1. Quality gates
mix compile --warnings-as-errors --force
mix credo --strict
mix quality.gates
mix test

# 2. E2E validation
mix test test/integration/osint_e2e_test.exs

# 3. MCP validation
mix mcp.status | grep -q "available" || (echo "❌ MCP tools not available" && exit 1)

# 4. Coverage check
mix test --cover
mix test.coverage.check --threshold 90

# 5. Database migration validation (if migrations exist)
if [ -n "$(git diff main --name-only | grep migrations)" ]; then
  echo "🔄 Testing migration rollback..."
  mix ecto.rollback --step 1
  mix ecto.migrate
  echo "✅ Migration rollback successful"
fi

# 6. Server startup validation
echo "🚀 Testing server startup..."
timeout 30s mix phx.server &
PID=$!
sleep 10
if ps -p $PID > /dev/null; then
  echo "✅ Server starts successfully"
  kill $PID
else
  echo "❌ Server failed to start"
  exit 1
fi

echo "✅ ALL OSINT MVP GATES PASSED"
```

---

## 🔄 Part 4: ROLLBACK PROCEDURES

### 4.1 Code Rollback (Git)

**If implementation breaks platform**:

```bash
# Step 1: Identify breaking commit
git log --oneline -10

# Step 2: Revert commit (preserves history)
git revert <commit-hash>
git push

# Step 3: OR reset branch (if not pushed)
git reset --hard HEAD~1

# Step 4: Verify platform works
mix compile --warnings-as-errors --force
mix test
mix phx.server  # Manual verification
```

### 4.2 Database Rollback (Ecto)

**If migration breaks database**:

```bash
# Step 1: Rollback migration
mix ecto.rollback --step 1

# Step 2: Verify rollback worked
mix ecto.migrate
mix ecto.rollback --step 1  # Test idempotency

# Step 3: Fix migration
# Edit priv/repo/migrations/*_migration.exs

# Step 4: Re-apply
mix ecto.migrate

# Step 5: Test with data
mix run priv/repo/seeds.exs
mix test
```

### 4.3 Emergency Rollback (Production)

**If production deployment fails**:

```bash
# Fly.io rollback to previous release
fly releases
fly releases rollback <version>

# Verify rollback
fly logs
fly status
fly checks list  # All checks MUST be passing
```

### 4.4 Feature Flag Killswitch

**For gradual rollout** (if needed for Runs #6-#9):

```elixir
# Add feature flag to config
config :prismatic, :osint_mvp_enabled, false

# Wrap new code in feature flag
defmodule Prismatic.RunCoordinator do
  def start_run(case_id, run_id, opts) do
    if Application.get_env(:prismatic, :osint_mvp_enabled) do
      # New MVP code path
      start_run_modern(case_id, run_id, opts)
    else
      # Fallback to legacy
      {:error, :feature_disabled}
    end
  end
end

# Enable in production gradually
# config/runtime.exs
config :prismatic, :osint_mvp_enabled, System.get_env("OSINT_MVP_ENABLED") == "true"

# Fly.io deployment
fly secrets set OSINT_MVP_ENABLED=true
```

---

## 📋 Part 5: CHANGE APPROVAL MATRIX

### 5.1 Auto-Approved Changes (GREEN LIGHT)

**NO user approval required** - proceed directly:

```markdown
✅ Creating new files in designated directories:
   - apps/prismatic/lib/prismatic/run_coordinator.ex
   - apps/prismatic_web/lib/prismatic_web/live/osint_*.ex
   - apps/prismatic_web/lib/prismatic_web/components/osint_*.ex
   - test/**/*_test.exs

✅ Adding new routes under /osint scope in router.ex

✅ Adding new public functions to Prismatic.Investigations context
   (with different function names, not modifying existing)

✅ Adding nullable database columns or columns with defaults

✅ Creating new mix tasks under lib/mix/tasks/osint_*.ex

✅ Adding new telemetry events (not removing existing)

✅ Adding new documentation in docs/osint/

✅ Adding new tests
```

### 5.2 User Approval Required (YELLOW LIGHT)

**MUST get user approval BEFORE implementation**:

```markdown
⚠️  Modifying existing function signatures in Investigations context

⚠️  Changing database column types (even with migration)

⚠️  Removing database columns (even deprecated ones)

⚠️  Adding new external dependencies (hex packages)

⚠️  Modifying navigation.ex for ANY reason

⚠️  Changing MCP tool signatures or return formats

⚠️  Modifying application.ex supervisor tree

⚠️  Changing production configuration (config/prod.exs)

⚠️  Renaming existing routes or LiveView modules
```

### 5.3 Forbidden Changes (RED LIGHT)

**NEVER do these - ABSOLUTE prohibition**:

```markdown
❌ Removing existing public functions (breaks callers)

❌ Changing return types of existing functions (breaks contracts)

❌ Removing database tables or columns without migration plan

❌ Breaking MCP Blackboard protocol (27 tools MUST work)

❌ Modifying legacy InvestigationOrchestrator (read-only reference)

❌ Changing navigation dropdown behavior (critical UX)

❌ Disabling or skipping quality gates

❌ Committing code with compilation warnings

❌ Committing code with failing tests

❌ Bypassing pre-commit hooks (except documented emergency)

❌ Pushing code without E2E test passing
```

---

## 🎯 Part 6: RUN-SPECIFIC CONSTRAINTS

### Run #5: Backend Core Implementation (NO UI)

**Scope**: M1.OSINT.E2E.Step2.Task1 (RunCoordinator)

**Constraints**:
```elixir
# ONLY create RunCoordinator module
✅ apps/prismatic/lib/prismatic/run_coordinator.ex (NEW)
✅ test/prismatic/run_coordinator_test.exs (NEW)

# Integration with existing modules
✅ MAY call Prismatic.Investigations.create_epistemic_run/1
✅ MAY call PrismaticBlackboard.create/3 for MCP coordination
✅ MAY call Phoenix.PubSub.broadcast/3 for progress updates

# FORBIDDEN
❌ Creating any UI components
❌ Modifying router.ex
❌ Creating LiveView modules
```

**Success Criteria**:
- RunCoordinator module compiles with 0 warnings
- 100% test coverage (unit + integration)
- MCP coordination verified with tests
- PubSub progress updates tested
- E2E test updated to use RunCoordinator

### Run #6: LiveView OSINT Cockpit (UI ONLY)

**Scope**: M1.OSINT.E2E.Step0.Task1 + Step7.Task1-4 (4 LiveView pages + form)

**Constraints**:
```elixir
# ONLY create UI components
✅ apps/prismatic_web/lib/prismatic_web/live/osint_cases_live.ex (NEW)
✅ apps/prismatic_web/lib/prismatic_web/live/osint_case_detail_live.ex (NEW)
✅ apps/prismatic_web/lib/prismatic_web/live/osint_run_progress_live.ex (NEW)
✅ apps/prismatic_web/lib/prismatic_web/live/osint_run_results_live.ex (NEW)
✅ apps/prismatic_web/lib/prismatic_web/components/osint_investigation_form.ex (NEW)

# Router changes
✅ MAY add routes under /osint scope ONLY

# FORBIDDEN
❌ Modifying existing navigation component
❌ Creating new backend logic (use existing contexts)
❌ Adding new database queries (use existing context functions)
```

**Success Criteria**:
- All 4 LiveView pages render without errors
- Navigation to all pages works
- Real-time updates via PubSub tested
- Mobile responsive (TailwindCSS + Flowbite)
- LiveView tests pass with 100% coverage

### Run #7: Telemetry and Observability

**Scope**: Add telemetry events for OSINT E2E flow

**Constraints**:
```elixir
# ONLY add telemetry events (not remove existing)
✅ MAY add :telemetry.execute/3 calls in RunCoordinator
✅ MAY create new telemetry handlers in prismatic_web/telemetry.ex
✅ MAY add new metrics to LiveDashboard

# FORBIDDEN
❌ Removing existing telemetry events
❌ Changing telemetry event names (breaks dashboards)
❌ Modifying PrismaticWeb.Telemetry supervisor
```

**Success Criteria**:
- Telemetry events fire for all E2E steps
- LiveDashboard shows OSINT metrics
- Telemetry handlers tested
- No performance degradation (<1ms overhead)

### Run #8: AIAD/Claude Code Integration

**Scope**: Improve developer experience for OSINT development

**Constraints**:
```elixir
# ONLY add AIAD/documentation files
✅ MAY create .aiad/agents/osint-*.agent.md
✅ MAY create .claude/workflows/osint-development.md
✅ MAY add documentation to docs/osint/

# FORBIDDEN
❌ Modifying existing AIAD agents
❌ Changing AIAD indexer behavior
❌ Modifying .claude/CLAUDE.md without user approval
```

**Success Criteria**:
- AIAD indexer successfully indexes new agents
- Documentation is comprehensive
- Workflows are testable
- No breaking changes to existing AIAD setup

### Run #9: Hardening and Regression Guards

**Scope**: Add regression tests and quality improvements

**Constraints**:
```elixir
# ONLY add tests and quality improvements
✅ MAY create comprehensive regression test suite
✅ MAY add property-based tests (PropCheck)
✅ MAY add contract tests for MCP tools
✅ MAY improve error handling in existing code

# Quality debt elimination
✅ MUST eliminate remaining quality debt per protocol
✅ MUST achieve 0 QDP (Zero Quality Debt Points)

# FORBIDDEN
❌ Adding new features (scope creep)
❌ Refactoring without tests (regression risk)
```

**Success Criteria**:
- Regression test suite covers all E2E flows
- Property tests verify contracts
- 0 QDP achieved (0 TODOs, 0 Credo violations)
- All quality gates pass

---

## ✅ Part 7: SUCCESS CRITERIA (OVERALL MVP)

### 7.1 Functional Requirements

**MUST work end-to-end**:
```
1. User navigates to /osint/investigate ✅
2. User enters email: user@example.com ✅
3. User clicks "Start Investigation" ✅
4. System creates Case + EpistemicRun ✅
5. RunCoordinator orchestrates collection ✅
6. Progress updates via PubSub (real-time) ✅
7. Results stored in database ✅
8. User views results at /osint/runs/:id/results ✅
9. E2E completes in <5 seconds ✅
```

### 7.2 Quality Requirements

**ALL quality gates MUST pass**:
```bash
✅ mix compile --warnings-as-errors --force (dev, test, prod)
✅ mix credo --strict (0 violations)
✅ mix quality.gates (all pass)
✅ mix test (100% passing)
✅ mix test.coverage.check --threshold 90 (90%+ coverage)
✅ mix test test/integration/osint_e2e_test.exs (E2E pass)
✅ mix mcp.status (all tools available)
✅ mix dialyzer (0 type errors)
```

### 7.3 Non-Functional Requirements

**Performance**:
- E2E flow completes in <5 seconds (target: 3-4 seconds)
- MCP coordination overhead <100ms
- LiveView real-time updates <200ms latency
- Database queries <50ms p95

**Reliability**:
- Zero compilation warnings (ARCHER SUPREME)
- Zero failing tests
- Zero Credo violations
- Zero unhandled exceptions in logs
- Graceful error handling (no crashes)

**Maintainability**:
- 100% documentation coverage (@moduledoc, @doc)
- Code follows existing conventions
- Tests are readable and maintainable
- E2E flow is easy to understand

**Security**:
- No SQL injection vulnerabilities
- No XSS vulnerabilities (LiveView protects)
- No sensitive data in logs
- MCP coordination uses secure channels

### 7.4 Rollback Requirements

**Rollback MUST be possible**:
```bash
# Database rollback
mix ecto.rollback --all-migrations-from-today
# MUST work without data loss

# Code rollback
git revert <all-mvp-commits>
git push
# Platform MUST return to pre-MVP state

# Production rollback
fly releases rollback
# MUST restore working state in <5 minutes
```

---

## 📖 Part 8: QUICK REFERENCE

### 8.1 Pre-Implementation Checklist

```markdown
Before starting Run #5-#9:
□ Read this safety rails document completely
□ Read backlog task specification
□ Read E2E flow document
□ Verify clean baseline (all tests pass)
□ Create feature branch: task/M1-OSINT-E2E-StepX-TaskY
□ Identify which files to create (NEW)
□ Identify which files to modify (MINIMAL)
□ Verify NO forbidden changes required
□ Plan rollback strategy
□ Write test plan FIRST (TDD)
```

### 8.2 During-Implementation Checklist

```markdown
For EACH file created/modified:
□ Create test file FIRST (if new module)
□ Write failing test
□ Implement minimal code to pass
□ Run mix compile --warnings-as-errors
□ Run mix format
□ Run mix test path/to/test.exs
□ Verify test passes
□ Add documentation (@moduledoc, @doc)
□ Commit with clear message
```

### 8.3 Pre-Commit Checklist

```markdown
Before git commit:
□ mix format --check-formatted
□ mix compile --warnings-as-errors --force (dev, test, prod)
□ mix credo --strict
□ mix quality.gates
□ mix test
□ mix test.coverage.check --threshold 90
□ mix test test/integration/osint_e2e_test.exs
□ Review git diff (sanity check)
□ Verify NO forbidden changes
□ Verify commit message is descriptive
```

### 8.4 Pre-Push Checklist

```markdown
Before git push:
□ ./scripts/verify-osint-mvp.sh (if exists)
□ mix test (comprehensive run)
□ mix mcp.status (verify MCP tools)
□ Manual navigation test (if nav touched)
□ Review ALL commits (git log)
□ Verify branch name correct
□ Verify pushing to correct remote/branch
□ Confirm with user if ANY yellow-light changes
```

---

## 🚨 Part 9: EMERGENCY PROCEDURES

### 9.1 If Pre-Commit Hook Fails

```bash
# DO NOT use --no-verify unless ABSOLUTE EMERGENCY

# Step 1: Identify failure
# Pre-commit hook will show which check failed

# Step 2: Fix the issue
mix compile --warnings-as-errors  # If compilation failed
mix format                        # If formatting failed
mix test                          # If tests failed
mix credo --strict                # If Credo failed

# Step 3: Re-attempt commit
git add .
git commit -m "..."

# Step 4: If truly blocked (emergency only)
git commit --no-verify -m "emergency: <reason>"
# Then IMMEDIATELY create ticket to fix and fix in next commit
```

### 9.2 If E2E Test Fails

```bash
# E2E test is CRITICAL - MUST NOT skip

# Step 1: Run E2E test with verbose output
mix test test/integration/osint_e2e_test.exs --trace

# Step 2: Identify failure point
# Which step in E2E flow failed?

# Step 3: Debug specific step
iex -S mix
# Test manually in IEx

# Step 4: Fix root cause
# DO NOT commit until E2E passes

# Step 5: Verify fix
mix test test/integration/osint_e2e_test.exs
# MUST be green before proceeding
```

### 9.3 If Production Deployment Fails

```bash
# IMMEDIATE rollback required

# Step 1: Rollback deployment
fly releases rollback

# Step 2: Verify rollback worked
fly status
fly logs --tail

# Step 3: Investigate root cause
fly logs > deployment_failure.log
# Review logs offline

# Step 4: Fix issue locally
# Reproduce failure in dev environment
# Fix and test comprehensively

# Step 5: Re-deploy with confidence
fly deploy
```

### 9.4 If MCP Tools Break

```bash
# MCP Blackboard is CRITICAL - 27 tools MUST work

# Step 1: Check MCP status
mix mcp.status --detailed

# Step 2: Identify broken tools
# Note which tools show "unavailable"

# Step 3: Restart MCP server
mix mcp.load --force

# Step 4: If still broken, rollback code
git revert <commit-that-broke-mcp>

# Step 5: Verify MCP recovery
mix mcp.status
# ALL tools MUST be "available"
```

---

## 🎓 Part 10: LEARNING FROM PAST INCIDENTS

### 10.1 Historical Incident: Navigation Dropdown Breakage

**Incident**: phx-click handler removed from navigation dropdown
**Impact**: ALL navigation dropdowns stopped working
**Root Cause**: Code change without manual testing
**Prevention**: ABSOLUTE protection on navigation.ex

**Lesson Learned**:
```markdown
✅ NEVER modify navigation.ex without user approval
✅ ALWAYS manually test navigation after ANY LiveView changes
✅ Add navigation to pre-push verification script
```

### 10.2 Historical Incident: Quality Debt Accumulation

**Incident**: TODOs grew from 354 → 382 without control
**Impact**: Technical debt spiral, harder to maintain
**Root Cause**: No enforcement of TODO elimination
**Prevention**: Quality Debt Elimination Protocol (QDP)

**Lesson Learned**:
```markdown
✅ ALWAYS eliminate quality debt in every session
✅ Track QDP (Quality Debt Points) rigorously
✅ Aim for 0 QDP (Zero technical debt)
```

### 10.3 Historical Incident: Breaking Changes in Production

**Incident**: Deployment broke production without rollback plan
**Impact**: Downtime, emergency rollback
**Root Cause**: Insufficient pre-deployment testing
**Prevention**: Comprehensive gate system

**Lesson Learned**:
```markdown
✅ ALWAYS test migration rollback before deployment
✅ ALWAYS have rollback plan documented
✅ ALWAYS test in staging before production
```

---

## 📊 Part 11: METRICS AND MONITORING

### 11.1 Implementation Metrics (Track During Runs #5-#9)

**Code Metrics**:
```
Files Created: {count}
Files Modified: {count}
LOC Added: {count}
LOC Changed: {count}
Ratio New:Modified: Target >5:1 (prefer additive)
```

**Quality Metrics**:
```
Compilation Warnings: 0 (MANDATORY)
Credo Violations: 0 (MANDATORY)
Test Coverage: >90% (MANDATORY)
E2E Test Status: PASSING (MANDATORY)
Quality Debt (QDP): Target 0 (eliminate all)
```

**Integration Metrics**:
```
MCP Tools Available: 27/27 (MANDATORY)
Navigation Dropdowns Working: 100% (MANDATORY)
Routes Added: {count}
Database Migrations: {count}
Migration Rollbacks Tested: YES/NO (MANDATORY)
```

### 11.2 Continuous Monitoring (During Development)

**Real-Time Checks**:
```bash
# Every 30 minutes during active development
watch -n 1800 '
  echo "🔍 OSINT MVP Health Check"
  mix compile --warnings-as-errors >/dev/null 2>&1 && echo "✅ Compilation: OK" || echo "❌ Compilation: FAILED"
  mix test >/dev/null 2>&1 && echo "✅ Tests: OK" || echo "❌ Tests: FAILED"
  mix credo --strict >/dev/null 2>&1 && echo "✅ Credo: OK" || echo "❌ Credo: FAILED"
'
```

### 11.3 End-of-Run Metrics (After Each Run #5-#9)

**Report Template**:
```markdown
# Run #{N} Completion Report

## Implementation Metrics
- Files Created: {count}
- Files Modified: {count}
- LOC Added: {count}
- Tests Added: {count}
- Test Coverage: {percentage}%

## Quality Metrics
- Compilation Warnings: {count} (MUST be 0)
- Credo Violations: {count} (MUST be 0)
- Quality Debt (QDP): {count} (Target: 0)
- E2E Test Status: {PASS/FAIL}

## Integration Status
- MCP Tools: {available}/{total}
- Navigation: {WORKING/BROKEN}
- Routes Added: {list}
- Migrations: {count} (Rollback Tested: {YES/NO})

## Rollback Readiness
- Git Revert Tested: {YES/NO}
- Migration Rollback Tested: {YES/NO}
- Rollback Time Estimate: {minutes}

## Next Run Dependencies
- Dependencies for Run #{N+1}: {list}
- Blocking Issues: {list}
```

---

## ✅ FINAL SUMMARY

### Critical Success Factors

1. **ADDITIVE ONLY**: Add new code, don't modify existing (90% complete platform)
2. **IMMUTABLE CONTRACTS**: Database schemas, context APIs, MCP protocol, navigation
3. **100% TEST COVERAGE**: Every new function has tests (ARCHER SUPREME)
4. **ZERO WARNINGS**: Compilation, Credo, quality gates (non-negotiable)
5. **ROLLBACK READY**: Every change must be reversible
6. **USER APPROVAL**: Yellow-light changes require explicit approval
7. **FORBIDDEN CHANGES**: Absolute prohibition on red-light changes

### Quick Decision Tree

```
Is this change required for OSINT MVP?
├─ NO → Don't do it (scope creep)
└─ YES → Is it a NEW file in designated directory?
    ├─ YES → Proceed (auto-approved) ✅
    └─ NO → Is it modifying existing file?
        ├─ YES → Is it a FORBIDDEN change (red-light)?
        │   ├─ YES → STOP - Find alternative ❌
        │   └─ NO → Is it a yellow-light change?
        │       ├─ YES → Get user approval first ⚠️
        │       └─ NO → Proceed with caution ✅
        └─ NO → Is it a dependency/config change?
            └─ YES → Get user approval first ⚠️
```

### Remember

**"The platform works. The 90% is done. We're adding 10%, not rebuilding 100%."**

**"Every line of code added must be tested, documented, and reversible."**

**"When in doubt, ask the user. When certain, verify with tests."**

---

**End of Safety Rails Document**

*This document is MANDATORY for all implementation runs (#5-#9).*
*Violations may result in platform breakage and emergency rollback.*
*Follow these rails, and the MVP will succeed safely.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
