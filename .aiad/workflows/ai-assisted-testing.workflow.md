# AI-Assisted Testing Workflow

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Workflow Name**: AI-Assisted Testing
**Version**: 1.0.0
**Classification**: Quality Assurance Operations
**Domain**: Test Generation + Coverage Analysis
**Authority**: QA Specialist
**Created**: 2025-12-11
**Source**: Migrated from .claude/workflows/AI-ASSISTED-TESTING.md

## Workflow Specification

```yaml
workflow-spec:
  id: "ai-assisted-testing"
  name: "AI-Assisted Testing"
  version: "1.0.0"
  description: "Comprehensive test generation and quality assurance with AI agents achieving 80-90% faster test development while ensuring 90%+ coverage and edge case detection"

  agents:
    primary: "qa-testing-specialist"
    support:
      - "property-testing-specialist"
      - "elixir-core-specialist"
      - "integration-testing-specialist"

  commands:
    primary: "/test"
    integration:
      - "/coverage"
      - "/property-test"
      - "/regression"

  phases:
    - id: "planning"
      name: "Test Planning & Context Load"
      duration: "5min"
      actions:
        - "analyze_module"
        - "identify_test_categories"
        - "estimate_coverage"

    - id: "strategy"
      name: "Test Generation Strategy"
      duration: "5min"
      actions:
        - "define_test_structure"
        - "identify_edge_cases"
        - "plan_property_tests"

    - id: "unit_tests"
      name: "Unit Test Generation"
      duration: "25min"
      actions:
        - "generate_unit_tests"
        - "component_rendering_tests"
        - "helper_function_tests"

    - id: "integration_tests"
      name: "Integration Test Generation"
      duration: "20min"
      actions:
        - "generate_integration_tests"
        - "lifecycle_tests"
        - "edge_case_tests"

    - id: "property_tests"
      name: "Property-Based Testing"
      duration: "15min"
      actions:
        - "generate_property_tests"
        - "random_input_validation"
        - "invariant_verification"

    - id: "verification"
      name: "Quality Gates & Coverage"
      duration: "10min"
      actions:
        - "run_test_suite"
        - "verify_coverage"
        - "quality_gate_check"

  triggers:
    - type: "command"
      command: "/test"
    - type: "event"
      event: "feature_implemented"

  success_criteria:
    test_coverage: ">=90%"
    edge_case_detection: ">=85%"
    test_generation_speed: "80-90% faster"
```

## Overview

This workflow demonstrates comprehensive test generation and quality assurance with AI agents on the Prismatic Platform. From test planning to property-based testing, AI agents accelerate test development by 80-90% while ensuring 90%+ coverage and edge case detection.

## Key Benefits

- **80-90% faster test generation** (comprehensive test suites in minutes)
- **90%+ test coverage** (unit + integration + property-based)
- **Edge case detection** (AI identifies corner cases humans miss)
- **Quality-gated tests** (all tests must pass before completion)

## Phase 1: Test Planning & Context Load (5 minutes)

**Human Action**: Request test generation for module or feature

**AI Analysis**:
```markdown
## Test Planning Analysis

**Target Module**: `PrismaticWeb.Components.Flowbite.ToastNotification`
**Lines of Code**: 264 lines
**Current Coverage**: 0% (no tests)
**Target Coverage**: 95%+

**Test Categories**:
1. Unit Tests (15 tests, 30 minutes)
2. Integration Tests (8 tests, 20 minutes)
3. Property-Based Tests (5 tests, 15 minutes)

**Total Tests**: 28 tests
**Estimated Time**: 65 minutes (AI-generated) vs. 4-6 hours (manual)
```

## Phase 2: Test Generation Strategy (5 minutes)

**Strategy Definition**:

### Unit Tests Structure
- Component rendering tests
- Helper function tests
- LiveView integration tests

### Integration Tests Structure
- Full lifecycle tests
- Stacking behavior tests
- Edge case tests

### Property-Based Tests Structure
- Random sequences tests
- Edge case generation tests

## Phase 3: Unit Test Generation (25 minutes)

**Agent**: qa-testing-specialist generates comprehensive unit tests

**Test Categories**:
1. **Component Rendering** (4 tests)
   - Default position rendering
   - Multiple positions (top-right, top-left, bottom-right, bottom-left)
   - Multiple toasts in container
   - Custom CSS classes

2. **Helper Functions** (5 tests)
   - Position classes generation
   - Type background classes
   - Type text classes
   - Icon selection
   - Dismiss command generation

3. **LiveView Integration** (6 tests)
   - Toast addition to socket
   - Multiple toast stacking
   - Action button integration
   - Toast dismissal
   - Toast clearing
   - Auto-dismiss timing

## Phase 4: Integration Test Generation (20 minutes)

**Agent**: qa-testing-specialist generates integration tests

**Test Categories**:
1. **Full Lifecycle** (3 tests)
   - Toast appear and auto-dismiss
   - Dismiss button removes toast
   - Action button triggers event

2. **Stacking Behavior** (2 tests)
   - Multiple toasts stack vertically
   - Removing one doesn't affect others

3. **Edge Cases** (3 tests)
   - Empty message displays
   - Nil action map handling
   - Zero duration disables auto-dismiss

## Phase 5: Property-Based Testing (15 minutes)

**Agent**: property-testing-specialist generates PropCheck tests

**Property Tests**:
1. **Type Validation**
   - Any valid notification type renders
   - Any sequence of types produces valid toasts

2. **Position Validation**
   - Any valid position produces valid CSS
   - Invalid position defaults gracefully

3. **Duration Values**
   - Any duration 0-60000ms works
   - Duration 0 disables auto-dismiss

4. **ID Uniqueness**
   - Many toasts produce unique IDs
   - IDs are always strings

5. **Message Handling**
   - Any UTF-8 string renders
   - Messages up to 10000 chars work
   - Empty message is valid

## Phase 6: Quality Gates & Coverage Verification (10 minutes)

**Verification Commands**:
```bash
mix test
# 37 tests, 0 failures

mix test --cover
# Coverage: 96.2%

mix compile --warnings-as-errors
# 0 warnings

mix credo --strict
# All checks pass

mix quality.gates
# All gates pass
```

## Advanced Testing Patterns

### Pattern 1: Test-Driven Development (TDD) with AI

```
Human: "I want to implement user authentication. Generate tests first."
AI: [generates 42 tests covering all scenarios]
Human: [implements to make tests pass]
```

### Pattern 2: Mutation Testing

```
/test --mutation
# Identifies untested logic through mutation analysis
```

### Pattern 3: Fuzzing for Security

```
/test --fuzz --focus security
# XSS injection, SQL injection fuzzing
```

## AI Productivity Multipliers

| Task | AI Time | Manual Time | Savings |
|------|---------|-------------|---------|
| Test Planning | 5 min | 30 min | 83% |
| Unit Tests | 25 min | 2-3 hours | 85% |
| Integration Tests | 20 min | 2-3 hours | 85% |
| Property Tests | 15 min | 1-2 hours | 88% |
| Coverage Verification | 10 min | 30 min | 67% |

**Total Time Savings**: 80-90% compared to manual test development

## Troubleshooting

### Coverage Below 90%

```
/test --analyze-gaps
# Identifies uncovered lines and suggests tests
```

### Property Tests Failing

```
/test --debug-property <test_name>
# Diagnoses edge case failures
```

### Integration Tests Timeout

```
/test --optimize-timing
# Suggests timer mocking for faster tests
```

## Integration Points

- **AIAD Agents**: 4 specialist agents coordinated
- **Quality Gates**: Automatic coverage verification
- **CI/CD Pipeline**: Test execution in pipeline
- **PropCheck**: Property-based testing framework

---

**Classification**: Quality Assurance | **Authority**: QA Specialist | **Coverage Target**: 90%+

*Comprehensive AI-assisted testing workflow achieving 80-90% time savings with systematic coverage of unit, integration, and property-based tests.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
