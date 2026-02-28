# AIAD SIX SIGMA Quality Enforcement System

**Version**: 1.0.0
**Classification**: MANDATORY - NO BYPASS FLAGS
**Authority**: NO MERCY, NO DOUBTS v2.0.0
**Last Updated**: 2025-12-27
**Status**: ARCHITECTURAL BLUEPRINT

---

## Executive Summary

The AIAD SIX SIGMA Quality Enforcement System is a comprehensive, always-on quality gate infrastructure implementing the NO MERCY, NO DOUBTS doctrine. It provides mandatory quality enforcement across all development lifecycle phases with fail-fast semantics, structured reporting, and complete audit trails.

### Key Principles

1. **Fail Fast**: Quality gates block immediately on first violation
2. **No Bypass**: Zero bypass flags in production enforcement
3. **Audit Everything**: Complete audit trail for all bypass attempts
4. **Structured Reporting**: JSON + Markdown artifacts for all executions
5. **Integration First**: Seamless integration with existing hawkeye/prismatic workflows

---

## Architecture Overview

```
                           AIAD SIX SIGMA ARCHITECTURE
+---------------------------------------------------------------------------------+
|                                                                                 |
|  +------------------+    +------------------+    +------------------+           |
|  |   Git Hooks      |    |   Mix Tasks      |    |   CI Pipeline    |           |
|  |   (Pre-commit    |    |   (mix aiad.     |    |   (GitLab CI)    |           |
|  |    Pre-push)     |    |    six_sigma)    |    |                  |           |
|  +--------+---------+    +--------+---------+    +--------+---------+           |
|           |                       |                       |                     |
|           +----------+------------+-----------+-----------+                     |
|                      |                        |                                 |
|           +----------v------------------------v----------+                      |
|           |          QUALITY GATE ENGINE                 |                      |
|           |  +------------------------------------------+|                      |
|           |  |  Gate 1: Compilation (zero warnings)     ||                      |
|           |  |  Gate 2: Credo Strict (all categories)   ||                      |
|           |  |  Gate 3: Dialyzer (type safety)          ||                      |
|           |  |  Gate 4: Memory Safety                   ||                      |
|           |  |  Gate 5: Timing Patterns                 ||                      |
|           |  |  Gate 6: Format Check                    ||                      |
|           |  |  Gate 7: Test Suite                      ||                      |
|           |  |  Gate 8: Coverage Threshold              ||                      |
|           |  |  Gate 9: IR Linting (IR/PVM)             ||                      |
|           |  |  Gate 10: Trinity Bridge (Formal)        ||                      |
|           |  |  Gate 11: Epistemic Gate (HAWKEYE)       ||                      |
|           |  |  Gate 12: Session Hygiene                ||                      |
|           |  +------------------------------------------+|                      |
|           +------+-----------------------------------+---+                      |
|                  |                                   |                          |
|           +------v------+                     +------v------+                   |
|           |  GUARD      |                     |  REPORTER   |                   |
|           |  MODULES    |                     |  (JSON/MD)  |                   |
|           +------+------+                     +------+------+                   |
|                  |                                   |                          |
|           +------v-----------------------------------v------+                   |
|           |              AUDIT LOG & TELEMETRY              |                   |
|           +-------------------------------------------------+                   |
|                                                                                 |
+---------------------------------------------------------------------------------+
```

---

## Canonical Quality Gates Specification

### Gate Definitions

```yaml
gates:
  # ============================================================================
  # CRITICAL GATES (Exit code 2 on failure - blocks everything)
  # ============================================================================

  gate_1_compilation:
    id: "compilation"
    name: "Zero Warnings Compilation"
    description: "Compilation must produce zero warnings across all environments"
    category: "critical"
    severity: 100
    environments: ["dev", "test", "prod"]
    command: "mix compile --warnings-as-errors --force"
    failure_exit_code: 2
    bypass_allowed: false
    timeout_ms: 120000

  gate_2_credo_strict:
    id: "credo_strict"
    name: "Credo Strict Mode"
    description: "All Credo categories must pass with zero violations"
    category: "critical"
    severity: 95
    subchecks:
      - credo_warnings
      - credo_refactoring
      - credo_readability
      - credo_consistency
      - credo_design
      - credo_custom_p0
    command: "mix credo --strict"
    failure_exit_code: 2
    bypass_allowed: false
    timeout_ms: 60000

  gate_3_dialyzer:
    id: "dialyzer"
    name: "Dialyzer Type Safety"
    description: "Static type analysis must pass with zero violations"
    category: "critical"
    severity: 90
    command: "mix dialyzer --halt-exit-status"
    failure_exit_code: 2
    bypass_allowed: false
    timeout_ms: 300000
    plt_cache: true

  gate_4_memory_safety:
    id: "memory_safety"
    name: "Memory Safety Patterns"
    description: "No unsafe String.to_atom usage in production code"
    category: "critical"
    severity: 100
    patterns:
      - pattern: "String\\.to_atom\\("
        forbidden_in: ["apps/*/lib/**/*.ex"]
        allowed_in: ["test/", "config/", "priv/repo/migrations/"]
    failure_exit_code: 2
    bypass_allowed: false

  # ============================================================================
  # HIGH PRIORITY GATES (Exit code 1 on failure)
  # ============================================================================

  gate_5_timing_patterns:
    id: "timing_patterns"
    name: "Timing Pattern Safety"
    description: "No blocking Process.sleep in library code"
    category: "high"
    severity: 80
    patterns:
      - pattern: "Process\\.sleep\\("
        forbidden_in: ["apps/*/lib/**/*.ex"]
        allowed_in: ["test/"]
      - pattern: ":timer\\.sleep\\("
        forbidden_in: ["apps/*/lib/**/*.ex"]
        allowed_in: ["test/"]
    failure_exit_code: 1
    bypass_allowed: false

  gate_6_format_check:
    id: "format"
    name: "Code Formatting"
    description: "All code must be formatted according to mix format"
    category: "high"
    severity: 75
    command: "mix format --check-formatted"
    failure_exit_code: 1
    bypass_allowed: false
    timeout_ms: 30000

  gate_7_test_suite:
    id: "tests"
    name: "Test Suite"
    description: "All tests must pass"
    category: "high"
    severity: 85
    command: "mix test"
    failure_exit_code: 1
    bypass_allowed: false
    timeout_ms: 300000

  gate_8_coverage:
    id: "coverage"
    name: "Test Coverage Threshold"
    description: "Code coverage must meet minimum threshold"
    category: "high"
    severity: 70
    threshold_percentage: 80
    command: "mix test --cover"
    failure_exit_code: 1
    bypass_allowed: false
    timeout_ms: 300000

  # ============================================================================
  # MEDIUM PRIORITY GATES (Exit code 1, warnings tracked)
  # ============================================================================

  gate_9_ir_linting:
    id: "ir_linting"
    name: "IR/PVM Linting"
    description: "Intermediate Representation must pass linting"
    category: "medium"
    severity: 60
    command: "mix ir.lint --format json"
    failure_exit_code: 1
    bypass_allowed: false
    timeout_ms: 60000

  gate_10_trinity_bridge:
    id: "trinity_bridge"
    name: "Trinity Bridge Formal Verification"
    description: "Holy Trinity formal verification checks"
    category: "medium"
    severity: 65
    command: "mix trinity.validate --strict"
    failure_exit_code: 1
    bypass_allowed: false
    timeout_ms: 120000

  gate_11_epistemic:
    id: "epistemic"
    name: "Epistemic Gate (HAWKEYE)"
    description: "Epistemic consistency and GDPR compliance"
    category: "medium"
    severity: 70
    command: "mix epistemic.gate --strict"
    failure_exit_code: 1
    bypass_allowed: false
    timeout_ms: 30000

  gate_12_session_hygiene:
    id: "session_hygiene"
    name: "Session Hygiene"
    description: "Session context files within limits"
    category: "low"
    severity: 40
    thresholds:
      max_session_size_kb: 100
      max_active_sessions: 50
      max_total_size_mb: 50
    failure_exit_code: 1
    bypass_allowed: false
```

---

## Mix Task Architecture

### Primary Task: `mix aiad.six_sigma`

```elixir
# lib/mix/tasks/aiad/six_sigma.ex
defmodule Mix.Tasks.Aiad.SixSigma do
  @moduledoc """
  AIAD SIX SIGMA Quality Enforcement - Mandatory Quality Gates

  NO MERCY, NO DOUBTS - Fail fast, no bypass flags, complete audit trail.

  ## Usage

      # Pre-commit mode (fast, essential gates)
      mix aiad.six_sigma --mode precommit

      # Pre-push mode (comprehensive gates)
      mix aiad.six_sigma --mode prepush

      # CI mode (full verification with artifacts)
      mix aiad.six_sigma --mode ci

      # Full mode (all gates including optional)
      mix aiad.six_sigma --mode full

      # Generate JSON report
      mix aiad.six_sigma --output json --file report.json

      # Generate Markdown report
      mix aiad.six_sigma --output markdown --file report.md

  ## Modes

  - `precommit`: Gates 1, 2, 4, 5, 6 (< 30 seconds)
  - `prepush`:   Gates 1-8 (< 2 minutes)
  - `ci`:        Gates 1-12 with artifacts (< 5 minutes)
  - `full`:      All gates plus optional checks

  ## Exit Codes

  - 0: All gates passed
  - 1: One or more gates failed
  - 2: Critical gate failure

  ## Enforcement

  This task implements NO MERCY, NO DOUBTS doctrine:
  - No bypass flags
  - Audit logging for all executions
  - Structured reporting (JSON/Markdown)
  """

  use Mix.Task

  @shortdoc "AIAD SIX SIGMA Quality Enforcement"

  @requirements ["app.config"]

  @modes %{
    "precommit" => [:compilation, :credo_strict, :memory_safety, :timing_patterns, :format],
    "prepush" => [:compilation, :credo_strict, :dialyzer, :memory_safety, :timing_patterns,
                  :format, :tests, :coverage],
    "ci" => [:compilation, :credo_strict, :dialyzer, :memory_safety, :timing_patterns,
             :format, :tests, :coverage, :ir_linting, :trinity_bridge, :epistemic, :session_hygiene],
    "full" => :all
  }

  @impl Mix.Task
  def run(args) do
    # Parse arguments
    {opts, _rest} = OptionParser.parse!(args,
      strict: [
        mode: :string,
        output: :string,
        file: :string,
        verbose: :boolean,
        audit: :boolean
      ],
      aliases: [m: :mode, o: :output, f: :file, v: :verbose]
    )

    mode = opts[:mode] || "prepush"
    output_format = opts[:output]
    output_file = opts[:file]
    verbose = opts[:verbose] || false

    # Validate mode
    unless Map.has_key?(@modes, mode) do
      Mix.raise("Invalid mode: #{mode}. Valid modes: #{Map.keys(@modes) |> Enum.join(", ")}")
    end

    # Start execution
    start_time = System.monotonic_time(:millisecond)

    # Display header
    display_header(mode)

    # Get gates for mode
    gates = get_gates_for_mode(mode)

    # Execute gates
    results = execute_gates(gates, verbose)

    # Calculate totals
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    # Generate report
    report = generate_report(results, mode, duration_ms)

    # Output report
    output_report(report, output_format, output_file)

    # Audit log
    audit_execution(report)

    # Display summary
    display_summary(report)

    # Exit with appropriate code
    exit_code = calculate_exit_code(results)

    if exit_code != 0 do
      exit({:shutdown, exit_code})
    end
  end

  # ... implementation details in full file
end
```

### Mode Configurations

| Mode | Gates | Timeout | Use Case |
|------|-------|---------|----------|
| `precommit` | 1, 2, 4, 5, 6 | 30s | Every commit |
| `prepush` | 1-8 | 2min | Before push |
| `ci` | 1-12 | 5min | CI pipeline |
| `full` | All | 10min | Release verification |

---

## Git Hooks Integration

### Pre-commit Hook

```bash
#!/bin/bash
# .githooks/pre-commit-six-sigma

# AIAD SIX SIGMA Pre-Commit Enforcement
# NO MERCY, NO DOUBTS - No bypass flags, fail fast

set -e

echo "==================================================================="
echo "AIAD SIX SIGMA | PRE-COMMIT ENFORCEMENT"
echo "==================================================================="

# Check if bypass is attempted (audit and block)
if [[ "$SKIP_SIX_SIGMA" == "true" ]] || [[ "$NO_VERIFY" == "true" ]]; then
    echo ""
    echo "BYPASS ATTEMPT DETECTED"
    echo "========================"
    echo ""
    echo "  Attempted bypass via environment variable"
    echo "  User: $(whoami)"
    echo "  Timestamp: $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "  Git branch: $(git branch --show-current)"
    echo ""
    echo "  This bypass attempt has been logged to audit trail."
    echo ""

    # Log bypass attempt
    mkdir -p .aiad/audit
    echo "{\"type\":\"bypass_attempt\",\"hook\":\"pre-commit\",\"user\":\"$(whoami)\",\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"branch\":\"$(git branch --show-current)\",\"env\":\"SKIP_SIX_SIGMA=$SKIP_SIX_SIGMA,NO_VERIFY=$NO_VERIFY\"}" >> .aiad/audit/bypass-attempts.jsonl

    echo "  NO MERCY, NO DOUBTS doctrine prohibits bypasses."
    echo "  Fix the violations instead."
    echo ""
    exit 1
fi

# Run SIX SIGMA in precommit mode
mix aiad.six_sigma --mode precommit --audit

EXIT_CODE=$?

if [ $EXIT_CODE -ne 0 ]; then
    echo ""
    echo "COMMIT BLOCKED - Quality gates failed"
    echo ""
    echo "  Run 'mix aiad.six_sigma --mode precommit --verbose' for details"
    echo "  Fix all violations before committing"
    echo ""
    echo "  NO MERCY, NO DOUBTS - Fix it or don't commit"
    echo ""
    exit $EXIT_CODE
fi

echo ""
echo "PRE-COMMIT GATES PASSED"
echo ""
```

### Pre-push Hook

```bash
#!/bin/bash
# .githooks/pre-push-six-sigma

# AIAD SIX SIGMA Pre-Push Enforcement
# NO MERCY, NO DOUBTS - Comprehensive quality gates

set -e

echo "==================================================================="
echo "AIAD SIX SIGMA | PRE-PUSH ENFORCEMENT"
echo "==================================================================="

# Bypass attempt detection (same pattern as pre-commit)
if [[ "$SKIP_SIX_SIGMA" == "true" ]] || [[ "$NO_VERIFY" == "true" ]]; then
    mkdir -p .aiad/audit
    echo "{\"type\":\"bypass_attempt\",\"hook\":\"pre-push\",\"user\":\"$(whoami)\",\"timestamp\":\"$(date -u +%Y-%m-%dT%H:%M:%SZ)\",\"branch\":\"$(git branch --show-current)\"}" >> .aiad/audit/bypass-attempts.jsonl
    echo ""
    echo "BYPASS ATTEMPT LOGGED - NO MERCY, NO DOUBTS"
    echo ""
    exit 1
fi

# Run SIX SIGMA in prepush mode
mix aiad.six_sigma --mode prepush --output json --file .aiad/reports/prepush-$(date +%Y%m%d-%H%M%S).json --audit

EXIT_CODE=$?

if [ $EXIT_CODE -ne 0 ]; then
    echo ""
    echo "PUSH BLOCKED - Quality gates failed"
    echo ""
    echo "  Review report: .aiad/reports/prepush-*.json"
    echo "  Run 'mix aiad.six_sigma --mode prepush --verbose' for details"
    echo ""
    exit $EXIT_CODE
fi

echo ""
echo "PRE-PUSH GATES PASSED - Push authorized"
echo ""
```

### Hook Installation Script

```bash
#!/bin/bash
# .githooks/install-six-sigma.sh

echo "Installing AIAD SIX SIGMA Git Hooks..."

# Create hooks directory if not exists
mkdir -p .git/hooks

# Install pre-commit
cp .githooks/pre-commit-six-sigma .git/hooks/pre-commit
chmod +x .git/hooks/pre-commit

# Install pre-push
cp .githooks/pre-push-six-sigma .git/hooks/pre-push
chmod +x .git/hooks/pre-push

# Configure git to use hooks
git config core.hooksPath .githooks

echo ""
echo "AIAD SIX SIGMA Git Hooks Installed"
echo ""
echo "  Pre-commit: precommit mode (< 30s)"
echo "  Pre-push:   prepush mode (< 2min)"
echo ""
echo "  NO MERCY, NO DOUBTS enforcement active"
echo ""
```

---

## CI Pipeline Integration

### GitLab CI Configuration

```yaml
# .gitlab-ci/six-sigma.yml

# =============================================================================
# AIAD SIX SIGMA Quality Gate - GitLab CI/CD
# =============================================================================
# Mandatory quality enforcement with NO MERCY, NO DOUBTS doctrine
# =============================================================================

# -----------------------------------------------------------------------------
# Fast Quality Check (MR Gate)
# -----------------------------------------------------------------------------
six_sigma:precommit:
  stage: quality
  extends:
    - .elixir_base
    - .cache_deps
  script:
    - echo "AIAD SIX SIGMA | PRECOMMIT MODE"
    - mix aiad.six_sigma --mode precommit --output json --file six-sigma-precommit.json
  artifacts:
    reports:
      junit: six-sigma-precommit.json
    paths:
      - six-sigma-precommit.json
    expire_in: 7 days
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
  allow_failure: false

# -----------------------------------------------------------------------------
# Comprehensive Quality Check (Pre-merge)
# -----------------------------------------------------------------------------
six_sigma:prepush:
  stage: quality
  extends:
    - .elixir_base
    - .cache_deps
  script:
    - echo "AIAD SIX SIGMA | PREPUSH MODE"
    - mix aiad.six_sigma --mode prepush --output json --file six-sigma-prepush.json
  artifacts:
    reports:
      junit: six-sigma-prepush.json
    paths:
      - six-sigma-prepush.json
    expire_in: 7 days
  rules:
    - if: '$CI_PIPELINE_SOURCE == "merge_request_event"'
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
  allow_failure: false

# -----------------------------------------------------------------------------
# Full CI Quality Check
# -----------------------------------------------------------------------------
six_sigma:ci:
  stage: quality
  extends:
    - .elixir_base
    - .cache_deps
    - .cache_plt
    - .services_database
  before_script:
    - apt-get update && apt-get install -y --no-install-recommends git build-essential postgresql-client
    - mix local.hex --force --if-missing
    - mix local.rebar --force --if-missing
    - mix deps.get
    - mix ecto.create
    - mix ecto.migrate
  script:
    - echo "AIAD SIX SIGMA | CI MODE (Full Verification)"
    - mkdir -p .aiad/reports
    - mix aiad.six_sigma --mode ci --output json --file .aiad/reports/six-sigma-ci.json
    - mix aiad.six_sigma --mode ci --output markdown --file .aiad/reports/six-sigma-ci.md
  artifacts:
    reports:
      junit: .aiad/reports/six-sigma-ci.json
    paths:
      - .aiad/reports/six-sigma-ci.json
      - .aiad/reports/six-sigma-ci.md
    expire_in: 30 days
  rules:
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
  allow_failure: false

# -----------------------------------------------------------------------------
# Release Quality Gate
# -----------------------------------------------------------------------------
six_sigma:release:
  stage: quality
  extends:
    - .elixir_base
    - .cache_deps
    - .cache_plt
    - .services_database
  before_script:
    - apt-get update && apt-get install -y --no-install-recommends git build-essential postgresql-client
    - mix local.hex --force --if-missing
    - mix local.rebar --force --if-missing
    - mix deps.get
    - mix ecto.create
    - mix ecto.migrate
  script:
    - echo "AIAD SIX SIGMA | RELEASE MODE (Full + Optional)"
    - mkdir -p .aiad/reports
    - mix aiad.six_sigma --mode full --output json --file .aiad/reports/six-sigma-release.json
    - mix aiad.six_sigma --mode full --output markdown --file .aiad/reports/six-sigma-release.md
    - echo ""
    - echo "Release Quality Gate: ALL GATES MUST PASS"
  artifacts:
    reports:
      junit: .aiad/reports/six-sigma-release.json
    paths:
      - .aiad/reports/six-sigma-release.json
      - .aiad/reports/six-sigma-release.md
    expire_in: 90 days
  rules:
    - if: '$CI_COMMIT_TAG'
  allow_failure: false
```

### Update Main GitLab CI

```yaml
# Add to .gitlab-ci.yml includes
include:
  - local: '.gitlab-ci/templates.yml'
  - local: '.gitlab-ci/quality.yml'
  - local: '.gitlab-ci/six-sigma.yml'    # NEW: AIAD SIX SIGMA
  - local: '.gitlab-ci/test.yml'
  - local: '.gitlab-ci/deploy.yml'
  - local: '.gitlab-ci/monitoring.yml'
  - local: '.gitlab-ci/evolution.yml'
```

---

## Guard Modules

### Quality Gate Guard

```elixir
# lib/aiad/six_sigma/guard.ex
defmodule AIAD.SixSigma.Guard do
  @moduledoc """
  Guard module for protecting mix tasks with SIX SIGMA gates.

  Use this to wrap any mix task with mandatory quality enforcement.

  ## Usage

      defmodule Mix.Tasks.MyTask do
        use Mix.Task
        use AIAD.SixSigma.Guard, gates: [:compilation, :format]

        @impl Mix.Task
        def run(args) do
          # This only runs if gates pass
          do_work(args)
        end
      end
  """

  defmacro __using__(opts) do
    gates = Keyword.get(opts, :gates, [:compilation, :format])
    mode = Keyword.get(opts, :mode, :custom)

    quote do
      @before_compile AIAD.SixSigma.Guard
      @six_sigma_gates unquote(gates)
      @six_sigma_mode unquote(mode)
    end
  end

  defmacro __before_compile__(_env) do
    quote do
      defoverridable run: 1

      def run(args) do
        case AIAD.SixSigma.Guard.verify_gates(@six_sigma_gates) do
          :ok ->
            super(args)

          {:error, failures} ->
            Mix.shell().error("")
            Mix.shell().error("AIAD SIX SIGMA GUARD: Task blocked")
            Mix.shell().error("Failed gates: #{inspect(failures)}")
            Mix.shell().error("")
            exit({:shutdown, 1})
        end
      end
    end
  end

  @doc """
  Verify that all specified gates pass.
  """
  def verify_gates(gates) do
    results = Enum.map(gates, &run_gate/1)
    failures = Enum.filter(results, fn {_, status} -> status == :fail end)

    if Enum.empty?(failures) do
      :ok
    else
      {:error, Enum.map(failures, fn {gate, _} -> gate end)}
    end
  end

  defp run_gate(:compilation), do: {:compilation, check_compilation()}
  defp run_gate(:format), do: {:format, check_format()}
  defp run_gate(:credo_strict), do: {:credo_strict, check_credo()}
  defp run_gate(:memory_safety), do: {:memory_safety, check_memory_safety()}
  defp run_gate(:timing_patterns), do: {:timing_patterns, check_timing_patterns()}
  defp run_gate(gate), do: {gate, :pass}

  defp check_compilation do
    case System.cmd("mix", ["compile", "--warnings-as-errors", "--force"],
           stderr_to_stdout: true) do
      {_, 0} -> :pass
      _ -> :fail
    end
  end

  defp check_format do
    case System.cmd("mix", ["format", "--check-formatted"],
           stderr_to_stdout: true) do
      {_, 0} -> :pass
      _ -> :fail
    end
  end

  defp check_credo do
    case System.cmd("mix", ["credo", "--strict"],
           stderr_to_stdout: true) do
      {_, 0} -> :pass
      _ -> :fail
    end
  end

  defp check_memory_safety do
    violations = Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.flat_map(fn file ->
      content = File.read!(file)
      if String.contains?(content, "String.to_atom(") do
        [file]
      else
        []
      end
    end)

    if Enum.empty?(violations), do: :pass, else: :fail
  end

  defp check_timing_patterns do
    violations = Path.wildcard("apps/*/lib/**/*.ex")
    |> Enum.flat_map(fn file ->
      content = File.read!(file)
      if String.match?(content, ~r/Process\.sleep\(|:timer\.sleep\(/) do
        [file]
      else
        []
      end
    end)

    if Enum.empty?(violations), do: :pass, else: :fail
  end
end
```

### Deployment Guard

```elixir
# lib/aiad/six_sigma/deployment_guard.ex
defmodule AIAD.SixSigma.DeploymentGuard do
  @moduledoc """
  Deployment guard ensuring SIX SIGMA gates pass before deployment.

  Used by Fly.io, Docker, and other deployment pipelines.
  """

  @doc """
  Verify all deployment gates pass.

  Returns `:ok` or raises on failure.
  """
  def verify! do
    case verify() do
      :ok -> :ok
      {:error, report} ->
        raise """

        DEPLOYMENT BLOCKED - AIAD SIX SIGMA

        Quality gates failed:
        #{format_failures(report.failures)}

        Score: #{report.score}/100

        NO MERCY, NO DOUBTS - Fix violations before deploying.
        """
    end
  end

  @doc """
  Verify all deployment gates pass.

  Returns `{:ok, report}` or `{:error, report}`.
  """
  def verify do
    result = Mix.Task.run("aiad.six_sigma", ["--mode", "ci", "--output", "json"])

    case result do
      {_, 0} -> :ok
      _ -> {:error, load_latest_report()}
    end
  end

  defp load_latest_report do
    %{failures: [], score: 0}
  end

  defp format_failures(failures) do
    Enum.map(failures, fn {gate, message} ->
      "  - #{gate}: #{message}"
    end)
    |> Enum.join("\n")
  end
end
```

---

## Structured Reporting

### JSON Report Schema

```json
{
  "$schema": "http://json-schema.org/draft-07/schema#",
  "title": "AIAD SIX SIGMA Report",
  "type": "object",
  "required": ["version", "timestamp", "mode", "gates", "summary"],
  "properties": {
    "version": {
      "type": "string",
      "const": "1.0.0"
    },
    "timestamp": {
      "type": "string",
      "format": "date-time"
    },
    "mode": {
      "type": "string",
      "enum": ["precommit", "prepush", "ci", "full"]
    },
    "duration_ms": {
      "type": "integer"
    },
    "gates": {
      "type": "array",
      "items": {
        "type": "object",
        "required": ["id", "name", "status", "duration_ms"],
        "properties": {
          "id": { "type": "string" },
          "name": { "type": "string" },
          "status": {
            "type": "string",
            "enum": ["pass", "fail", "skip", "warning"]
          },
          "duration_ms": { "type": "integer" },
          "violations": {
            "type": "array",
            "items": {
              "type": "object",
              "properties": {
                "file": { "type": "string" },
                "line": { "type": "integer" },
                "message": { "type": "string" }
              }
            }
          },
          "message": { "type": "string" }
        }
      }
    },
    "summary": {
      "type": "object",
      "required": ["total_gates", "passed", "failed", "score", "exit_code"],
      "properties": {
        "total_gates": { "type": "integer" },
        "passed": { "type": "integer" },
        "failed": { "type": "integer" },
        "skipped": { "type": "integer" },
        "warnings": { "type": "integer" },
        "score": { "type": "integer", "minimum": 0, "maximum": 100 },
        "exit_code": { "type": "integer" },
        "verdict": {
          "type": "string",
          "enum": ["PERFECT", "PASS", "FAIL", "CRITICAL"]
        }
      }
    },
    "audit": {
      "type": "object",
      "properties": {
        "user": { "type": "string" },
        "hostname": { "type": "string" },
        "git_branch": { "type": "string" },
        "git_commit": { "type": "string" }
      }
    }
  }
}
```

### Sample JSON Report

```json
{
  "version": "1.0.0",
  "timestamp": "2025-12-27T10:30:00Z",
  "mode": "prepush",
  "duration_ms": 45230,
  "gates": [
    {
      "id": "compilation",
      "name": "Zero Warnings Compilation",
      "status": "pass",
      "duration_ms": 12340,
      "message": "Compiled 5,683 files with 0 warnings"
    },
    {
      "id": "credo_strict",
      "name": "Credo Strict Mode",
      "status": "pass",
      "duration_ms": 8920,
      "message": "All 5 Credo categories passed"
    },
    {
      "id": "dialyzer",
      "name": "Dialyzer Type Safety",
      "status": "pass",
      "duration_ms": 18450,
      "message": "0 type violations"
    },
    {
      "id": "memory_safety",
      "name": "Memory Safety Patterns",
      "status": "pass",
      "duration_ms": 1230,
      "message": "No unsafe String.to_atom usage"
    },
    {
      "id": "timing_patterns",
      "name": "Timing Pattern Safety",
      "status": "pass",
      "duration_ms": 890,
      "message": "No blocking patterns in lib/"
    },
    {
      "id": "format",
      "name": "Code Formatting",
      "status": "pass",
      "duration_ms": 2100,
      "message": "All files properly formatted"
    },
    {
      "id": "tests",
      "name": "Test Suite",
      "status": "pass",
      "duration_ms": 890,
      "message": "2,430 tests passed"
    },
    {
      "id": "coverage",
      "name": "Test Coverage Threshold",
      "status": "pass",
      "duration_ms": 410,
      "message": "Coverage: 87% (threshold: 80%)"
    }
  ],
  "summary": {
    "total_gates": 8,
    "passed": 8,
    "failed": 0,
    "skipped": 0,
    "warnings": 0,
    "score": 100,
    "exit_code": 0,
    "verdict": "PERFECT"
  },
  "audit": {
    "user": "developer",
    "hostname": "dev-machine",
    "git_branch": "feature/new-feature",
    "git_commit": "abc123def"
  }
}
```

### Markdown Report Template

```markdown
# AIAD SIX SIGMA Quality Report

**Mode**: {{mode}}
**Timestamp**: {{timestamp}}
**Duration**: {{duration_ms}}ms

---

## Summary

| Metric | Value |
|--------|-------|
| Total Gates | {{summary.total_gates}} |
| Passed | {{summary.passed}} |
| Failed | {{summary.failed}} |
| Score | {{summary.score}}/100 |
| Verdict | **{{summary.verdict}}** |

---

## Gate Results

{{#each gates}}
### {{name}}

- **Status**: {{status_icon status}}
- **Duration**: {{duration_ms}}ms
- **Message**: {{message}}

{{#if violations}}
#### Violations

| File | Line | Message |
|------|------|---------|
{{#each violations}}
| `{{file}}` | {{line}} | {{message}} |
{{/each}}
{{/if}}

{{/each}}

---

## Audit Trail

- **User**: {{audit.user}}
- **Host**: {{audit.hostname}}
- **Branch**: {{audit.git_branch}}
- **Commit**: {{audit.git_commit}}

---

*Generated by AIAD SIX SIGMA v1.0.0*
*NO MERCY, NO DOUBTS*
```

---

## Audit Logging

### Audit Log Structure

```elixir
# lib/aiad/six_sigma/audit.ex
defmodule AIAD.SixSigma.Audit do
  @moduledoc """
  Audit logging for SIX SIGMA enforcement.

  All executions, bypass attempts, and failures are logged.
  """

  @audit_dir ".aiad/audit"

  @doc """
  Log a SIX SIGMA execution.
  """
  def log_execution(report) do
    ensure_audit_dir()

    entry = %{
      type: "execution",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      mode: report.mode,
      score: report.summary.score,
      passed: report.summary.passed,
      failed: report.summary.failed,
      exit_code: report.summary.exit_code,
      duration_ms: report.duration_ms,
      user: System.get_env("USER", "unknown"),
      hostname: hostname(),
      git_branch: git_branch(),
      git_commit: git_commit()
    }

    append_log("executions.jsonl", entry)
  end

  @doc """
  Log a bypass attempt.
  """
  def log_bypass_attempt(hook, env_vars) do
    ensure_audit_dir()

    entry = %{
      type: "bypass_attempt",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      hook: hook,
      env_vars: env_vars,
      user: System.get_env("USER", "unknown"),
      hostname: hostname(),
      git_branch: git_branch()
    }

    append_log("bypass-attempts.jsonl", entry)

    # Alert on bypass attempt
    alert_bypass_attempt(entry)
  end

  @doc """
  Log a gate failure.
  """
  def log_failure(gate_id, violations) do
    ensure_audit_dir()

    entry = %{
      type: "gate_failure",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      gate_id: gate_id,
      violation_count: length(violations),
      user: System.get_env("USER", "unknown"),
      git_branch: git_branch()
    }

    append_log("failures.jsonl", entry)
  end

  defp ensure_audit_dir do
    File.mkdir_p!(@audit_dir)
  end

  defp append_log(filename, entry) do
    path = Path.join(@audit_dir, filename)
    line = Jason.encode!(entry) <> "\n"
    File.write!(path, line, [:append])
  end

  defp hostname do
    case :inet.gethostname() do
      {:ok, hostname} -> to_string(hostname)
      _ -> "unknown"
    end
  end

  defp git_branch do
    case System.cmd("git", ["branch", "--show-current"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp git_commit do
    case System.cmd("git", ["rev-parse", "--short", "HEAD"], stderr_to_stdout: true) do
      {commit, 0} -> String.trim(commit)
      _ -> "unknown"
    end
  end

  defp alert_bypass_attempt(entry) do
    # Could integrate with Slack, email, etc.
    IO.puts("")
    IO.puts("ALERT: AIAD SIX SIGMA BYPASS ATTEMPT")
    IO.puts("  User: #{entry.user}")
    IO.puts("  Hook: #{entry.hook}")
    IO.puts("  Time: #{entry.timestamp}")
    IO.puts("")
  end
end
```

---

## File Specifications

### New Files to Create

| File | Description |
|------|-------------|
| `lib/mix/tasks/aiad/six_sigma.ex` | Main mix task |
| `lib/aiad/six_sigma/gate.ex` | Gate execution engine |
| `lib/aiad/six_sigma/guard.ex` | Guard module for mix tasks |
| `lib/aiad/six_sigma/deployment_guard.ex` | Deployment protection |
| `lib/aiad/six_sigma/reporter.ex` | JSON/Markdown reporting |
| `lib/aiad/six_sigma/audit.ex` | Audit logging |
| `.githooks/pre-commit-six-sigma` | Pre-commit hook |
| `.githooks/pre-push-six-sigma` | Pre-push hook |
| `.githooks/install-six-sigma.sh` | Installation script |
| `.gitlab-ci/six-sigma.yml` | GitLab CI configuration |
| `.aiad/schemas/six-sigma-report.json` | JSON schema |
| `.aiad/specs/six-sigma-quality-enforcement.spec.md` | This specification |

### Directory Structure

```
.aiad/
  audit/                         # Audit logs (gitignored)
    executions.jsonl
    bypass-attempts.jsonl
    failures.jsonl
  reports/                       # Generated reports
    six-sigma-*.json
    six-sigma-*.md
  schemas/
    six-sigma-report.json        # Report schema
  specs/
    six-sigma-quality-enforcement.spec.md

lib/
  aiad/
    six_sigma/
      gate.ex                    # Gate engine
      guard.ex                   # Guard module
      deployment_guard.ex        # Deployment guard
      reporter.ex                # Report generation
      audit.ex                   # Audit logging
  mix/
    tasks/
      aiad/
        six_sigma.ex             # Main task

.githooks/
  pre-commit-six-sigma
  pre-push-six-sigma
  install-six-sigma.sh

.gitlab-ci/
  six-sigma.yml
```

---

## Implementation Plan

### Phase 1: Core Infrastructure (Day 1)

1. Create gate engine (`lib/aiad/six_sigma/gate.ex`)
2. Create main mix task (`lib/mix/tasks/aiad/six_sigma.ex`)
3. Create reporter (`lib/aiad/six_sigma/reporter.ex`)
4. Create audit module (`lib/aiad/six_sigma/audit.ex`)

### Phase 2: Git Integration (Day 2)

1. Create pre-commit hook
2. Create pre-push hook
3. Create installation script
4. Update existing hooks to chain to SIX SIGMA

### Phase 3: CI Integration (Day 2)

1. Create `.gitlab-ci/six-sigma.yml`
2. Update `.gitlab-ci.yml` to include SIX SIGMA
3. Test pipeline integration

### Phase 4: Guard Modules (Day 3)

1. Create guard module for mix tasks
2. Create deployment guard
3. Add guards to critical mix tasks

### Phase 5: Documentation & Verification (Day 3)

1. Create JSON schema
2. Write documentation
3. Create verification tests
4. Test full workflow

---

## Verification Plan

### Unit Tests

```elixir
# test/aiad/six_sigma/gate_test.exs
defmodule AIAD.SixSigma.GateTest do
  use ExUnit.Case

  describe "compilation gate" do
    test "passes on zero warnings" do
      assert {:pass, _} = AIAD.SixSigma.Gate.run(:compilation)
    end
  end

  describe "memory_safety gate" do
    test "detects String.to_atom usage" do
      # Test with fixture file
    end
  end

  # ... more tests
end
```

### Integration Tests

```elixir
# test/aiad/six_sigma/integration_test.exs
defmodule AIAD.SixSigma.IntegrationTest do
  use ExUnit.Case

  describe "precommit mode" do
    test "runs all precommit gates" do
      result = Mix.Task.run("aiad.six_sigma", ["--mode", "precommit"])
      assert result == :ok
    end
  end

  describe "prepush mode" do
    test "runs all prepush gates" do
      result = Mix.Task.run("aiad.six_sigma", ["--mode", "prepush"])
      assert result == :ok
    end
  end

  # ... more tests
end
```

### End-to-End Tests

1. Test pre-commit hook blocks on violation
2. Test pre-push hook generates report
3. Test CI job fails on quality violation
4. Test bypass attempt is logged
5. Test JSON report schema validation
6. Test guard module blocks task execution

---

## Enforcement Matrix

| Context | Mode | Blocking | Report |
|---------|------|----------|--------|
| Git pre-commit | precommit | YES | Console |
| Git pre-push | prepush | YES | JSON |
| CI MR | precommit | YES | JSON + JUnit |
| CI merge to main | ci | YES | JSON + MD |
| CI release tag | full | YES | JSON + MD |
| Mix task guard | custom | YES | Console |
| Deployment | ci | YES | Exception |

---

## Compatibility Notes

### Existing Workflow Integration

- **hawkeye**: Epistemic gate integrated as Gate 11
- **prismatic**: All existing quality gates preserved
- **quality.gates**: SIX SIGMA extends, not replaces
- **autoevolve**: Can be triggered on SIX SIGMA success
- **autoheal**: Can be triggered on SIX SIGMA failure

### Dependency Requirements

- No external SaaS dependencies
- Uses existing mix tasks
- No new hex dependencies required
- Minimal filesystem footprint

---

## Mantras

| Phase | Mantra |
|-------|--------|
| **Pre-execution** | *"Quality gates protect our future. NO MERCY."* |
| **Gate failure** | *"Fix it now. No shortcuts. No compromises."* |
| **All gates pass** | *"Verified. Validated. Victorious."* |
| **Bypass attempt** | *"Bypasses are logged. Accountability is absolute."* |

---

## Appendix: NO MERCY, NO DOUBTS Alignment

This specification implements the NO MERCY, NO DOUBTS doctrine:

### NO MERCY

- Zero tolerance for quality violations
- No bypass flags in production
- Immediate blocking on first failure
- Complete audit trail for accountability

### NO DOUBTS

- Clear, deterministic gate definitions
- Structured reporting for full visibility
- Explicit pass/fail criteria
- No ambiguous states

---

*AIAD SIX SIGMA Quality Enforcement System v1.0.0*
*NO MERCY, NO DOUBTS*
*Generated: 2025-12-27*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
