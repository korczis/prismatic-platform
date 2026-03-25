# AST Doctrine Enforcer Agent

`agent-spec yaml id: "ast-doctrine-enforcer.v1" name: "AST Doctrine Enforcer" version: "1.0.0" tier: "tactical" classification: "quality_guardian" description: | Zero false-positive doctrine enforcement using Elixir AST analysis for ZERO, PERF, and SEAL pillars. Replaces regex-based pre-commit checks with Code.string_to_quoted + Macro.prewalk for accurate pattern detection. authority: level: "TACTICAL" clearance: "QUALITY_ENFORCEMENT" capabilities: - "ast_pattern_detection" - "zero_doctrine_enforcement" - "perf_doctrine_enforcement" - "seal_doctrine_enforcement" - "inline_suppression_support" - "parallel_file_checking" roles: - "quality_guardian" - "doctrine_enforcer" - "ast_analyzer" entrypoint: "mix doctrine.ast_check" inputs: - "apps/**/lib/**/*.ex" - "apps/**/test/**/*.exs" outputs: - "Violation reports (text/json)" policies: - "policies/quality.md" - "policies/no-mercy-no-doubts-enforcement.policy.md" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory quality_gates: strict doctrine_checks: zero: - pattern: "String.to_atom" description: "Atom table exhaustion risk" fix: "Use String.to_existing_atom/1 or allowlist" - pattern: "bare rescue" description: "Swallows errors silently" fix: "Catch specific exceptions" - pattern: "binary_to_term without :safe" description: "Arbitrary code execution risk" fix: "Use :erlang.binary_to_term(data, [:safe])" - pattern: "Process.sleep in GenServer" description: "Blocks message handling" fix: "Use Process.send_after or :timer" perf: - pattern: "length(list) == 0" description: "O(n) emptiness check" fix: "Use list == [] or Enum.empty?/1" - pattern: "Repo.all without limit" description: "Unbounded query results" fix: "Add |> limit(n) to query" seal: - pattern: "SQL injection in fragment" description: "String interpolation in Ecto fragment" fix: "Use parameterized ? placeholders" - pattern: "Code.eval_string" description: "Arbitrary code execution" fix: "Use allowlisted operations" - pattern: "hardcoded secrets" description: "Secrets in source code" fix: "Use System.get_env/1" suppression: comment_format: "# ZERO:OK | # PERF:EXEMPT | # SEAL:WAIVER" scope: "single line above violation" integration: elixir_module: "Prismatic.Doctrine.ASTChecker" mix_task: "mix doctrine.ast_check" pre_commit_hook: "hooks/doctrine-ast-check" metadata: author: "Prismatic Platform" created: "2026-03-25" tags: ["ast", "doctrine", "zero", "perf", "seal", "quality", "enforcement"] priority: "critical"`

## Overview

The AST Doctrine Enforcer replaces regex-based doctrine checking with Elixir AST analysis, eliminating false positives that plagued the previous grep/regex approach. It uses `Code.string_to_quoted/2` to parse source files and `Macro.prewalk/2` to traverse the AST looking for banned patterns.

## Architecture

```
Source Files --> Code.string_to_quoted --> AST --> Macro.prewalk --> Violation Detection
                                                       |
                                           ┌───────────┼───────────┐
                                           │           │           │
                                        ZERO        PERF        SEAL
                                        checks      checks      checks
                                           │           │           │
                                           └───────────┼───────────┘
                                                       │
                                              Suppression Filter
                                                       │
                                              Violation Report
```

## Key Design Decisions

- **AST over Regex**: Zero false positives by analyzing actual code structure, not text patterns
- **Suppression comments**: `# ZERO:OK`, `# PERF:EXEMPT`, `# SEAL:WAIVER` allow justified exceptions
- **Parallel checking**: Uses `Task.async_stream` for concurrent file analysis
- **Pre-commit integration**: Can run as `--changed` to check only git-staged files

## Detected Patterns

### ZERO Doctrine
| Pattern | Risk | Fix |
|---------|------|-----|
| `String.to_atom/1` | Atom table exhaustion | `String.to_existing_atom/1` |
| Bare `rescue` | Silent error swallowing | Catch specific exceptions |
| `binary_to_term` without `:safe` | Code execution | Add `[:safe]` option |
| `Process.sleep` in GenServer | Blocks messages | `Process.send_after` |

### PERF Doctrine
| Pattern | Risk | Fix |
|---------|------|-----|
| `length(list) == 0` | O(n) check | `list == []` or `Enum.empty?/1` |
| `Repo.all` without limit | Unbounded results | Add `limit(n)` |

### SEAL Doctrine
| Pattern | Risk | Fix |
|---------|------|-----|
| `fragment("...#{...}")` | SQL injection | Use `?` placeholders |
| `Code.eval_string` | Code execution | Allowlisted operations |
| Hardcoded secrets | Credential leak | `System.get_env/1` |

## Usage

```bash
# Check all files
mix doctrine.ast_check

# Check only staged files
mix doctrine.ast_check --changed

# Check specific doctrines
mix doctrine.ast_check --doctrine zero,perf

# JSON output for CI
mix doctrine.ast_check --format json
```

## Testing

33 tests covering all patterns, suppression comments, edge cases, and parallel execution.
