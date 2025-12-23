# Local Quality Workflow Pipeline

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

**Created**: 2025-11-28 (Evolution based on CI/CD Diagnostic Session)
**Pattern Source**: Unified local quality enforcement mirroring CI pipeline
**Problem Solved**: Tooling fragmentation and CI push failures

## Pipeline Specification

```pipeline-spec yaml
pipeline-spec:
  id: "local-quality-workflow"
  name: "Local Quality Workflow"
  category: "quality-assurance"
  trigger: "manual or pre-push"

  purpose: "Execute complete local quality validation mirroring CI pipeline"
  description: |
    Multi-step pipeline that executes the same quality checks locally that
    the CI/CD pipeline will run remotely. Prevents push failures by catching
    all issues before code leaves the developer's machine.

  agents:
    primary: "cicd-coordinator"
    supporting:
      - "quality-gate-enforcer"
      - "context-preservation-specialist"

  steps:
    - id: "hook-verification"
      name: "Verify Git Hooks"
      agent: "cicd-coordinator"
      action: "verify_hooks_installed"
      blocking: false
      on_failure: "warn_and_offer_install"
      timeout: "5s"
      outputs:
        - "hook_status"
        - "installation_recommendation"

    - id: "format-check"
      name: "Check Code Formatting"
      agent: "cicd-coordinator"
      action: "check_formatting"
      command: "mix format --check-formatted"
      blocking: true
      on_failure: "offer_auto_fix"
      timeout: "30s"
      fix_command: "mix format"
      outputs:
        - "format_status"
        - "unformatted_files"

    - id: "compile-dev"
      name: "Compile (dev)"
      agent: "cicd-coordinator"
      action: "compile_environment"
      command: "MIX_ENV=dev mix compile --warnings-as-errors --force"
      blocking: true
      on_failure: "show_warnings"
      timeout: "120s"
      outputs:
        - "dev_compile_status"
        - "dev_warnings"

    - id: "compile-test"
      name: "Compile (test)"
      agent: "cicd-coordinator"
      action: "compile_environment"
      command: "MIX_ENV=test mix compile --warnings-as-errors --force"
      blocking: true
      on_failure: "show_warnings"
      timeout: "120s"
      outputs:
        - "test_compile_status"
        - "test_warnings"

    - id: "compile-prod"
      name: "Compile (prod)"
      agent: "cicd-coordinator"
      action: "compile_environment"
      command: "MIX_ENV=prod mix compile --warnings-as-errors --force"
      blocking: true
      condition: "scope == ci-mirror"
      on_failure: "show_warnings"
      timeout: "120s"
      outputs:
        - "prod_compile_status"
        - "prod_warnings"

    - id: "credo-strict"
      name: "Credo Strict Mode"
      agent: "cicd-coordinator"
      action: "run_credo"
      command: "mix credo --strict"
      blocking: true
      on_failure: "show_violations"
      timeout: "120s"
      outputs:
        - "credo_status"
        - "credo_violations"

    - id: "static-analysis"
      name: "Static Analysis Gates"
      agent: "quality-gate-enforcer"
      action: "run_quality_gates"
      command: "mix quality.gates"
      blocking: true
      condition: "scope in [standard, full, ci-mirror]"
      on_failure: "show_violations"
      timeout: "60s"
      outputs:
        - "static_analysis_status"
        - "gate_violations"

    - id: "test-suite"
      name: "Test Suite"
      agent: "cicd-coordinator"
      action: "run_tests"
      command: "mix test --cover"
      blocking: true
      condition: "scope in [full, ci-mirror]"
      on_failure: "show_failures"
      timeout: "600s"
      outputs:
        - "test_status"
        - "test_failures"
        - "coverage_report"

    - id: "summary"
      name: "Generate Summary"
      agent: "cicd-coordinator"
      action: "generate_summary"
      blocking: false
      timeout: "5s"
      outputs:
        - "overall_status"
        - "actionable_guidance"

  scopes:
    quick:
      steps: ["hook-verification", "format-check", "compile-dev", "summary"]
      duration: "~10 seconds"
      use_case: "fast feedback during development"

    standard:
      steps: ["hook-verification", "format-check", "compile-dev", "compile-test", "credo-strict", "static-analysis", "summary"]
      duration: "~30-60 seconds"
      use_case: "recommended before push"

    full:
      steps: ["hook-verification", "format-check", "compile-dev", "compile-test", "credo-strict", "static-analysis", "test-suite", "summary"]
      duration: "~2-5 minutes"
      use_case: "thorough validation before important push"

    ci-mirror:
      steps: ["hook-verification", "format-check", "compile-dev", "compile-test", "compile-prod", "credo-strict", "static-analysis", "test-suite", "summary"]
      duration: "~5-10 minutes"
      use_case: "exact CI pipeline locally"

  success_criteria:
    - "All blocking steps pass"
    - "Zero compilation warnings"
    - "Zero Credo violations"
    - "All tests pass (if in scope)"
    - "All quality gates pass"

  failure_handling:
    compilation_warnings:
      guidance: "Run 'mix compile --force' to see warnings"
      action: "List specific files and warning types"
      escalation: "Suggest common fixes"

    credo_violations:
      guidance: "Run 'mix credo --strict' for details"
      action: "List violations by priority"
      escalation: "Suggest auto-fixes where available"

    test_failures:
      guidance: "Run 'mix test' to see failures"
      action: "List failing test files"
      escalation: "Suggest debugging approach"

    format_issues:
      guidance: "Run 'mix format' to auto-fix"
      action: "List unformatted files"
      escalation: "Offer auto-fix option"
```

## Execution Flow

```
┌─────────────────────────────────────────────────────────────────┐
│                 LOCAL QUALITY WORKFLOW PIPELINE                  │
├─────────────────────────────────────────────────────────────────┤
│                                                                  │
│  ┌─────────────────┐                                            │
│  │ Hook Verification│──┐  (non-blocking, warns if missing)      │
│  └─────────────────┘  │                                         │
│                        ▼                                         │
│  ┌─────────────────┐                                            │
│  │  Format Check   │───▶ FAIL? → Offer: mix format              │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐                                            │
│  │ Compile (dev)   │───▶ FAIL? → Show warnings, guide fix       │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐                                            │
│  │ Compile (test)  │───▶ FAIL? → Show warnings, guide fix       │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐  (ci-mirror only)                          │
│  │ Compile (prod)  │───▶ FAIL? → Show warnings, guide fix       │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐                                            │
│  │  Credo Strict   │───▶ FAIL? → Show violations, prioritize    │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐  (standard+ scopes)                        │
│  │ Static Analysis │───▶ FAIL? → Show gate failures             │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐  (full/ci-mirror scopes)                   │
│  │   Test Suite    │───▶ FAIL? → Show failures, guide debug     │
│  └─────────────────┘                                            │
│           │ PASS                                                │
│           ▼                                                      │
│  ┌─────────────────┐                                            │
│  │    SUMMARY      │                                            │
│  │  ✅ Ready to    │                                            │
│  │     push!       │                                            │
│  └─────────────────┘                                            │
│                                                                  │
└─────────────────────────────────────────────────────────────────┘
```

## CI Pipeline Alignment

This pipeline mirrors the GitHub Actions `quality-gates.yml` workflow:

| Local Step | CI Job | Command |
|------------|--------|---------|
| format-check | quality-format | `mix format --check-formatted` |
| compile-dev | quality-compile-dev | `MIX_ENV=dev mix compile --warnings-as-errors --force` |
| compile-test | quality-compile-test | `MIX_ENV=test mix compile --warnings-as-errors --force` |
| compile-prod | quality-compile-prod | `MIX_ENV=prod mix compile --warnings-as-errors --force` |
| credo-strict | quality-credo | `mix credo --strict` |
| static-analysis | quality-memory-safety, quality-timing-patterns, quality-todo-triage | `mix quality.gates` |
| test-suite | test-unit | `mix test --cover` |

## Output Examples

### Success Output
```
🏹 LOCAL QUALITY WORKFLOW - STANDARD SCOPE
═══════════════════════════════════════════

⚠️  Hook Verification: Git hooks NOT installed
   💡 Run: just hooks-install

✅ Format Check: All files formatted correctly (0.8s)

✅ Compile (dev): Zero warnings (12.3s)
   Modules compiled: 847

✅ Compile (test): Zero warnings (8.2s)
   Modules compiled: 847

✅ Credo Strict: All checks pass (4.1s)
   Files analyzed: 1,459

✅ Static Analysis: All gates pass (2.3s)
   Memory safety: ✅
   Timing patterns: ✅
   Guard functions: ✅
   TODO format: ✅

═══════════════════════════════════════════
🎯 READY TO PUSH - All quality gates passed
   Duration: 27.7s
   Scope: standard

💡 For CI-equivalent validation: /pre-push ci-mirror
```

### Failure Output
```
🏹 LOCAL QUALITY WORKFLOW - STANDARD SCOPE
═══════════════════════════════════════════

✅ Hook Verification: Hooks installed

✅ Format Check: All files formatted (0.8s)

❌ Compile (dev): 3 warnings detected (14.2s)

   apps/prismatic/lib/prismatic/foo.ex:42
     warning: variable `unused_var` is unused

   apps/prismatic/lib/prismatic/bar.ex:87
     warning: function `old_function/0` is deprecated

   apps/prismatic_web/lib/prismatic_web/live/baz.ex:123
     warning: alias `Unused.Module` is unused

═══════════════════════════════════════════
❌ BLOCKED - Compilation warnings detected

💡 To see warnings:
   mix compile --force

💡 CI will reject push with these warnings.
   Fix all warnings before pushing.

💡 Common fixes:
   - Remove unused variables/aliases
   - Update deprecated functions
   - Delete dead code
```

## Integration

### Command Integration
```bash
# Via /pre-push command
/pre-push              # Runs standard scope
/pre-push quick        # Runs quick scope
/pre-push full         # Runs full scope
/pre-push ci-mirror    # Runs ci-mirror scope
```

### Justfile Integration
```bash
# Via Justfile
just pre-commit        # Similar to /pre-push standard
just check             # Similar to /pre-push quick
just quality           # Similar to /pre-push standard without tests
```

### Direct Execution
```bash
# Manual pipeline execution (for advanced users)
mix format --check-formatted && \
MIX_ENV=dev mix compile --warnings-as-errors --force && \
MIX_ENV=test mix compile --warnings-as-errors --force && \
mix credo --strict && \
mix quality.gates && \
mix test
```

## Evolution Context

**Problem Identified**: CI/CD diagnostic (2025-11-28) found:
- No clear local workflow matching CI
- Developers unsure which commands to run
- Push failures due to misaligned checks

**Solution**: Pipeline that:
1. Executes exact CI checks locally
2. Provides clear, scoped options
3. Gives actionable failure guidance
4. Aligns with existing tooling

---

**Evolution Source**: CI/CD Diagnostic Session 2025-11-28
**Implementation Priority**: High
**Validation**: Mirrors .github/workflows/quality-gates.yml
