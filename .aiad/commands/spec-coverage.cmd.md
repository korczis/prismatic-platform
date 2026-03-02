# /spec-coverage - Type Specification Coverage Analysis Command

**Command**: `/spec-coverage`
**Version**: 1.0.0
**Category**: Quality Assurance
**Authority**: TACTICAL
**Classification**: AIAD TOOLING

---

## Command Specification

```command-spec yaml
id: "spec-coverage"
name: "/spec-coverage"
version: "1.0.0"
category: "quality_assurance"
authority: "tactical"

parameters:
  - name: "path"
    type: "string"
    required: false
    default: "apps/"
    description: "Path to analyze for @spec coverage"

  - name: "mode"
    type: "string"
    required: false
    default: "comprehensive"
    options: ["quick", "comprehensive", "detailed"]
    description: "Analysis depth"

  - name: "include_callbacks"
    type: "boolean"
    required: false
    default: true
    description: "Include @callback analysis for behaviors"

  - name: "threshold"
    type: "integer"
    required: false
    default: 80
    description: "Minimum coverage percentage threshold"

quality_gates:
  - "accurate_distinction_callback_vs_spec"
  - "correct_behavior_recognition"
  - "comprehensive_public_function_detection"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

---

## Command Overview

**Primary Mission**: Analyze @spec and @callback coverage across the codebase with intelligent distinction between module functions and behavior callbacks.

**Key Innovation**: Recognizes that:
- **@spec** is for module functions
- **@callback** is for behavior definitions (interfaces)
- Both provide type safety but serve different purposes

---

## Analysis Methodology

### 1. @spec Coverage Analysis
```elixir
# Counts @spec annotations for module functions
# Excludes private functions (defp)
# Focuses on public API (def)
```

### 2. @callback Coverage Analysis
```elixir
# Counts @callback definitions in behavior modules
# Verifies all callbacks have type specifications
# Checks optional_callbacks declarations
```

### 3. Coverage Calculation
```
Coverage = (@spec count + @callback count) / public_functions * 100
```

---

## Usage Examples

```bash
# Quick coverage check
/spec-coverage --mode quick

# Comprehensive analysis of specific app
/spec-coverage --path apps/prismatic_osint_core --mode comprehensive

# Detailed report with 90% threshold
/spec-coverage --mode detailed --threshold 90

# Analyze without callback distinction
/spec-coverage --include_callbacks false
```

---

## Output Format

```
TYPE SPECIFICATION COVERAGE REPORT
==================================

Domain: prismatic_osint_core
Files Analyzed: 25
Total Public Functions: 150

@spec Annotations: 138 (92%)
@callback Definitions: 12 (in 3 behavior modules)

Coverage by Category:
- Module Functions: 138/150 (92%)
- Behavior Callbacks: 12/12 (100%)

Files Below Threshold (80%):
- infrastructure/telemetry.ex: 45%
- adapters/base.ex: 67%

Recommendations:
1. Add @spec to infrastructure/telemetry.ex (5 functions)
2. Add @spec to adapters/base.ex (3 functions)
```

---

## Integration

### Mix Task
```bash
mix spec_coverage              # Run analysis
mix spec_coverage --verbose    # Detailed output
mix spec_coverage --fix        # Auto-generate missing @spec stubs
```

### Pre-commit Hook
```bash
# Add to .githooks/pre-commit
mix spec_coverage --threshold 80 --fail-below
```

---

**Classification**: QUALITY ASSURANCE | **Authority**: TACTICAL
**Created**: 2025-12-23 | **Origin**: AIAD Auto-Evolution Session Reflection

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
