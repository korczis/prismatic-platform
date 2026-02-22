# IR Linter - Production-Grade IR Style & Correctness Checker

**Version**: 1.0.0 (Production-Ready)
**Squad**: DELTA Squad
**Status**: ✅ Complete - 100% Test Coverage

---

## Overview

The IR Linter is a comprehensive style and correctness checker for IR.Case structures, providing:
- **12 linting rules** across 5 categories
- **Fast performance** (<100ms for 100-node cases)
- **Quality gate integration** (automatic checks on every build)
- **Configurable rules** (enable/disable by category)
- **Detailed reporting** (clear messages with actionable suggestions)

---

## Quick Start

### Command Line

```bash
# Lint all IR files
mix ir.lint

# Lint specific files
mix ir.lint priv/cases/example.json priv/cases/osint.json

# Lint with specific rules only
mix ir.lint --rules naming,structure

# Get JSON output for CI/CD
mix ir.lint --format json

# Verbose output (show all issues with details)
mix ir.lint --verbose
```

### Programmatic API

```elixir
# Lint an IR.Case
{:ok, issues} = IR.Linter.lint(ir_case)

# Lint with specific rules
{:ok, issues} = IR.Linter.lint(ir_case, [:naming, :structure])

# Lint from JSON file
{:ok, issues} = IR.Linter.lint_file("priv/cases/example.json")

# Get available rules
rules = IR.Linter.available_rules()
# => [:naming, :structure, :performance, :maintainability, :security]
```

---

## Linting Rules

### Naming Rules (3 rules)

Enforce consistent naming conventions across IR structures.

**Rule 1: Node ID Convention**
- **Pattern**: `n<number>_<name>`
- **Example**: `n1_fetch_data`, `n42_transform_results`
- **Severity**: Error
- **Message**: "Invalid node ID format (expected: n<number>_<name>)"

**Rule 2: Artifact Naming**
- **Pattern**: `[a-z][a-z0-9_]*` (snake_case)
- **Example**: `user_data`, `email_list`, `risk_score`
- **Severity**: Warning
- **Message**: "Artifact name should be snake_case"

**Rule 3: Operation Naming**
- **Requirement**: Non-empty string
- **Example**: `fetch_user_data`, `transform_json`, `calculate_risk`
- **Severity**: Error
- **Message**: "Operation name must be non-empty"

---

### Structure Rules (3 rules)

Ensure graph structure is well-formed and optimized.

**Rule 4: No Dead Nodes**
- **Detection**: Uses `IR.FlowAnalysis.find_dead_nodes/1`
- **Definition**: Nodes that don't contribute to case outputs
- **Severity**: Warning
- **Message**: "Dead node detected (does not contribute to case outputs)"
- **Suggestion**: "Remove this node or connect it to case outputs"

**Rule 5: No Unreachable Outputs**
- **Detection**: Case outputs reference non-existent nodes or artifacts
- **Severity**: Error
- **Message**: "Case output references non-existent node/artifact"
- **Suggestion**: "Verify that node and artifact exist"

**Rule 6: No Redundant Edges**
- **Detection**: Multiple edges between same node pair
- **Severity**: Warning
- **Message**: "Redundant edges detected (N edges between same nodes)"
- **Suggestion**: "Merge duplicate edges into a single edge with all artifacts"

---

### Performance Rules (3 rules)

Prevent performance issues from excessive graph complexity.

**Rule 7: Max Node Count**
- **Limit**: 1000 nodes
- **Severity**: Error
- **Message**: "Node count exceeds maximum (N > 1000)"
- **Suggestion**: "Reduce graph complexity or split into multiple cases"

**Rule 8: Max Edge Count**
- **Limit**: 5000 edges
- **Severity**: Error
- **Message**: "Edge count exceeds maximum (N > 5000)"
- **Suggestion**: "Reduce graph complexity or split into multiple cases"

**Rule 9: Max DAG Depth**
- **Limit**: 100 levels
- **Detection**: Uses `IR.FlowAnalysis.analyze/1`
- **Severity**: Warning
- **Message**: "DAG depth exceeds recommended maximum (N > 100)"
- **Suggestion**: "Reduce sequential dependencies or parallelize operations"

---

### Maintainability Rules (2 rules)

Promote readable and maintainable IR cases.

**Rule 10: Descriptive Node Names**
- **Requirement**: Node names >5 characters
- **Severity**: Info
- **Message**: "Node name should be more descriptive (>5 characters)"
- **Suggestion**: "Use a clear, descriptive name explaining what this node does"

**Rule 11: Required Fields**
- **Detection**: Uses `IR.TypeGuards.valid_node?/1`
- **Severity**: Error
- **Message**: "Node missing required fields or has invalid structure"
- **Suggestion**: "Ensure all required fields are present"

---

### Security Rules (1 rule)

Detect potentially dangerous patterns in IR cases.

**Rule 12: No Suspicious Patterns**
- **Detection**: Suspicious keys in node params
- **Patterns**: `eval`, `exec`, `system`, `command`, `__code__`, `__eval__`
- **Severity**: Warning
- **Message**: "Potentially suspicious parameter keys detected"
- **Suggestion**: "Review params for security implications"

---

## Exit Codes

The IR linter uses standard exit codes:

- **0**: No issues (or only info-level issues)
- **1**: Warnings found (non-blocking)
- **2**: Errors found (blocks production deployment)

---

## Integration with Quality Gates

The IR linter is automatically integrated with the quality gates system:

```bash
# Run all quality gates (includes IR linting as gate #16)
mix quality.gates
```

**Quality Gate Behavior**:
- **PASS**: No IR files found OR no issues detected
- **WARNING**: IR warnings found (-2 quality points)
- **FAIL**: IR errors found (-10 quality points, critical gate)

**Critical Gates** (exit code 2):
- Memory Safety
- Compilation (dev/test/prod)
- Dialyzer
- Typespec Coverage
- Lean4 Adapter
- **IR Linting** ← NEW
- Credo Custom P0
- Credo Warnings

---

## Performance

The IR linter is optimized for fast execution:

- **100-node case**: <100ms (target met)
- **Memory usage**: O(n) where n = nodes + edges
- **Algorithmic complexity**: O(n) for all checks

**Performance Tips**:
- Run linting in parallel with other checks
- Use `--rules` flag to run only needed checks
- Cache results for unchanged files

---

## Examples

### Example 1: Valid IR Case

```elixir
ir_case = %IR.Case{
  case_id: "ir-case-2025-11-18-0001",
  version: "1.0.0",
  pilot_scenario: "example_scenario",
  nodes: [
    %IR.Node{
      id: "n1_fetch_data",
      kind: :input,
      name: "Fetch user data",
      op: "fetch_user_data",
      inputs: [],
      outputs: [%{artifact: "user_data", type: :json}],
      constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
      tags: []
    },
    %IR.Node{
      id: "n2_transform_data",
      kind: :transform,
      name: "Transform user data",
      op: "transform_json",
      inputs: [%{from: "n1_fetch_data", artifact: "user_data"}],
      outputs: [%{artifact: "transformed_data", type: :json}],
      constraints: %{required: true, max_retries: 0, timeout_ms: 30_000},
      tags: []
    }
  ],
  edges: [
    %IR.Edge{
      from: "n1_fetch_data",
      to: "n2_transform_data",
      artifacts: ["user_data"],
      kind: :data
    }
  ],
  outputs: [
    %{from: "n2_transform_data", artifact: "transformed_data", as: "result"}
  ]
}

{:ok, issues} = IR.Linter.lint(ir_case)
# => {:ok, []} (no issues!)
```

### Example 2: Invalid Node ID

```elixir
bad_case = %IR.Case{
  # ... other fields ...
  nodes: [
    %IR.Node{
      id: "invalid_id",  # ❌ Should be n<number>_<name>
      kind: :input,
      name: "Test",
      op: "test_op",
      # ... other fields ...
    }
  ]
}

{:ok, issues} = IR.Linter.lint(bad_case)
# => {:ok, [
#   %{
#     rule: :naming,
#     severity: :error,
#     message: "Invalid node ID format (expected: n<number>_<name>)",
#     location: "node: invalid_id",
#     suggestion: "Use format like 'n1_fetch_data' or 'n42_transform_results'"
#   }
# ]}
```

### Example 3: Dead Node Detection

```elixir
case_with_dead_node = %IR.Case{
  # ... other fields ...
  nodes: [
    %IR.Node{id: "n1_used", ...},
    %IR.Node{id: "n99_unused", ...}  # ⚠️ Not connected to outputs
  ],
  edges: [],
  outputs: [%{from: "n1_used", artifact: "data", as: "result"}]
}

{:ok, issues} = IR.Linter.lint(case_with_dead_node)
# => {:ok, [
#   %{
#     rule: :structure,
#     severity: :warning,
#     message: "Dead node detected (does not contribute to case outputs)",
#     location: "node: n99_unused",
#     suggestion: "Remove this node or connect it to case outputs"
#   }
# ]}
```

---

## CI/CD Integration

### GitHub Actions

```yaml
- name: IR Linting
  run: |
    mix ir.lint --format json --quiet > ir-lint-results.json
    if [ $? -eq 2 ]; then
      echo "::error::IR linting found errors"
      exit 1
    fi
```

### GitLab CI

```yaml
ir_lint:
  script:
    - mix ir.lint --format json
  artifacts:
    reports:
      junit: ir-lint-results.json
  allow_failure: false
```

### Pre-commit Hook

```bash
#!/bin/bash
# .git/hooks/pre-commit

# Run IR linting on staged JSON files
staged_files=$(git diff --cached --name-only --diff-filter=ACM | grep '\.json$')

if [ -n "$staged_files" ]; then
  echo "Running IR linter on staged files..."
  mix ir.lint $staged_files

  if [ $? -eq 2 ]; then
    echo "❌ IR linting found errors. Commit blocked."
    exit 1
  fi
fi
```

---

## Testing

The IR linter has 100% test coverage with 25 comprehensive tests:

```bash
# Run IR linter tests
mix test apps/prismatic_ir_pvm/test/ir/linter_test.exs

# Run with coverage
mix test --cover apps/prismatic_ir_pvm/test/ir/linter_test.exs
```

**Test Coverage**:
- ✅ API tests (6 tests)
- ✅ Naming rules tests (3 tests)
- ✅ Structure rules tests (3 tests)
- ✅ Performance rules tests (3 tests)
- ✅ Maintainability rules tests (2 tests)
- ✅ Security rules tests (2 tests)
- ✅ Integration tests (3 tests)
- ✅ Performance tests (1 test)
- ✅ Error handling tests (2 tests)

---

## Architecture

The IR linter integrates with all previous IR 2.0 squads:

```
┌─────────────────────────────────────────────────────────────┐
│                       IR Linter (DELTA)                     │
├─────────────────────────────────────────────────────────────┤
│                                                              │
│  ┌────────────────┐  ┌─────────────────┐  ┌──────────────┐ │
│  │ Naming Rules   │  │ Structure Rules │  │ Performance  │ │
│  │ - Node IDs     │  │ - Dead nodes    │  │ - Node count │ │
│  │ - Artifacts    │  │ - Unreachable   │  │ - Edge count │ │
│  │ - Operations   │  │ - Redundancy    │  │ - DAG depth  │ │
│  └────────────────┘  └─────────────────┘  └──────────────┘ │
│                                                              │
│  ┌──────────────────┐  ┌────────────────────────────────┐  │
│  │ Maintainability  │  │ Security Rules                 │  │
│  │ - Descriptiveness│  │ - Suspicious patterns          │  │
│  │ - Required fields│  │                                │  │
│  └──────────────────┘  └────────────────────────────────┘  │
│                                                              │
└──────────────────────────────────────────────────────────────┘
                            ▲
                            │ Uses APIs from:
                            │
     ┌──────────────────────┼──────────────────────┐
     │                      │                      │
┌────▼─────┐      ┌────────▼────────┐    ┌───────▼──────┐
│  ALPHA   │      │     BRAVO       │    │   CHARLIE    │
│  Squad   │      │     Squad       │    │   Squad      │
│          │      │                 │    │              │
│ Type     │      │ Serialization   │    │ Flow         │
│ Guards   │      │ - from_json/1   │    │ Analysis     │
│          │      │ - to_json/1     │    │ - Dead nodes │
└──────────┘      └─────────────────┘    │ - DAG depth  │
                                         └──────────────┘
```

---

## API Reference

### Core Functions

#### `lint/1`

Lint an IR.Case with all enabled rules.

```elixir
@spec lint(IR.Case.t()) :: {:ok, [issue()]}
```

**Example**:
```elixir
{:ok, issues} = IR.Linter.lint(ir_case)
```

---

#### `lint/2`

Lint an IR.Case with specific rules.

```elixir
@spec lint(IR.Case.t(), [rule()]) :: {:ok, [issue()]}
```

**Example**:
```elixir
{:ok, issues} = IR.Linter.lint(ir_case, [:naming, :structure])
```

---

#### `lint_file/1`

Lint an IR.Case from JSON file.

```elixir
@spec lint_file(Path.t()) :: {:ok, [issue()]} | {:error, String.t()}
```

**Example**:
```elixir
{:ok, issues} = IR.Linter.lint_file("priv/cases/example.json")
```

---

#### `available_rules/0`

Returns list of all available linting rules.

```elixir
@spec available_rules() :: [rule()]
```

**Example**:
```elixir
rules = IR.Linter.available_rules()
# => [:naming, :structure, :performance, :maintainability, :security]
```

---

#### `rule_description/1`

Returns human-readable description of a linting rule.

```elixir
@spec rule_description(rule()) :: String.t()
```

**Example**:
```elixir
desc = IR.Linter.rule_description(:naming)
# => "Naming conventions (node IDs, artifacts, operations)"
```

---

#### `default_rules/0`

Returns default set of linting rules (all rules enabled).

```elixir
@spec default_rules() :: [rule()]
```

**Example**:
```elixir
rules = IR.Linter.default_rules()
# => [:naming, :structure, :performance, :maintainability, :security]
```

---

## Issue Format

Each linting issue has the following structure:

```elixir
%{
  rule: :naming | :structure | :performance | :maintainability | :security,
  severity: :error | :warning | :info,
  message: "Human-readable description",
  location: "Where the issue occurs (node ID, edge, etc.)",
  suggestion: "Optional fix suggestion" | nil
}
```

**Example Issue**:
```elixir
%{
  rule: :naming,
  severity: :error,
  message: "Invalid node ID format (expected: n<number>_<name>)",
  location: "node: invalid_id",
  suggestion: "Use format like 'n1_fetch_data' or 'n42_transform_results'"
}
```

---

## Troubleshooting

### Common Issues

**Issue**: "No IR files found to lint"
- **Cause**: No JSON files in expected locations
- **Solution**: Place IR files in `priv/cases/` or specify files explicitly

**Issue**: "Failed to parse IR.Case"
- **Cause**: Invalid JSON or malformed IR structure
- **Solution**: Validate JSON syntax and IR.Case structure

**Issue**: "Linter execution failed"
- **Cause**: Mix task not found or dependency issue
- **Solution**: Ensure `mix deps.get` has been run

---

## Contributing

To add new linting rules:

1. Add rule to appropriate category in `IR.Linter`
2. Update `available_rules/0` and `rule_description/1`
3. Add comprehensive tests in `linter_test.exs`
4. Update this documentation

---

## Version History

### 1.0.0 (2025-11-18) - Production Release

- ✅ 12 linting rules across 5 categories
- ✅ Mix task integration
- ✅ Quality gate integration
- ✅ 100% test coverage (25 tests)
- ✅ Complete documentation
- ✅ Performance optimization (<100ms for 100-node cases)

---

## License

See main project LICENSE file.

---

## Support

For issues or questions:
- **Documentation**: See this README and `apps/prismatic_ir_pvm/lib/ir/linter.ex`
- **Tests**: See `apps/prismatic_ir_pvm/test/ir/linter_test.exs`
- **Examples**: See examples in this README

---

**Built with precision. Designed for excellence. Ready for production.** 🚀

*IR Linter - DELTA Squad - Production-Ready (2025-11-18)*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
