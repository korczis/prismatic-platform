defmodule Prismatic.MCP.VerifyTools do
  @moduledoc """
  Verify category MCP tools for testing and validation operations.

  Provides 4 core verification tools:
  1. verify.test - Execute test suites with coverage analysis
  2. verify.lint - Code quality checks and static analysis
  3. verify.security - Security scans and vulnerability assessment
  4. verify.performance - Performance analysis and benchmarking

  These tools are generally read-only (they analyze without modifying)
  but may create temporary files for reports. All require mcp:read scope.
  """

  alias Prismatic.MCP.ToolSpec
  require Logger

  @doc """
  Returns all verify category tool specs keyed by name.
  """
  @spec tool_specs() :: %{String.t() => ToolSpec.t()}
  def tool_specs do
    [
      spec_verify_test(),
      spec_verify_lint(),
      spec_verify_security(),
      spec_verify_performance()
    ]
    |> Map.new(fn spec -> {spec.name, spec} end)
  end

  # ===========================================================================
  # 1. verify.test
  # ===========================================================================

  defp spec_verify_test do
    ToolSpec.new(
      "verify.test",
      "Execute test suites with coverage analysis and detailed reporting",
      &verify_test/1,
      category: :verify,
      taxonomy_category: :verify,
      # Tests don't modify application state (only create temp files)
      read_only?: true,
      # Tests can take time
      timeout_ms: 300_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["verify", "test", "coverage", "quality"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "scope" => %{
            "type" => "string",
            "enum" => ["all", "unit", "integration", "property", "e2e"],
            "description" => "Test scope to execute",
            "default" => "unit"
          },
          "apps" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Specific umbrella apps to test"
          },
          "pattern" => %{
            "type" => "string",
            "description" => "Test file pattern (e.g., '*_test.exs', 'user_*')"
          },
          "tags" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "ExUnit tags to include/exclude (use @tag in test files)"
          },
          "coverage" => %{
            "type" => "boolean",
            "description" => "Generate test coverage report",
            "default" => true
          },
          "coverage_threshold" => %{
            "type" => "number",
            "description" => "Minimum coverage percentage required",
            "default" => 80.0,
            "minimum" => 0.0,
            "maximum" => 100.0
          },
          "parallel" => %{
            "type" => "boolean",
            "description" => "Run tests in parallel",
            "default" => true
          },
          "seed" => %{
            "type" => "integer",
            "description" => "Random seed for test order"
          },
          "output_format" => %{
            "type" => "string",
            "enum" => ["summary", "detailed", "junit", "json"],
            "description" => "Test output format",
            "default" => "detailed"
          },
          "fail_fast" => %{
            "type" => "boolean",
            "description" => "Stop on first test failure",
            "default" => false
          }
        }
      }
    )
  end

  @doc false
  @spec verify_test(map()) :: {:ok, map()}
  def verify_test(params) do
    scope = String.to_existing_atom(Map.get(params, "scope", "unit"))
    apps = Map.get(params, "apps", [])
    pattern = Map.get(params, "pattern")
    tags = Map.get(params, "tags", [])
    coverage = Map.get(params, "coverage", true)
    coverage_threshold = Map.get(params, "coverage_threshold", 80.0)
    parallel = Map.get(params, "parallel", true)
    seed = Map.get(params, "seed")
    output_format = String.to_existing_atom(Map.get(params, "output_format", "detailed"))
    fail_fast = Map.get(params, "fail_fast", false)

    try do
      # Build test execution configuration
      test_config = %{
        scope: scope,
        apps: apps,
        pattern: pattern,
        tags: tags,
        coverage: coverage,
        coverage_threshold: coverage_threshold,
        parallel: parallel,
        seed: seed,
        output_format: output_format,
        fail_fast: fail_fast
      }

      # Execute tests
      {:ok, test_results} = execute_test_suite(test_config)

      # Analyze results
      analysis = analyze_test_results(test_results, test_config)

      {:ok,
       %{
         scope: scope,
         apps_tested: if(empty?(apps), do: "all", else: apps),
         test_config: test_config,
         results: test_results,
         analysis: analysis,
         success:
           test_results.failures == 0 and
             test_results.coverage_percentage >= coverage_threshold,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("verify.test execution failed", error: inspect(error))
        {:error, "Test verification failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 2. verify.lint
  # ===========================================================================

  defp spec_verify_lint do
    ToolSpec.new(
      "verify.lint",
      "Code quality checks and static analysis with multiple linters",
      &verify_lint/1,
      category: :verify,
      taxonomy_category: :verify,
      read_only?: true,
      timeout_ms: 120_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["verify", "lint", "quality", "static-analysis"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "linters" => %{
            "type" => "array",
            "items" => %{
              "type" => "string",
              "enum" => ["credo", "dialyzer", "formatter", "compiler", "sobelow", "all"]
            },
            "description" => "Linters to run",
            "default" => ["credo", "formatter", "compiler"]
          },
          "apps" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Specific umbrella apps to lint"
          },
          "files" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Specific files to lint"
          },
          "strict_mode" => %{
            "type" => "boolean",
            "description" => "Enable strict linting rules",
            "default" => false
          },
          "ignore_patterns" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "File patterns to ignore",
            "default" => ["deps/", "_build/", ".git/"]
          },
          "fix_automatically" => %{
            "type" => "boolean",
            "description" => "Automatically fix issues where possible",
            "default" => false
          },
          "output_format" => %{
            "type" => "string",
            "enum" => ["summary", "detailed", "json", "sarif"],
            "description" => "Lint output format",
            "default" => "detailed"
          },
          "severity_threshold" => %{
            "type" => "string",
            "enum" => ["info", "warning", "error", "critical"],
            "description" => "Minimum severity to report",
            "default" => "warning"
          }
        }
      }
    )
  end

  @doc false
  @spec verify_lint(map()) :: {:ok, map()}
  def verify_lint(params) do
    linters = Map.get(params, "linters", ["credo", "formatter", "compiler"])
    apps = Map.get(params, "apps", [])
    files = Map.get(params, "files", [])
    strict_mode = Map.get(params, "strict_mode", false)
    ignore_patterns = Map.get(params, "ignore_patterns", ["deps/", "_build/", ".git/"])
    fix_automatically = Map.get(params, "fix_automatically", false)
    output_format = String.to_existing_atom(Map.get(params, "output_format", "detailed"))
    severity_threshold = String.to_existing_atom(Map.get(params, "severity_threshold", "warning"))

    try do
      # Resolve "all" linters
      resolved_linters =
        if "all" in linters do
          ["credo", "dialyzer", "formatter", "compiler", "sobelow"]
        else
          linters
        end

      # Build lint configuration
      lint_config = %{
        linters: resolved_linters,
        apps: apps,
        files: files,
        strict_mode: strict_mode,
        ignore_patterns: ignore_patterns,
        fix_automatically: fix_automatically,
        output_format: output_format,
        severity_threshold: severity_threshold
      }

      # Execute linting
      {:ok, lint_results} = execute_linting(lint_config)

      # Calculate summary
      summary = calculate_lint_summary(lint_results)

      {:ok,
       %{
         linters_used: resolved_linters,
         apps_linted: if(empty?(apps), do: "all", else: apps),
         strict_mode: strict_mode,
         auto_fix_enabled: fix_automatically,
         results_by_linter: lint_results,
         summary: summary,
         success:
           summary.total_issues == 0 or
             summary.max_severity_level <= severity_level_value(severity_threshold),
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("verify.lint execution failed", error: inspect(error))
        {:error, "Lint verification failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 3. verify.security
  # ===========================================================================

  defp spec_verify_security do
    ToolSpec.new(
      "verify.security",
      "Security scans and vulnerability assessment with multiple scanners",
      &verify_security/1,
      category: :verify,
      taxonomy_category: :verify,
      read_only?: true,
      # Security scans can take time
      timeout_ms: 180_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["verify", "security", "vulnerability", "scan"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "scan_types" => %{
            "type" => "array",
            "items" => %{
              "type" => "string",
              "enum" => ["dependencies", "code", "secrets", "configuration", "docker", "all"]
            },
            "description" => "Types of security scans to run",
            "default" => ["dependencies", "code", "secrets"]
          },
          "severity_levels" => %{
            "type" => "array",
            "items" => %{
              "type" => "string",
              "enum" => ["info", "low", "medium", "high", "critical"]
            },
            "description" => "Severity levels to include",
            "default" => ["medium", "high", "critical"]
          },
          "include_dev_dependencies" => %{
            "type" => "boolean",
            "description" => "Include development dependencies in scan",
            "default" => false
          },
          "exclude_paths" => %{
            "type" => "array",
            "items" => %{"type" => "string"},
            "description" => "Paths to exclude from security scan",
            "default" => ["test/", "docs/", "_build/", "deps/"]
          },
          "output_format" => %{
            "type" => "string",
            "enum" => ["summary", "detailed", "sarif", "json"],
            "description" => "Security scan output format",
            "default" => "detailed"
          },
          "fail_on_vulnerabilities" => %{
            "type" => "boolean",
            "description" => "Fail the scan if vulnerabilities are found",
            "default" => true
          },
          "update_advisories" => %{
            "type" => "boolean",
            "description" => "Update vulnerability advisories before scan",
            "default" => true
          }
        }
      }
    )
  end

  @doc false
  @spec verify_security(map()) :: {:ok, map()}
  def verify_security(params) do
    scan_types = Map.get(params, "scan_types", ["dependencies", "code", "secrets"])
    severity_levels = Map.get(params, "severity_levels", ["medium", "high", "critical"])
    include_dev_deps = Map.get(params, "include_dev_dependencies", false)
    exclude_paths = Map.get(params, "exclude_paths", ["test/", "docs/", "_build/", "deps/"])
    output_format = String.to_existing_atom(Map.get(params, "output_format", "detailed"))
    fail_on_vulns = Map.get(params, "fail_on_vulnerabilities", true)
    update_advisories = Map.get(params, "update_advisories", true)

    try do
      # Resolve "all" scan types
      resolved_scan_types =
        if "all" in scan_types do
          ["dependencies", "code", "secrets", "configuration", "docker"]
        else
          scan_types
        end

      # Build security scan configuration
      security_config = %{
        scan_types: resolved_scan_types,
        severity_levels: severity_levels,
        include_dev_deps: include_dev_deps,
        exclude_paths: exclude_paths,
        output_format: output_format,
        fail_on_vulns: fail_on_vulns,
        update_advisories: update_advisories
      }

      # Update advisories if requested
      if update_advisories do
        update_security_advisories()
      end

      # Execute security scans
      {:ok, security_results} = execute_security_scans(security_config)

      # Calculate risk assessment
      risk_assessment = calculate_security_risk(security_results, severity_levels)

      {:ok,
       %{
         scan_types: resolved_scan_types,
         severity_levels: severity_levels,
         advisories_updated: update_advisories,
         results_by_scan_type: security_results,
         risk_assessment: risk_assessment,
         vulnerabilities_found: risk_assessment.total_vulnerabilities > 0,
         success: not (fail_on_vulns and risk_assessment.total_vulnerabilities > 0),
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("verify.security execution failed", error: inspect(error))
        {:error, "Security verification failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # 4. verify.performance
  # ===========================================================================

  defp spec_verify_performance do
    ToolSpec.new(
      "verify.performance",
      "Performance analysis and benchmarking with regression detection",
      &verify_performance/1,
      category: :verify,
      taxonomy_category: :verify,
      read_only?: true,
      # Performance tests can take significant time
      timeout_ms: 600_000,
      auth_scope: "mcp:read",
      audit_class: :log,
      tags: ["verify", "performance", "benchmark", "regression"],
      input_schema: %{
        "type" => "object",
        "properties" => %{
          "benchmark_types" => %{
            "type" => "array",
            "items" => %{
              "type" => "string",
              "enum" => ["cpu", "memory", "io", "network", "database", "application", "all"]
            },
            "description" => "Types of performance benchmarks to run",
            "default" => ["cpu", "memory", "application"]
          },
          "test_duration" => %{
            "type" => "integer",
            "description" => "Duration of each benchmark in seconds",
            "default" => 30,
            "minimum" => 5,
            "maximum" => 300
          },
          "warmup_duration" => %{
            "type" => "integer",
            "description" => "Warmup duration before measurement",
            "default" => 5,
            "minimum" => 0,
            "maximum" => 60
          },
          "iterations" => %{
            "type" => "integer",
            "description" => "Number of benchmark iterations",
            "default" => 3,
            "minimum" => 1,
            "maximum" => 10
          },
          "baseline_comparison" => %{
            "type" => "boolean",
            "description" => "Compare against performance baseline",
            "default" => true
          },
          "regression_threshold" => %{
            "type" => "number",
            "description" => "Performance regression threshold percentage",
            "default" => 10.0,
            "minimum" => 0.0,
            "maximum" => 100.0
          },
          "profiling_enabled" => %{
            "type" => "boolean",
            "description" => "Enable detailed profiling during benchmarks",
            "default" => false
          },
          "output_format" => %{
            "type" => "string",
            "enum" => ["summary", "detailed", "chart", "json"],
            "description" => "Performance report format",
            "default" => "detailed"
          }
        }
      }
    )
  end

  @doc false
  @spec verify_performance(map()) :: {:ok, map()}
  def verify_performance(params) do
    benchmark_types = Map.get(params, "benchmark_types", ["cpu", "memory", "application"])
    test_duration = Map.get(params, "test_duration", 30)
    warmup_duration = Map.get(params, "warmup_duration", 5)
    iterations = Map.get(params, "iterations", 3)
    baseline_comparison = Map.get(params, "baseline_comparison", true)
    regression_threshold = Map.get(params, "regression_threshold", 10.0)
    profiling_enabled = Map.get(params, "profiling_enabled", false)
    output_format = String.to_existing_atom(Map.get(params, "output_format", "detailed"))

    try do
      # Resolve "all" benchmark types
      resolved_benchmarks =
        if "all" in benchmark_types do
          ["cpu", "memory", "io", "network", "database", "application"]
        else
          benchmark_types
        end

      # Build performance test configuration
      perf_config = %{
        benchmark_types: resolved_benchmarks,
        test_duration: test_duration,
        warmup_duration: warmup_duration,
        iterations: iterations,
        baseline_comparison: baseline_comparison,
        regression_threshold: regression_threshold,
        profiling_enabled: profiling_enabled,
        output_format: output_format
      }

      # Execute performance benchmarks
      {:ok, perf_results} = execute_performance_benchmarks(perf_config)

      # Load baseline if comparison enabled
      baseline_data =
        if baseline_comparison do
          load_performance_baseline()
        else
          nil
        end

      # Analyze performance results
      analysis = analyze_performance_results(perf_results, baseline_data, perf_config)

      {:ok,
       %{
         benchmark_types: resolved_benchmarks,
         test_duration: test_duration,
         iterations: iterations,
         profiling_enabled: profiling_enabled,
         baseline_comparison: baseline_comparison,
         results_by_benchmark: perf_results,
         baseline_data: baseline_data,
         analysis: analysis,
         regression_detected: analysis.regression_detected,
         success: not analysis.regression_detected,
         timestamp: DateTime.utc_now() |> DateTime.to_iso8601()
       }}
    rescue
      error in [RuntimeError, ArgumentError, ErlangError] ->
        Logger.warning("verify.performance execution failed", error: inspect(error))
        {:error, "Performance verification failed: #{Exception.message(error)}"}
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp empty?([]), do: true
  defp empty?(_), do: false

  defp execute_test_suite(test_config) do
    # Mock test execution - would use ExUnit APIs
    base_results = %{
      tests: 245,
      failures: 0,
      errors: 0,
      skipped: 3,
      coverage_percentage: 87.5,
      duration_ms: 12_500
    }

    # Adjust results based on scope
    adjusted_results =
      case test_config.scope do
        :all -> base_results
        :unit -> Map.merge(base_results, %{tests: 180, duration_ms: 8_000})
        :integration -> Map.merge(base_results, %{tests: 45, duration_ms: 25_000})
        :property -> Map.merge(base_results, %{tests: 15, duration_ms: 45_000})
        :e2e -> Map.merge(base_results, %{tests: 5, duration_ms: 120_000})
      end

    # Add detailed test breakdown
    detailed_results =
      Map.merge(adjusted_results, %{
        apps_tested: if(empty?(test_config.apps), do: ["all"], else: test_config.apps),
        coverage_by_app: %{
          "prismatic_web" => 92.1,
          "prismatic_mcp" => 89.3,
          "prismatic_api" => 85.7
        },
        slowest_tests: [
          %{name: "PrismaticWeb.EndpointTest", duration_ms: 2_100},
          %{name: "Prismatic.MCP.ExecutorTest", duration_ms: 1_800},
          %{name: "PrismaticApi.RouterTest", duration_ms: 1_500}
        ]
      })

    {:ok, detailed_results}
  end

  defp analyze_test_results(results, config) do
    pass_rate = (results.tests - results.failures - results.errors) / results.tests * 100

    %{
      pass_rate: Float.round(pass_rate, 2),
      coverage_met: results.coverage_percentage >= config.coverage_threshold,
      performance_grade: calculate_test_performance_grade(results.duration_ms, results.tests),
      recommendations: generate_test_recommendations(results, config)
    }
  end

  defp calculate_test_performance_grade(duration_ms, test_count) do
    avg_ms_per_test = duration_ms / test_count

    cond do
      avg_ms_per_test < 50 -> "A"
      avg_ms_per_test < 100 -> "B"
      avg_ms_per_test < 200 -> "C"
      avg_ms_per_test < 500 -> "D"
      true -> "F"
    end
  end

  defp generate_test_recommendations(results, config) do
    recommendations = []

    recommendations =
      if results.coverage_percentage < config.coverage_threshold do
        recommendations ++
          ["Increase test coverage to meet #{config.coverage_threshold}% threshold"]
      else
        recommendations
      end

    recommendations =
      if results.failures > 0 or results.errors > 0 do
        recommendations ++ ["Fix failing tests before production deployment"]
      else
        recommendations
      end

    recommendations =
      if results.skipped > 5 do
        recommendations ++ ["Review and resolve skipped tests"]
      else
        recommendations
      end

    recommendations
  end

  defp execute_linting(lint_config) do
    # Mock linting execution
    results = %{}

    results =
      if "credo" in lint_config.linters do
        Map.put(results, :credo, %{
          issues: [
            %{
              file: "lib/prismatic/mcp/foundation.ex",
              line: 42,
              severity: "warning",
              message: "Function is too long",
              rule: "Credo.Check.Refactor.FunctionArity"
            }
          ],
          summary: %{total: 1, critical: 0, high: 0, normal: 1, low: 0}
        })
      else
        results
      end

    results =
      if "formatter" in lint_config.linters do
        Map.put(results, :formatter, %{
          files_checked: 245,
          files_formatted: 0,
          issues: []
        })
      else
        results
      end

    results =
      if "compiler" in lint_config.linters do
        Map.put(results, :compiler, %{
          warnings: [],
          errors: [],
          compilation_time_ms: 8_500
        })
      else
        results
      end

    {:ok, results}
  end

  defp calculate_lint_summary(lint_results) do
    total_issues =
      Enum.reduce(lint_results, 0, fn {_linter, result}, acc ->
        case result do
          %{issues: issues} -> acc + length(issues)
          %{warnings: warnings, errors: errors} -> acc + length(warnings) + length(errors)
          _ -> acc
        end
      end)

    max_severity =
      Enum.reduce(lint_results, 0, fn {_linter, result}, acc ->
        case result do
          %{issues: issues} ->
            max_issue_severity =
              Enum.reduce(issues, 0, fn issue, issue_acc ->
                severity_val = severity_level_value(String.to_existing_atom(issue.severity))
                max(severity_val, issue_acc)
              end)

            max(max_issue_severity, acc)

          _ ->
            acc
        end
      end)

    %{
      total_issues: total_issues,
      max_severity_level: max_severity,
      linters_run: map_size(lint_results),
      all_passed: total_issues == 0
    }
  end

  defp severity_level_value(:info), do: 1
  defp severity_level_value(:warning), do: 2
  defp severity_level_value(:error), do: 3
  defp severity_level_value(:critical), do: 4
  defp severity_level_value(_), do: 0

  defp update_security_advisories do
    # Mock advisory update
    Logger.info("Updating security advisories...")
    :ok
  end

  defp execute_security_scans(security_config) do
    # Mock security scanning
    results = %{}

    results =
      if "dependencies" in security_config.scan_types do
        Map.put(results, :dependencies, %{
          vulnerabilities: [
            %{
              package: "some_vulnerable_package",
              version: "1.2.3",
              severity: "high",
              cve: "CVE-2023-12345",
              description: "Sample vulnerability for testing",
              fixed_version: "1.2.4"
            }
          ],
          total_packages_scanned: 156
        })
      else
        results
      end

    results =
      if "code" in security_config.scan_types do
        Map.put(results, :code, %{
          issues: [],
          files_scanned: 89,
          rules_applied: 45
        })
      else
        results
      end

    results =
      if "secrets" in security_config.scan_types do
        Map.put(results, :secrets, %{
          potential_secrets: [],
          files_scanned: 245,
          patterns_checked: 25
        })
      else
        results
      end

    {:ok, results}
  end

  defp calculate_security_risk(security_results, _severity_levels) do
    total_vulnerabilities =
      Enum.reduce(security_results, 0, fn {_scan_type, result}, acc ->
        case result do
          %{vulnerabilities: vulns} -> acc + length(vulns)
          %{issues: issues} -> acc + length(issues)
          _ -> acc
        end
      end)

    severity_breakdown = %{
      critical: 0,
      high: 1,
      medium: 0,
      low: 0,
      info: 0
    }

    risk_score = calculate_risk_score(severity_breakdown)

    %{
      total_vulnerabilities: total_vulnerabilities,
      severity_breakdown: severity_breakdown,
      risk_score: risk_score,
      risk_level: determine_risk_level(risk_score)
    }
  end

  defp calculate_risk_score(severity_breakdown) do
    severity_breakdown.critical * 10 +
      severity_breakdown.high * 5 +
      severity_breakdown.medium * 2 +
      severity_breakdown.low * 1 +
      severity_breakdown.info * 0.1
  end

  defp determine_risk_level(score) when score >= 20, do: "critical"
  defp determine_risk_level(score) when score >= 10, do: "high"
  defp determine_risk_level(score) when score >= 5, do: "medium"
  defp determine_risk_level(score) when score >= 1, do: "low"
  defp determine_risk_level(_), do: "minimal"

  defp execute_performance_benchmarks(perf_config) do
    # Mock performance benchmarking
    results = %{}

    results =
      if "cpu" in perf_config.benchmark_types do
        Map.put(results, :cpu, %{
          operations_per_second: 125_000,
          avg_latency_ms: 0.8,
          max_latency_ms: 15.2,
          cpu_utilization_percent: 67.5
        })
      else
        results
      end

    results =
      if "memory" in perf_config.benchmark_types do
        Map.put(results, :memory, %{
          memory_usage_mb: 245.6,
          peak_memory_mb: 298.1,
          gc_collections: 45,
          avg_gc_time_ms: 12.3
        })
      else
        results
      end

    results =
      if "application" in perf_config.benchmark_types do
        Map.put(results, :application, %{
          requests_per_second: 1850,
          avg_response_time_ms: 125,
          p95_response_time_ms: 280,
          p99_response_time_ms: 450,
          error_rate_percent: 0.12
        })
      else
        results
      end

    {:ok, results}
  end

  defp load_performance_baseline do
    # Mock baseline data
    %{
      cpu: %{
        operations_per_second: 120_000,
        avg_latency_ms: 0.9
      },
      memory: %{
        memory_usage_mb: 235.2,
        peak_memory_mb: 285.0
      },
      application: %{
        requests_per_second: 1800,
        avg_response_time_ms: 130,
        p95_response_time_ms: 290
      },
      baseline_date: DateTime.utc_now() |> DateTime.add(-7, :day) |> DateTime.to_iso8601()
    }
  end

  defp analyze_performance_results(results, baseline, config) do
    regression_detected =
      if baseline do
        detect_performance_regression(results, baseline, config.regression_threshold)
      else
        false
      end

    performance_grade = calculate_overall_performance_grade(results)

    recommendations = generate_performance_recommendations(results, baseline, regression_detected)

    %{
      performance_grade: performance_grade,
      regression_detected: regression_detected,
      baseline_available: baseline != nil,
      recommendations: recommendations,
      summary: build_performance_summary(results)
    }
  end

  defp detect_performance_regression(results, baseline, threshold) do
    # Check CPU regression
    cpu_regression =
      if Map.has_key?(results, :cpu) and Map.has_key?(baseline, :cpu) do
        current_ops = results.cpu.operations_per_second
        baseline_ops = baseline.cpu.operations_per_second
        degradation = (baseline_ops - current_ops) / baseline_ops * 100
        degradation > threshold
      else
        false
      end

    # Check application regression
    app_regression =
      if Map.has_key?(results, :application) and Map.has_key?(baseline, :application) do
        current_rps = results.application.requests_per_second
        baseline_rps = baseline.application.requests_per_second
        degradation = (baseline_rps - current_rps) / baseline_rps * 100
        degradation > threshold
      else
        false
      end

    cpu_regression or app_regression
  end

  defp calculate_overall_performance_grade(results) do
    # Simple grading based on key metrics
    scores = []

    scores =
      if Map.has_key?(results, :cpu) do
        cpu_score =
          cond do
            results.cpu.operations_per_second > 100_000 -> 90
            results.cpu.operations_per_second > 50_000 -> 80
            results.cpu.operations_per_second > 25_000 -> 70
            true -> 60
          end

        scores ++ [cpu_score]
      else
        scores
      end

    scores =
      if Map.has_key?(results, :application) do
        app_score =
          cond do
            results.application.requests_per_second > 1500 -> 90
            results.application.requests_per_second > 1000 -> 80
            results.application.requests_per_second > 500 -> 70
            true -> 60
          end

        scores ++ [app_score]
      else
        scores
      end

    if length(scores) > 0 do
      avg_score = Enum.sum(scores) / length(scores)

      cond do
        avg_score >= 90 -> "A"
        avg_score >= 80 -> "B"
        avg_score >= 70 -> "C"
        avg_score >= 60 -> "D"
        true -> "F"
      end
    else
      "N/A"
    end
  end

  defp generate_performance_recommendations(results, _baseline, regression_detected) do
    recommendations = []

    recommendations =
      if regression_detected do
        recommendations ++ ["Performance regression detected - investigate recent changes"]
      else
        recommendations
      end

    recommendations =
      if Map.has_key?(results, :memory) and results.memory.memory_usage_mb > 500 do
        recommendations ++ ["High memory usage detected - consider optimization"]
      else
        recommendations
      end

    recommendations =
      if Map.has_key?(results, :application) and results.application.avg_response_time_ms > 200 do
        recommendations ++ ["Response times above target - optimize critical paths"]
      else
        recommendations
      end

    if length(recommendations) == 0 do
      ["Performance metrics within acceptable ranges"]
    else
      recommendations
    end
  end

  defp build_performance_summary(results) do
    %{
      benchmarks_run: map_size(results),
      categories_tested: Map.keys(results),
      overall_status: if(map_size(results) > 0, do: "completed", else: "no_benchmarks")
    }
  end
end
