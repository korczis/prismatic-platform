# Healing Plan - Stabilization Hotfix

**Generated**: 2025-10-09 from MCP diagnostic scan **Status**: CRITICAL - Multiple compile warnings
blocking CI

## Top 5 Critical Errors

### 1. Conflicting Behaviours - PrologAgent & Lean4Agent

- **Files**: `lib/prismatic/agents/validation/prolog_agent.ex:1`, `lib/prismatic/agents/validation/lean4_agent.ex:1`
- **Error**: Both GenServer and Prismatic.Agents.Behaviour define init/1 and terminate/2
- **Fix**: Create behavior adapter to resolve conflict - use `@behaviour GenServer` and implement
  custom behavior via delegation
- **Impact**: Critical - prevents compilation with --warnings-as-errors
- **Test**: Add agent startup tests for validation agents

### 2. Never-matching Error Clauses

- **Files**: Multiple validation modules
- **Error**: {:error, reason} clauses will never match due to functions always returning {:ok, ...}
- **Fix**: Remove dead error clauses or update functions to actually return errors
- **Impact**: High - type violations indicate dead code
- **Test**: Add property tests to verify error handling paths

### 3. System.uptime/0 Undefined Function

- **File**: `lib/prismatic/analytics.ex:402`
- **Error**: System.uptime/0 is undefined or private
- **Fix**: Replace with `:erlang.statistics(:wall_clock)` or `System.monotonic_time(:second) - start_time`
- **Impact**: Medium - breaks analytics health summary
- **Test**: Add analytics health test

### 4. Blackboard.put/4 Wrong Arity

- **File**: `lib/prismatic/policy/mcp_prefer.ex:78`
- **Error**: Prismatic.Kernel.Blackboard.put/4 undefined, available: put/3
- **Fix**: Remove extra argument or implement put/4 wrapper
- **Impact**: Medium - breaks MCP execution recording
- **Test**: Add blackboard operation tests

### 5. Unused Variables & Module Attributes

- **Files**: Multiple across healing, validation, analytics modules
- **Error**: Variables and @attributes defined but never used
- **Fix**: Prefix with underscore or remove if truly unused
- **Impact**: Low - code cleanliness
- **Test**: Use credo to prevent new unused vars

## Healing Strategy

1. **Stop the Bleed**: Fix behavior conflicts first (blocks compilation)
1. **Type Safety**: Remove never-matching clauses
1. **Function Fixes**: Replace undefined functions with working alternatives
1. **Code Cleanup**: Prefix unused vars, remove dead attributes
1. **Test Coverage**: Add smoke tests for all fixed modules

## Self-Healing Rules

- **Pattern**: Conflicting behaviors → Create adapter module
- **Pattern**: Never-matching error clause → Function always succeeds, remove clause
- **Pattern**: Undefined function → Find Elixir/OTP equivalent
- **Pattern**: Wrong arity → Check function signature, adjust call
- **Pattern**: Unused variable → Prefix with underscore

## Next Actions

1. Fix behavior conflicts in validation agents
1. Replace System.uptime/0 with working alternative
1. Fix Blackboard.put arity mismatch
1. Clean unused variables systematically
1. Run tests to verify fixes work

This healing plan will be tracked and executed automatically as the system learns to repair itself.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
