# ZERO Violation Remediation Guide

**Document Version**: 1.0.0  
**Last Updated**: 2026-05-30  
**Authority**: ARCHER SUPREME Mission — Production Blocker Resolution  
**Classification**: DEVELOPMENT OPERATIONS

---

## Overview

This guide provides comprehensive procedures for resolving the 5,394 ZERO doctrine violations identified during the ARCHER SUPREME 7-MR consolidation assessment. ZERO is a pre-commit BLOCKING pillar, meaning no code with violations can be deployed to production.

**Current Violation Status**:
- **Total Violations**: 5,394 across 4 applications
- **Production Impact**: BLOCKS deployment (ZERO is pre-commit blocking pillar)
- **Resolution Time Estimate**: 2-3 development days with regression testing

---

## Violation Categories & Remediation

### Category 1: PORT_ENV_BINARY (~2,000 violations)

**Description**: Binary environment strings in Port.open calls violate Elixir 1.15+ charlist requirements.

**Risk Level**: LOW (mechanical conversion, predictable behavior)

**Pattern Detection**:
```elixir
# ❌ VIOLATES ZERO - Binary env strings
Port.open({:spawn, "command"}, [:binary, env: [{"VAR", binary_value}]])
Port.open({:spawn_executable, "/path/to/exe"}, [env: [{"PATH", "/usr/bin"}]])
```

**Compliant Implementation**:
```elixir
# ✅ ZERO COMPLIANT - Charlist env strings  
Port.open({:spawn, ~c"command"}, [:binary, env: [{~c"VAR", ~c"charlist_value"}]])
Port.open({:spawn_executable, ~c"/path/to/exe"}, [env: [{~c"PATH", ~c"/usr/bin"}]])
```

**Automated Remediation**:
```bash
# Safe automated conversion (high confidence)
mix zero.fix --category=PORT_ENV_BINARY --auto-apply --dry-run

# Review generated patches before applying
mix zero.fix --category=PORT_ENV_BINARY --generate-patches --review

# Apply with regression tests
mix zero.fix --category=PORT_ENV_BINARY --auto-apply --with-regression-tests
```

**Testing Strategy**:
```elixir
# Required regression test pattern
defmodule PortEnvComplianceTest do
  use ExUnit.Case

  test "port environment variables use charlists" do
    env_vars = [{"PATH", "/usr/bin"}, {"HOME", "/home/user"}]
    
    # Verify charlist conversion
    assert [{~c"PATH", ~c"/usr/bin"}, {~c"HOME", ~c"/home/user"}] = 
           Enum.map(env_vars, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)
  end

  test "port spawn with charlist env executes correctly" do
    port = Port.open({:spawn, ~c"echo test"}, 
                     [:binary, env: [{~c"TEST_VAR", ~c"test_value"}]])
    
    assert is_port(port)
    Port.close(port)
  end
end
```

### Category 2: BARE_RESCUE (~2,500 violations)

**Description**: Rescue clauses without specific exception types prevent proper error handling.

**Risk Level**: MEDIUM (requires domain knowledge for proper exception types)

**Pattern Detection**:
```elixir
# ❌ VIOLATES ZERO - Bare rescue clause
try do
  risky_operation()
rescue
  e -> handle_error(e)
end

# ❌ VIOLATES ZERO - Catch-all rescue
try do
  network_call()
rescue
  _ -> :error
end
```

**Compliant Implementation**:
```elixir
# ✅ ZERO COMPLIANT - Specific exception types
try do
  risky_operation()
rescue
  ArgumentError -> handle_argument_error()
  RuntimeError -> handle_runtime_error()
  KeyError -> handle_missing_key()
end

# ✅ ZERO COMPLIANT - Network-specific exceptions
try do
  network_call()
rescue
  HTTPoison.Error -> :network_error
  Jason.DecodeError -> :parse_error
  MatchError -> :response_format_error
end
```

**Manual Remediation Process**:

1. **Analyze Exception Context**:
```bash
# Identify exception sources in each rescue block
mix zero.analyze --category=BARE_RESCUE --context-analysis
```

2. **Map Common Exception Types**:
```elixir
# Common patterns and appropriate exception types:

# File operations
try do
  File.read!(path)
rescue
  File.Error -> :file_not_found
end

# Database operations  
try do
  Repo.get!(User, id)
rescue
  Ecto.NoResultsError -> :user_not_found
  Ecto.Query.CastError -> :invalid_id_format
end

# JSON/API operations
try do
  Jason.decode!(json)
rescue
  Jason.DecodeError -> :invalid_json
end

# Network operations
try do
  HTTPoison.get!(url)
rescue
  HTTPoison.Error -> :network_failure
end
```

3. **Generate Exception Mapping**:
```bash
# Create mapping file for batch conversion
mix zero.map-exceptions --category=BARE_RESCUE --output=/tmp/exception_mapping.json

# Review and edit mapping file manually
$EDITOR /tmp/exception_mapping.json

# Apply mapping-based fixes
mix zero.fix --category=BARE_RESCUE --mapping=/tmp/exception_mapping.json
```

**Testing Strategy**:
```elixir
defmodule ExceptionHandlingTest do
  use ExUnit.Case

  describe "specific exception handling" do
    test "handles ArgumentError specifically" do
      result = try do
        String.to_integer("not_a_number")
      rescue
        ArgumentError -> :invalid_input
        ArithmeticError -> :math_error
      end
      
      assert result == :invalid_input
    end

    test "handles multiple exception types" do
      results = Enum.map([42, "invalid", nil], fn input ->
        try do
          process_input(input)
        rescue
          ArgumentError -> :argument_error
          FunctionClauseError -> :function_clause_error  
          RuntimeError -> :runtime_error
        end
      end)
      
      assert length(results) == 3
    end
  end
end
```

### Category 3: BARE_RAISE (~894 violations)

**Description**: String-based raise calls without proper defexception modules.

**Risk Level**: LOW-MEDIUM (mostly mechanical conversion, some domain analysis needed)

**Pattern Detection**:
```elixir
# ❌ VIOLATES ZERO - String-based raise
raise "User not found"
raise "Invalid configuration: #{config}"
raise "Database connection failed after #{attempts} attempts"
```

**Compliant Implementation**:
```elixir
# ✅ ZERO COMPLIANT - Proper defexception modules
defmodule UserNotFoundError do
  defexception [:user_id]
  
  def message(%{user_id: user_id}) do
    "User not found: #{user_id}"
  end
end

defmodule InvalidConfigurationError do
  defexception [:config_key, :config_value]
  
  def message(%{config_key: key, config_value: value}) do
    "Invalid configuration: #{key} = #{inspect(value)}"
  end
end

defmodule DatabaseConnectionError do
  defexception [:attempts, :last_error]
  
  def message(%{attempts: attempts, last_error: error}) do
    "Database connection failed after #{attempts} attempts. Last error: #{inspect(error)}"
  end
end

# Usage:
raise UserNotFoundError, user_id: user_id
raise InvalidConfigurationError, config_key: "database_url", config_value: config
raise DatabaseConnectionError, attempts: 3, last_error: last_error
```

**Semi-Automated Remediation**:

1. **Extract Error Messages and Context**:
```bash
# Analyze all bare raise calls
mix zero.extract-raises --output=/tmp/raises_analysis.json

# Group by message pattern
mix zero.group-raises --input=/tmp/raises_analysis.json --output=/tmp/raise_groups.json
```

2. **Generate Exception Module Templates**:
```bash
# Create defexception modules for common patterns
mix zero.generate-exceptions --input=/tmp/raise_groups.json --output=lib/exceptions/
```

3. **Apply Automated Conversions**:
```bash
# Convert simple string raises to module raises  
mix zero.fix --category=BARE_RAISE --auto-apply --with-exception-modules
```

**Common Exception Module Patterns**:
```elixir
# Generic application errors
defmodule PrismaticError do
  defexception [:message, :reason, :context]
  
  def new(message, reason \\ nil, context \\ %{}) do
    %__MODULE__{message: message, reason: reason, context: context}
  end
end

# Domain-specific errors
defmodule ValidationError do
  defexception [:field, :value, :constraint]
  
  def message(%{field: field, value: value, constraint: constraint}) do
    "Validation failed for field '#{field}': #{inspect(value)} violates #{constraint}"
  end
end

defmodule AuthenticationError do
  defexception [:user_id, :reason]
  
  def message(%{user_id: user_id, reason: reason}) do
    "Authentication failed for user #{user_id}: #{reason}"
  end
end

defmodule ConfigurationError do
  defexception [:component, :setting, :expected, :actual]
  
  def message(%{component: component, setting: setting, expected: expected, actual: actual}) do
    "Configuration error in #{component}: #{setting} expected #{expected}, got #{actual}"
  end
end
```

**Testing Strategy**:
```elixir
defmodule ExceptionModuleTest do
  use ExUnit.Case

  describe "custom exception modules" do
    test "UserNotFoundError provides structured message" do
      error = %UserNotFoundError{user_id: 123}
      assert Exception.message(error) == "User not found: 123"
    end

    test "exception modules preserve context" do
      error = %ValidationError{
        field: "email", 
        value: "invalid", 
        constraint: "email format"
      }
      
      assert error.field == "email"
      assert error.value == "invalid"
      assert String.contains?(Exception.message(error), "email")
    end

    test "exception modules can be raised and caught" do
      assert_raise UserNotFoundError, "User not found: 999", fn ->
        raise UserNotFoundError, user_id: 999
      end
    end
  end
end
```

---

## Application-Specific Remediation

### apps/prismatic (Primary Scope - ~65% violations)

**High-Priority Files** (estimated violation density):
```
lib/prismatic/
├── core/ (estimated 800 violations)
│   ├── port_handlers.ex (PORT_ENV_BINARY heavy)
│   ├── error_handling.ex (BARE_RESCUE heavy)
│   └── validation.ex (BARE_RAISE heavy)
├── osint/ (estimated 600 violations)
│   ├── adapters/ (PORT_ENV_BINARY for external tools)
│   └── pipeline/ (BARE_RESCUE for API calls)
└── web/ (estimated 400 violations)
    ├── controllers/ (BARE_RESCUE for request handling)
    └── live/ (BARE_RAISE for user feedback)
```

**Remediation Strategy**:
```bash
# Phase 1: Core infrastructure (blocking other work)
mix zero.fix --app=prismatic --path="lib/prismatic/core/" --priority=high

# Phase 2: OSINT adapters (external tool integration)  
mix zero.fix --app=prismatic --path="lib/prismatic/osint/" --priority=medium

# Phase 3: Web layer (user-facing)
mix zero.fix --app=prismatic --path="lib/prismatic/web/" --priority=low
```

### apps/sparkline (Secondary Scope - ~20% violations)

**Focus Areas**:
- Chart rendering (PORT_ENV_BINARY for image generation)
- Data processing (BARE_RESCUE for malformed data)
- Export functionality (BARE_RAISE for file operations)

```bash
# Focused remediation for sparkline
mix zero.fix --app=sparkline --focus=rendering,processing,export
```

### apps/prismatic_ir_pvm (Runtime Scope - ~10% violations)

**Focus Areas**:
- VM execution (PORT_ENV_BINARY for process spawning)
- Runtime error handling (BARE_RESCUE for VM errors)
- State management (BARE_RAISE for invalid states)

```bash
# VM-specific remediation patterns
mix zero.fix --app=prismatic_ir_pvm --vm-safe --with-state-validation
```

### apps/prismatic_supervisor (Control Plane - ~5% violations)

**Focus Areas**:
- Supervisor restart logic (BARE_RESCUE for child failures)  
- Health monitoring (BARE_RAISE for critical states)
- Service coordination (PORT_ENV_BINARY for service spawning)

```bash
# Supervisor-specific patterns (high reliability required)
mix zero.fix --app=prismatic_supervisor --supervisor-safe --high-reliability
```

---

## Quality Assurance & Testing

### Regression Testing Protocol

**Required for Each Fix**:
1. **Unit Tests**: Verify specific fix doesn't break functionality
2. **Integration Tests**: Ensure error handling still works end-to-end  
3. **Property Tests**: Validate exception handling across input space
4. **Performance Tests**: Confirm no performance regression

**Automated Test Generation**:
```bash
# Generate regression tests for ZERO fixes
mix zero.generate-tests --category=ALL --output=test/zero_regression/

# Run ZERO-specific test suite
mix test --focus-tag=zero_compliance

# Property-based testing for exception handling
mix property_test --focus-tag=zero_exception_handling
```

### Validation Criteria

**Fix Acceptance Criteria**:
- ✅ Specific exception types identified and properly handled
- ✅ Error messages preserve original information  
- ✅ Exception context includes debugging information
- ✅ Backward compatibility maintained for calling code
- ✅ Performance impact <5% regression
- ✅ Test coverage maintained or improved

**Quality Gates**:
```bash
# Pre-commit validation (ZERO fixes must pass)
mix zero.validate --strict
mix compile --warnings-as-errors
mix credo --strict
mix test --coverage --min-coverage=90
```

---

## Risk Management

### Low-Risk Fixes (70% of violations)

**Categories**:
- PORT_ENV_BINARY: Mechanical string→charlist conversion
- Simple BARE_RAISE: Direct string→defexception conversion
- Single-exception BARE_RESCUE: Clear exception type mapping

**Approval Process**: Automated with test validation

### Medium-Risk Fixes (25% of violations)

**Categories**:
- Multi-exception BARE_RESCUE: Requires exception type analysis
- Complex BARE_RAISE: Message parsing and context extraction needed
- Cross-app boundary exceptions: Integration testing required

**Approval Process**: Code review + manual testing

### High-Risk Fixes (5% of violations)

**Categories**:
- Complex rescue blocks with side effects
- Exception handling in supervision trees
- Error propagation across OTP boundaries
- Performance-critical exception paths

**Approval Process**: Pair programming + extensive testing + performance validation

### Rollback Procedures

**If ZERO fixes cause issues**:
```bash
# Emergency rollback to pre-ZERO-fix state
git checkout HEAD~1 -- [affected_files]

# Restore specific violation (temporary)
mix zero.restore-violation --file=[file] --line=[line] --type=[violation_type]

# Re-apply fix with additional safety
mix zero.fix --file=[file] --safe-mode --with-extensive-tests
```

---

## Progress Tracking

### Violation Resolution Dashboard

```bash
# Real-time violation count
watch -n 60 'mix zero.audit --summary'

# Progress by category  
mix zero.progress --by-category --chart

# Progress by application
mix zero.progress --by-app --trend

# Estimated completion time
mix zero.estimate --based-on-velocity
```

### Milestone Tracking

**Day 1 Target**: 1,800 violations resolved (33%)
- All PORT_ENV_BINARY violations (automated fixes)
- Simple BARE_RAISE violations (automated fixes)
- 300 straightforward BARE_RESCUE violations

**Day 2 Target**: 3,600 violations resolved (67%)  
- Complex BARE_RAISE violations (semi-automated)
- 1,500 BARE_RESCUE violations (manual mapping)
- Integration testing for Day 1 fixes

**Day 3 Target**: 5,394 violations resolved (100%)
- Remaining 894 high-risk BARE_RESCUE violations
- Comprehensive regression testing
- Production readiness validation

### Quality Metrics

**Track Throughout Resolution**:
- Test coverage (maintain >90%)
- Performance impact (<5% regression)
- Code complexity (no significant increase)
- Error handling completeness (improve where possible)

---

## Post-Resolution Validation

### Complete ZERO Compliance Verification

```bash
# Final comprehensive audit (must return 0 violations)
mix zero.audit --comprehensive --strict

# Cross-app integration testing
mix test --focus-tag=zero_integration

# Performance regression testing
mix benchmark --compare-pre-zero

# Production simulation testing
mix test --tag=production_simulation
```

### Documentation Updates

**Required Documentation**:
1. **Exception handling guide** (for future development)
2. **Common exception patterns** (reusable modules)
3. **Testing patterns** (for exception scenarios)
4. **Performance impact analysis** (before/after metrics)

### Future Prevention

**Enhanced Development Workflow**:
```bash
# Pre-commit hook enhancement for ZERO prevention
echo "mix zero.audit --changed-files" >> .githooks/pre-commit.d/76-zero-prevention.sh

# IDE integration for real-time ZERO detection
mix zero.lsp-integration --editor=vscode,neovim

# CI/CD integration for ZERO gate
mix zero.ci-gate --blocking --fast-fail
```

---

## Emergency Procedures

### Critical Production Issue During Resolution

**If ZERO fixes cause production issues**:

1. **Immediate Response** (<5 minutes):
```bash
# Emergency rollback to last known good state
just production-rollback --emergency --reason="ZERO_FIX_REGRESSION"

# Verify rollback success
just production-health-check --critical
```

2. **Issue Analysis** (<15 minutes):
```bash
# Identify problematic ZERO fix
git log --grep="ZERO" --since="24 hours ago" --format=oneline

# Isolate specific fix causing issue
git bisect start HEAD HEAD~10 -- [affected_files]
```

3. **Targeted Resolution** (<30 minutes):
```bash
# Revert specific problematic fix
git revert [problematic_commit]

# Re-apply safer version of fix
mix zero.fix --file=[file] --safe-mode --conservative
```

### Alternative Deployment Strategy

**If ZERO resolution extends beyond timeline**:

1. **Emergency Production Override** (security patches only):
```bash
PRISMATIC_EMERGENCY_DEPLOY=1 \
ZERO_VIOLATIONS_ACKNOWLEDGED=1 \
EMERGENCY_JUSTIFICATION="Critical security patch" \
just deploy-production
```

2. **Staged Resolution Deployment**:
```bash
# Deploy subset with resolved violations
just deploy-production --scope=zero-compliant-apps

# Continue resolution in staging for remaining apps
just continue-zero-resolution --staging-only
```

---

## Summary

**ZERO Violation Resolution is mandatory for production deployment**. This guide provides:

- ✅ **Comprehensive remediation strategy** for all 3 violation categories
- ✅ **Risk assessment and mitigation** for 5,394 specific violations  
- ✅ **Quality assurance protocols** to prevent regression
- ✅ **Progress tracking and milestone management**
- ✅ **Emergency procedures** for critical scenarios

**Estimated Timeline**: 2-3 development days with proper testing
**Success Criteria**: Zero violations detected by `mix zero.audit --comprehensive`
**Quality Gate**: All fixes must pass regression testing and maintain performance SLAs

---

**Document Classification**: DEVELOPMENT OPERATIONS  
**Review Cycle**: After each major ZERO remediation effort  
**Authority**: ARCHER SUPREME Mission Documentation  
**Next Review**: Upon completion of current remediation effort

*This guide is part of the production deployment readiness assessment and must be followed completely before production deployment.*