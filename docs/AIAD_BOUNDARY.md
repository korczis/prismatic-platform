# AIAD Boundary Enforcement

**Version**: 1.0.0
**Last Updated**: 2026-01-25
**Authority**: Platform Architecture

---

## Overview

This document defines the strict boundary rules for AIAD (AI-Assisted Development) access within the Prismatic platform. These rules ensure that Perimeter and Platform products can access AIAD functionality without breaking product boundaries.

## Core Principle

**Perimeter code MUST NOT import/use internal AIAD runtime modules directly.**

All AIAD access MUST go through the single authorized facade: `Sparkline.AIAD.Facade`

## Boundary Rules

### ✅ ALLOWED: Facade Access

```elixir
defmodule Sparkline.Perimeter.Analyzer do
  alias Sparkline.AIAD.Facade

  def analyze_entity(entity) do
    Facade.execute_task("entity_analyzer", %{
      entity: entity,
      analysis_type: "compliance_check"
    })
  end

  def get_agent_list do
    Facade.list_perimeter_modules()
  end
end
```

### ❌ FORBIDDEN: Direct AIAD Import

```elixir
defmodule Sparkline.Perimeter.BadAnalyzer do
  # This will be caught by boundary checker
  import PrismaticAgents.Runtime
  alias PrismaticAgents.TaskRouter
  use PrismaticAgents.Behaviour

  def analyze_entity(entity) do
    # Direct AIAD usage - VIOLATION
    execute_task("analyzer", entity)
  end
end
```

## AIAD Facade Interface

The `Sparkline.AIAD.Facade` module provides the following controlled access:

### Module Introspection
```elixir
# List modules by product domain
Facade.list_perimeter_modules()
Facade.list_platform_modules()
Facade.list_shared_modules()

# Get module metadata
Facade.get_module_metadata(SomeModule)
```

### Task Execution
```elixir
# Execute AIAD tasks through facade
Facade.execute_task(agent_id, task_params)
```

### Boundary Validation
```elixir
# Validate boundary compliance
Facade.validate_boundaries(file_changes)
```

### Dependency Analysis
```elixir
# Analyze cross-boundary dependencies
Facade.get_cross_boundary_deps(module)
Facade.analyze_coupling()
```

## Enforcement Mechanism

### 1. Static Analysis
The boundary checker (`scripts/check_boundaries.sh`) scans all source files for:
- Direct imports of `PrismaticAgents.*`
- Runtime calls without facade
- Cross-boundary violations

### 2. CI/CD Integration
```yaml
# .gitlab-ci.yml
aiad_boundary_check:
  stage: test
  script:
    - ./scripts/check_boundaries.sh --aiad
  rules:
    - if: '$CI_MERGE_REQUEST_ID'
```

### 3. Pre-commit Hooks
Git hooks automatically validate AIAD access patterns before commits.

## Violation Examples and Fixes

### Violation: Direct Import
```elixir
# WRONG
defmodule Sparkline.Perimeter.Service do
  import PrismaticAgents.Runtime  # Direct import

  def process(data) do
    execute_task("processor", data)
  end
end
```

```elixir
# CORRECT
defmodule Sparkline.Perimeter.Service do
  alias Sparkline.AIAD.Facade     # Use facade

  def process(data) do
    Facade.execute_task("processor", data)
  end
end
```

### Violation: Runtime Usage Without Facade
```elixir
# WRONG
def analyze_risk(entity) do
  # Direct call to AIAD internals
  PrismaticAgents.TaskRouter.route_task("risk_analyzer", entity)
end
```

```elixir
# CORRECT
def analyze_risk(entity) do
  # Use facade for all AIAD access
  Sparkline.AIAD.Facade.execute_task("risk_analyzer", %{entity: entity})
end
```

## Testing AIAD Access

### Mock the Facade
```elixir
defmodule Sparkline.PerimeterTest do
  use ExUnit.Case
  import Mox

  test "analyzes entity through AIAD facade" do
    expect(Sparkline.AIAD.FacadeMock, :execute_task, fn
      "entity_analyzer", %{entity: _} ->
        {:ok, %{risk_score: 0.8}}
    end)

    result = Sparkline.Perimeter.Analyzer.analyze_entity("example.com")
    assert {:ok, %{risk_score: 0.8}} = result
  end
end
```

## Architecture Rationale

### Why a Single Facade?

1. **Controlled Access**: Single point of entry for all AIAD functionality
2. **Boundary Enforcement**: Prevents direct coupling to internal AIAD modules
3. **Evolution Safety**: AIAD internals can change without breaking products
4. **Audit Trail**: All AIAD access is logged and traceable
5. **Testing**: Easy to mock/stub for testing

### Why Not Multiple Facades?

Multiple facades would create:
- Configuration complexity
- Inconsistent access patterns
- Difficulty in boundary enforcement
- Audit trail fragmentation

## Validation Commands

### Check AIAD Boundaries
```bash
# Check all AIAD access patterns
./scripts/check_boundaries.sh --aiad

# Generate detailed report
./scripts/check_boundaries.sh --aiad --report aiad_boundaries.json

# Get fix suggestions
./scripts/check_boundaries.sh --aiad --fix
```

### Verify Specific File
```bash
./scripts/verify_commit_scope.sh --check-scope lib/sparkline/perimeter/analyzer.ex
```

## Emergency Override

In critical situations, AIAD boundaries can be bypassed using commit trailers:

```bash
git commit -m "perimeter: Emergency fix for AIAD integration

Cross-Scope-Override: true
Justification: Production failure requires direct AIAD access bypass
Approved-By: platform-team
Ticket: INCIDENT-2026-002" --no-verify
```

**Note**: Emergency overrides are logged and require post-incident cleanup.

## Monitoring and Metrics

### Boundary Violation Tracking
- CI/CD pipeline tracks violations per merge request
- Weekly reports on boundary health
- Automated alerts for new violations

### Facade Usage Metrics
- Task execution counts through facade
- Performance impact monitoring
- Error rates and failure patterns

---

## Contact

**Team**: Platform Architecture
**Scope**: AIAD Boundary Enforcement
**Authority**: Strategic Command

For AIAD access questions or boundary rule changes, contact the Platform Architecture team.

---

*This boundary enforcement is critical for maintaining product separation while preserving AIAD functionality. All violations must be addressed before merge.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
