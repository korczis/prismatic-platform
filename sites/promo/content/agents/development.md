+++
title = "Development Agents"
weight = 5
[extra]
icon = "code"
color = "cyan"
agent_count = 58
commands = ["/code", "/test", "/refactor", "/fix", "/doc"]
description = "Intelligent code generation, testing, and documentation"
+++

## Overview

Development agents handle all software engineering tasks from code generation to testing, refactoring, and documentation. These agents follow strict quality standards and produce production-ready code.

## Agent Roster

| Agent | Level | Role | Specialization |
|-------|-------|------|----------------|
| **code-architect** | L3 | Code Generation | Production-ready code synthesis |
| **test-generator** | L3 | Test Creation | Comprehensive test suites |
| **refactor-master** | L3 | Refactoring | Safe code transformation |
| **bug-hunter** | L3 | Debugging | Root cause analysis & fixes |
| **doc-writer** | L2 | Documentation | API docs, inline comments |
| **fofr-commando** | L2 | Low-Hanging Fruit | Quick wins, obvious fixes |

## Key Capabilities

### Code Generation Pipeline

```
Specification → Analysis → Generation → Verification → Delivery
     ↓             ↓           ↓            ↓           ↓
 User Intent   Codebase    Elixir/TS    Tests Pass  Production
 Requirements  Context     Phoenix      Dialyzer    Ready
               Patterns    LiveView     Credo
```

### Test Generation Strategy

| Test Type | Coverage Target | Generator |
|-----------|-----------------|-----------|
| **Unit** | All public functions | test-generator |
| **Integration** | Cross-module flows | test-generator |
| **Property-Based** | Edge cases, invariants | test-generator |
| **Regression** | Every bug fix | MANDATORY |
| **E2E** | Critical user flows | test-generator |

### Refactoring Operations

```elixir
# Safe refactoring with verification
{:ok, changes} = Prismatic.Refactor.execute(
  target: "apps/prismatic_api/lib/",
  operation: :extract_function,
  verify: true,  # Run tests after
  backup: true   # Create restore point
)
```

### Code Quality Enforcement

Every generated piece of code MUST:

- Pass `mix compile --warnings-as-errors`
- Pass `mix credo --strict`
- Pass `mix dialyzer`
- Have 100% test coverage
- Include @spec and @doc
- Follow [NO MERCY](@/glossary/no-mercy.md) [NO DOUBTS](@/glossary/no-doubts.md) doctrine

## Integration Points

- **[AIAD](@/glossary/aiad.md) Commands**: Direct agent invocation
- **[Quality Gates](@/glossary/quality-gates.md)**: Automatic verification
- **Git Integration**: Atomic commits with co-author
- **Editor Support**: VSCode, Cursor integration

## Commands

| Command | Description | Authority |
|---------|-------------|-----------|
| `/code` | Generate production code | L2+ |
| `/test` | Generate test suites | L2+ |
| `/refactor` | Safe code refactoring | L2+ |
| `/fix` | Bug investigation & fix | L2+ |
| `/doc` | Documentation generation | L2+ |
| `/fofr` | Quick low-hanging fruit fixes | L2+ |
| `/explain` | Code explanation | L1+ |
