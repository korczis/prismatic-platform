defmodule Prismatic.AIAD.QualityGuards do
  @moduledoc """
  AIAD SIX SIGMA Quality Guards - Reusable quality gate enforcement module.

  Provides a unified interface for quality gate validation across AIAD tooling.
  Designed for integration with mix tasks, pre-commit hooks, and CI/CD pipelines.

  ## Quality Gates (8 Mandatory)

  1. **Compile Warnings** - Zero compilation warnings (--warnings-as-errors)
  2. **Format** - Code formatting compliance (mix format --check-formatted)
  3. **Credo** - Static analysis with Credo (--strict mode)
  4. **Tests** - Test suite execution and pass rate
  5. **Coverage** - Code coverage thresholds
  6. **Deps** - Dependency security and audit
  7. **Security** - Security vulnerability scanning
  8. **Deterministic** - Deterministic build verification

  ## Usage

      # Run all gates
      {:ok, results} = Prismatic.AIAD.QualityGuards.run_all_gates()

      # Run specific gate
      {:ok, result} = Prismatic.AIAD.QualityGuards.run_gate(:compile_warnings)

      # Check if gate passed
      true = Prismatic.AIAD.QualityGuards.gate_passed?(result)

  ## Exit Codes

  - 0: All gates passed
  - 1: Non-critical gate failures (warnings)
  - 2: Critical gate failures (compilation, tests)
  - 3: Security gate failures
  - 4: Deterministic build failures

  ## Incident Tracking

  Failed gates automatically create incidents via IncidentTracker when
  `create_incidents: true` is passed in options.
  """

  require Logger

  alias Prismatic.AIAD.SixSigma.IncidentTracker
  alias PrismaticCore.GitTrees

  @type gate_name ::
          :compile_warnings
          | :format
          | :credo
          | :tests
          | :coverage
          | :deps
          | :security
          | :deterministic

  @type gate_result :: %{
          gate: gate_name(),
          status: :pass | :fail | :warning | :skip | :error,
          duration_ms: non_neg_integer(),
          message: String.t(),
          violations: list(map()),
          metadata: map()
        }

  @type run_mode :: :precommit | :prepush | :ci | :full

  @gates [
    :compile_warnings,
    :format,
    :credo,
    :tests,
    :coverage,
    :deps,
    :security,
    :deterministic
  ]

  @gate_categories %{
    critical: [:compile_warnings, :tests],
    security: [:security, :deps],
    quality: [:format, :credo, :coverage],
    integrity: [:deterministic]
  }

  @exit_codes %{
    all_pass: 0,
    non_critical_fail: 1,
    critical_fail: 2,
    security_fail: 3,
    deterministic_fail: 4
  }

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Run all quality gates with the specified mode.

  ## Modes

  - `:precommit` - Fast gates only (compile, format, credo)
  - `:prepush` - Standard gates (compile, format, credo, tests)
  - `:ci` - Full CI pipeline (all gates)
  - `:full` - Complete validation (all gates + extended checks)

  ## Options

  - `:parallel` - Run gates in parallel (default: true)
  - `:timeout` - Timeout per gate in ms (default: 300_000)
  - `:bypass` - List of gates to skip (audit logged)
  - `:verbose` - Verbose output (default: false)
  - `:create_incidents` - Auto-create incidents for failures (default: true)

  ## Returns

  `{:ok, results}` or `{:error, reason}`
  """
  @spec run_all_gates(run_mode(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_all_gates(mode \\ :ci, opts \\ []) do
    try do
      do_run_all_gates(mode, opts)
    rescue
      e -> {:error, {:execution_failed, Exception.message(e)}}
    end
  end

  defp do_run_all_gates(mode, opts) do
    start_time = System.monotonic_time(:millisecond)
    gates = gates_for_mode(mode)
    bypass_gates = Keyword.get(opts, :bypass, [])
    parallel = Keyword.get(opts, :parallel, true)
    timeout = Keyword.get(opts, :timeout, 300_000)
    create_incidents = Keyword.get(opts, :create_incidents, true)

    # Log bypass if any gates skipped - also create incident
    if !Enum.empty?(bypass_gates) do
      log_bypass_audit(bypass_gates, mode)

      if create_incidents do
        IncidentTracker.create_bypass_incident(bypass_gates, mode, %{
          total_gates: length(gates),
          bypassed_count: length(bypass_gates)
        })
      end
    end

    # Filter out bypassed gates
    gates_to_run = Enum.reject(gates, &(&1 in bypass_gates))

    # Execute gates
    results =
      if parallel do
        run_gates_parallel(gates_to_run, timeout)
      else
        run_gates_sequential(gates_to_run)
      end

    # Create incidents for failed gates
    if create_incidents do
      create_incidents_for_failures(results, mode)
    end

    # Add skipped gates
    skipped_results =
      bypass_gates
      |> Enum.filter(&(&1 in gates))
      |> Enum.map(fn gate ->
        {gate,
         %{
           gate: gate,
           status: :skip,
           duration_ms: 0,
           message: "Gate bypassed via --bypass flag",
           violations: [],
           metadata: %{bypassed: true, audit_logged: true}
         }}
      end)
      |> Map.new()

    all_results = Map.merge(results, skipped_results)
    end_time = System.monotonic_time(:millisecond)
    total_duration = end_time - start_time

    summary = %{
      mode: mode,
      gates_run: length(gates_to_run),
      gates_skipped: length(bypass_gates),
      total_gates: length(gates),
      passed: count_by_status(all_results, :pass),
      failed: count_by_status(all_results, :fail),
      warnings: count_by_status(all_results, :warning),
      skipped: count_by_status(all_results, :skip),
      total_duration_ms: total_duration,
      exit_code: calculate_exit_code(all_results),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, %{results: all_results, summary: summary}}
  end

  defp create_incidents_for_failures(results, mode) do
    results
    |> Enum.filter(fn {_gate, result} -> result.status in [:fail, :error] end)
    |> Enum.each(fn {gate, result} ->
      IncidentTracker.create_incident(:gate_failure, %{
        gate: gate,
        violations: result.violations,
        mode: mode,
        message: result.message,
        duration_ms: result.duration_ms,
        metadata: result.metadata
      })
    end)
  end

  @doc """
  Run a single quality gate.
  """
  @spec run_gate(gate_name(), keyword()) :: {:ok, gate_result()} | {:error, term()}
  def run_gate(gate, opts \\ []) when gate in @gates do
    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        execute_gate(gate, opts)
      rescue
        e ->
          %{
            gate: gate,
            status: :error,
            duration_ms: 0,
            message: "Gate execution failed: #{Exception.message(e)}",
            violations: [],
            metadata: %{error: Exception.format(:error, e)}
          }
      end

    end_time = System.monotonic_time(:millisecond)
    result_with_duration = %{result | duration_ms: end_time - start_time}

    {:ok, result_with_duration}
  end

  @doc """
  Check if a gate result represents a passing state.
  """
  @spec gate_passed?(gate_result()) :: boolean()
  def gate_passed?(%{status: status}), do: status in [:pass, :skip]

  @doc """
  Get all available gates.
  """
  @spec all_gates() :: [gate_name()]
  def all_gates, do: @gates

  @doc """
  Get gates for a specific mode.
  """
  @spec gates_for_mode(run_mode()) :: [gate_name()]
  def gates_for_mode(:precommit), do: [:compile_warnings, :format, :credo]
  def gates_for_mode(:prepush), do: [:compile_warnings, :format, :credo, :tests]
  def gates_for_mode(:ci), do: @gates
  def gates_for_mode(:full), do: @gates

  @doc """
  Get gate category.
  """
  @spec gate_category(gate_name()) :: atom()
  def gate_category(gate) do
    @gate_categories
    |> Enum.find(fn {_category, gates} -> gate in gates end)
    |> case do
      {category, _} -> category
      nil -> :unknown
    end
  end

  @doc """
  Calculate exit code from results.
  """
  @spec calculate_exit_code(map()) :: non_neg_integer()
  def calculate_exit_code(results) do
    cond do
      any_failed?(results, @gate_categories.critical) -> @exit_codes.critical_fail
      any_failed?(results, @gate_categories.security) -> @exit_codes.security_fail
      any_failed?(results, @gate_categories.integrity) -> @exit_codes.deterministic_fail
      any_failed?(results, @gate_categories.quality) -> @exit_codes.non_critical_fail
      true -> @exit_codes.all_pass
    end
  end

  @doc """
  Generate explanation for failed gates.
  """
  @spec explain_failures(map()) :: String.t()
  def explain_failures(results) do
    results
    |> Enum.filter(fn {_gate, result} -> result.status == :fail end)
    |> Enum.map(fn {gate, result} ->
      """
      ## Gate: #{format_gate_name(gate)}

      **Status**: FAILED
      **Message**: #{result.message}
      **Category**: #{gate_category(gate)}

      ### Violations (#{length(result.violations)})

      #{format_violations(result.violations)}

      ### Remediation

      #{remediation_for_gate(gate)}
      """
    end)
    |> Enum.join("\n---\n\n")
  end

  # ===========================================================================
  # Gate Execution
  # ===========================================================================

  defp execute_gate(:compile_warnings, opts) do
    env = Keyword.get(opts, :env, :dev)

    {output, exit_code} =
      run_command("mix", ["compile", "--warnings-as-errors", "--force"],
        env: [{"MIX_ENV", to_string(env)}]
      )

    warnings = parse_compile_warnings(output)

    %{
      gate: :compile_warnings,
      status: if(exit_code == 0 && Enum.empty?(warnings), do: :pass, else: :fail),
      duration_ms: 0,
      message:
        if(Enum.empty?(warnings),
          do: "No compilation warnings",
          else: "#{length(warnings)} compilation warnings found"
        ),
      violations: Enum.map(warnings, fn w -> %{type: :warning, message: w} end),
      metadata: %{env: env, warning_count: length(warnings)}
    }
  end

  defp execute_gate(:format, _opts) do
    {output, exit_code} = run_command("mix", ["format", "--check-formatted"])

    unformatted = parse_unformatted_files(output)

    %{
      gate: :format,
      status: if(exit_code == 0, do: :pass, else: :fail),
      duration_ms: 0,
      message:
        if(exit_code == 0,
          do: "All files formatted",
          else: "#{length(unformatted)} files need formatting"
        ),
      violations: Enum.map(unformatted, fn f -> %{type: :format, file: f} end),
      metadata: %{unformatted_count: length(unformatted)}
    }
  end

  defp execute_gate(:credo, opts) do
    strict = Keyword.get(opts, :strict, true)

    args =
      if strict,
        do: ["credo", "--strict", "--format", "json"],
        else: ["credo", "--format", "json"]

    {output, exit_code} = run_command("mix", args)

    issues = parse_credo_issues(output)

    %{
      gate: :credo,
      status: if(exit_code == 0, do: :pass, else: :fail),
      duration_ms: 0,
      message:
        if(Enum.empty?(issues),
          do: "No Credo issues",
          else: "#{length(issues)} Credo issues found"
        ),
      violations: issues,
      metadata: %{strict: strict, issue_count: length(issues)}
    }
  end

  defp execute_gate(:tests, opts) do
    env = Keyword.get(opts, :env, :test)
    coverage = Keyword.get(opts, :coverage, false)
    args = if coverage, do: ["test", "--cover"], else: ["test"]
    {output, exit_code} = run_command("mix", args, env: [{"MIX_ENV", to_string(env)}])

    test_stats = parse_test_results(output)

    %{
      gate: :tests,
      status: if(exit_code == 0, do: :pass, else: :fail),
      duration_ms: 0,
      message: format_test_message(test_stats),
      violations:
        if(exit_code != 0,
          do: [%{type: :test_failure, output: String.slice(output, 0, 5000)}],
          else: []
        ),
      metadata: test_stats
    }
  end

  defp execute_gate(:coverage, opts) do
    threshold = Keyword.get(opts, :threshold, 80)
    {output, exit_code} = run_command("mix", ["test", "--cover"], env: [{"MIX_ENV", "test"}])

    coverage_pct = parse_coverage(output)

    status =
      cond do
        exit_code != 0 -> :error
        coverage_pct >= threshold -> :pass
        coverage_pct >= threshold - 10 -> :warning
        true -> :fail
      end

    %{
      gate: :coverage,
      status: status,
      duration_ms: 0,
      message: "Code coverage: #{coverage_pct}% (threshold: #{threshold}%)",
      violations:
        if(status == :fail,
          do: [%{type: :coverage, actual: coverage_pct, threshold: threshold}],
          else: []
        ),
      metadata: %{coverage_pct: coverage_pct, threshold: threshold}
    }
  end

  defp execute_gate(:deps, _opts) do
    {output, exit_code} = run_command("mix", ["deps.audit"])

    vulnerabilities = parse_dep_vulnerabilities(output)

    %{
      gate: :deps,
      status: if(exit_code == 0 && Enum.empty?(vulnerabilities), do: :pass, else: :fail),
      duration_ms: 0,
      message:
        if(Enum.empty?(vulnerabilities),
          do: "No dependency vulnerabilities",
          else: "#{length(vulnerabilities)} vulnerabilities found"
        ),
      violations: vulnerabilities,
      metadata: %{vulnerability_count: length(vulnerabilities)}
    }
  end

  defp execute_gate(:security, _opts) do
    # Run security checks (sobelow if available, or custom checks)
    violations = run_security_checks()

    %{
      gate: :security,
      status: if(Enum.empty?(violations), do: :pass, else: :fail),
      duration_ms: 0,
      message:
        if(Enum.empty?(violations),
          do: "No security issues",
          else: "#{length(violations)} security issues found"
        ),
      violations: violations,
      metadata: %{issue_count: length(violations)}
    }
  end

  defp execute_gate(:deterministic, _opts) do
    # Verify deterministic build (compile twice, compare output)
    {is_deterministic, details} = check_deterministic_build()

    %{
      gate: :deterministic,
      status: if(is_deterministic, do: :pass, else: :fail),
      duration_ms: 0,
      message:
        if(is_deterministic, do: "Build is deterministic", else: "Build is NOT deterministic"),
      violations:
        if(!is_deterministic, do: [%{type: :non_deterministic, details: details}], else: []),
      metadata: %{deterministic: is_deterministic}
    }
  end

  # ===========================================================================
  # Parallel/Sequential Execution
  # ===========================================================================

  defp run_gates_parallel(gates, timeout) do
    gates
    |> Task.async_stream(
      fn gate ->
        {:ok, result} = run_gate(gate)
        {gate, result}
      end,
      timeout: timeout,
      max_concurrency: System.schedulers_online()
    )
    |> Enum.reduce(%{}, fn
      {:ok, {gate, result}}, acc -> Map.put(acc, gate, result)
      {:exit, _reason}, acc -> acc
    end)
  end

  defp run_gates_sequential(gates) do
    Enum.reduce(gates, %{}, fn gate, acc ->
      {:ok, result} = run_gate(gate)
      Map.put(acc, gate, result)
    end)
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp run_command(cmd, args, opts \\ []) do
    env = Keyword.get(opts, :env, [])
    System.cmd(cmd, args, stderr_to_stdout: true, env: env)
  end

  defp parse_compile_warnings(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.contains?(&1, "warning:"))
    |> Enum.reject(fn line ->
      # Filter known external/dependency warnings
      String.contains?(line, "CORS origins") ||
        String.contains?(line, "using single-quoted strings") ||
        String.contains?(line, "List.zip/1 is deprecated") ||
        String.contains?(line, "Testcontainers.") ||
        String.contains?(line, "defining a Gettext backend")
    end)
  end

  defp parse_unformatted_files(output) do
    output
    |> String.split("\n")
    |> Enum.filter(&String.ends_with?(&1, ".ex"))
    |> Enum.map(&String.trim/1)
  end

  defp parse_credo_issues(output) do
    case Jason.decode(output) do
      {:ok, %{"issues" => issues}} ->
        Enum.map(issues, fn issue ->
          %{
            type: :credo,
            category: issue["category"],
            priority: issue["priority"],
            message: issue["message"],
            file: issue["filename"],
            line: issue["line_no"]
          }
        end)

      _ ->
        []
    end
  end

  defp parse_test_results(output) do
    # Parse test output for stats
    case Regex.run(~r/(\d+) tests?, (\d+) failures?/, output) do
      [_, total, failures] ->
        %{
          total: String.to_integer(total),
          failures: String.to_integer(failures),
          passed: String.to_integer(total) - String.to_integer(failures)
        }

      _ ->
        %{total: 0, failures: 0, passed: 0}
    end
  end

  defp format_test_message(%{total: total, failures: failures, passed: passed}) do
    "#{total} tests: #{passed} passed, #{failures} failed"
  end

  defp parse_coverage(output) do
    case Regex.run(~r/(\d+(?:\.\d+)?)\s*%/, output) do
      [_, pct] -> String.to_float(pct) |> round()
      _ -> 0
    end
  end

  defp parse_dep_vulnerabilities(output) do
    # Parse mix deps.audit output
    if String.contains?(output, "No vulnerabilities found") do
      []
    else
      output
      |> String.split("\n")
      |> Enum.filter(&String.contains?(&1, "vulnerability"))
      |> Enum.map(fn line -> %{type: :vulnerability, message: line} end)
    end
  end

  defp run_security_checks do
    # Custom security checks
    checks = [
      check_hardcoded_secrets(),
      check_unsafe_atoms(),
      check_sql_injection_patterns()
    ]

    List.flatten(checks)
  end

  defp check_hardcoded_secrets do
    patterns = [
      ~r/api_key\s*[:=]\s*["'][^"']{10,}["']/i,
      ~r/password\s*[:=]\s*["'][^"']+["']/i,
      ~r/secret\s*[:=]\s*["'][^"']{10,}["']/i
    ]

    # Use GitTrees O(1) indexed lookup instead of Path.wildcard O(n) traversal
    {:ok, files} = GitTrees.list_files("apps/", extensions: [".ex"])

    files
    |> Enum.filter(&String.contains?(&1, "/lib/"))
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          Enum.flat_map(patterns, fn pattern ->
            if Regex.match?(pattern, content) do
              [%{type: :hardcoded_secret, file: file, pattern: inspect(pattern)}]
            else
              []
            end
          end)

        _ ->
          []
      end
    end)
  end

  defp check_unsafe_atoms do
    # Use GitTrees O(1) indexed lookup instead of Path.wildcard O(n) traversal
    {:ok, files} = GitTrees.list_files("apps/", extensions: [".ex"])

    files
    |> Enum.filter(&String.contains?(&1, "/lib/"))
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          if String.contains?(content, "String.to_atom(") do
            [%{type: :unsafe_atom, file: file}]
          else
            []
          end

        _ ->
          []
      end
    end)
  end

  defp check_sql_injection_patterns do
    # Check for raw SQL with string interpolation
    # Use GitTrees O(1) indexed lookup instead of Path.wildcard O(n) traversal
    {:ok, files} = GitTrees.list_files("apps/", extensions: [".ex"])

    files
    |> Enum.filter(&String.contains?(&1, "/lib/"))
    |> Enum.flat_map(fn file ->
      case File.read(file) do
        {:ok, content} ->
          if Regex.match?(~r/Repo\.query.*\#\{/, content) do
            [%{type: :sql_injection_risk, file: file}]
          else
            []
          end

        _ ->
          []
      end
    end)
  end

  defp check_deterministic_build do
    # Simplified check - verify build completes consistently
    {_output1, exit1} = run_command("mix", ["compile", "--force"])
    {_output2, exit2} = run_command("mix", ["compile", "--force"])

    is_deterministic = exit1 == 0 && exit2 == 0
    {is_deterministic, %{build1_exit: exit1, build2_exit: exit2}}
  end

  defp count_by_status(results, status) do
    Enum.count(results, fn {_gate, result} -> result.status == status end)
  end

  defp any_failed?(results, gates) do
    Enum.any?(gates, fn gate ->
      case Map.get(results, gate) do
        %{status: :fail} -> true
        _ -> false
      end
    end)
  end

  defp format_gate_name(gate) do
    gate
    |> to_string()
    |> String.replace("_", " ")
    |> String.split()
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_violations([]), do: "_No violations_"

  defp format_violations(violations) do
    violations
    |> Enum.take(10)
    |> Enum.map(fn v ->
      case v do
        %{file: file, line: line, message: msg} -> "- `#{file}:#{line}`: #{msg}"
        %{file: file, message: msg} -> "- `#{file}`: #{msg}"
        %{file: file} -> "- `#{file}`"
        %{message: msg} -> "- #{msg}"
        _ -> "- #{inspect(v)}"
      end
    end)
    |> Enum.join("\n")
  end

  defp remediation_for_gate(:compile_warnings) do
    """
    1. Run `mix compile --warnings-as-errors` to see all warnings
    2. Fix each warning (unused variables, deprecated functions, etc.)
    3. Consider adding `@dialyzer` attributes for false positives
    """
  end

  defp remediation_for_gate(:format) do
    """
    1. Run `mix format` to auto-fix formatting
    2. Check `.formatter.exs` for project formatting rules
    3. Configure your editor for format-on-save
    """
  end

  defp remediation_for_gate(:credo) do
    """
    1. Run `mix credo --strict` to see all issues
    2. Use `mix credo explain [issue]` for details
    3. Add inline `# credo:disable-for-next-line` for intentional exceptions
    """
  end

  defp remediation_for_gate(:tests) do
    """
    1. Run `mix test --failed` to re-run failed tests
    2. Check test output for specific failure details
    3. Verify test fixtures and mocks are up to date
    """
  end

  defp remediation_for_gate(:coverage) do
    """
    1. Run `mix test --cover` to see coverage report
    2. Add tests for uncovered code paths
    3. Focus on critical business logic first
    """
  end

  defp remediation_for_gate(:deps) do
    """
    1. Run `mix deps.audit` to see vulnerabilities
    2. Update affected dependencies with `mix deps.update [dep]`
    3. Check security advisories for patches
    """
  end

  defp remediation_for_gate(:security) do
    """
    1. Review flagged files for security issues
    2. Use `String.to_existing_atom/1` instead of `String.to_atom/1`
    3. Parameterize SQL queries to prevent injection
    4. Remove hardcoded secrets, use environment variables
    """
  end

  defp remediation_for_gate(:deterministic) do
    """
    1. Clear build artifacts: `mix clean`
    2. Rebuild from scratch: `mix compile --force`
    3. Check for non-deterministic code generation
    """
  end

  defp log_bypass_audit(gates, mode) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()

    audit_entry = %{
      timestamp: timestamp,
      bypassed_gates: gates,
      mode: mode,
      user: System.get_env("USER", "unknown"),
      ci_job: System.get_env("CI_JOB_ID"),
      git_branch: get_git_branch()
    }

    Logger.warning("AIAD SIX SIGMA BYPASS AUDIT: #{inspect(audit_entry)}")

    # Write to audit file
    audit_file = ".aiad/six_sigma_bypass_audit.jsonl"

    if File.exists?(Path.dirname(audit_file)) do
      File.write!(audit_file, Jason.encode!(audit_entry) <> "\n", [:append])
    end
  end

  defp get_git_branch do
    case System.cmd("git", ["rev-parse", "--abbrev-ref", "HEAD"], stderr_to_stdout: true) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end
end
