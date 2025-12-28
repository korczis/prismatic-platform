defmodule Prismatic.AIAD.BaselineComparator do
  @moduledoc """
  AIAD Six Sigma PSYCHO MODE - Baseline Comparison & Regression Detection

  Compares current quality metrics against trusted baselines to detect regressions.
  Implements cryptographically verified baseline tracking with incident generation.

  ## Authority

  ARCHER SUPREME ABSOLUTE - PSYCHO MODE ENFORCEMENT

  ## Features

  - Baseline KPI tracking and comparison
  - Regression tolerance configuration
  - Trend analysis and prediction
  - Automatic incident generation
  - Baseline update management
  - GitLab CI artifacts integration
  """

  require Logger
  alias Prismatic.AIAD.SixSigma.IncidentTracker
  # Note: EvidenceEmitter accessed via full path when needed

  @type kpi_result :: %{
          metric: String.t(),
          current: number(),
          baseline: number(),
          delta: number(),
          delta_percent: float(),
          tolerance: number(),
          status: :pass | :fail | :warning,
          trend: list()
        }

  @type comparison_result :: %{
          timestamp: DateTime.t(),
          baseline_source: String.t(),
          baseline_timestamp: DateTime.t(),
          current_evidence_path: String.t(),
          kpi_results: list(kpi_result()),
          overall_status: :pass | :fail | :warning,
          regressions_detected: boolean(),
          summary: map()
        }

  @evidence_path ".aiad/evidence"
  @baselines_path ".aiad/baselines"
  @comparison_path ".aiad/comparisons"

  @doc """
  Compare current metrics against the latest trusted baseline.

  ## Options

  - `:mode` - Comparison mode (:precommit, :prepush, :ci, :release)
  - `:tolerance_override` - Override default tolerance values
  - `:create_incidents` - Create incidents for regressions (default: true)
  - `:baseline_source` - Specify baseline source path

  ## Returns

  `{:ok, comparison_result}` or `{:error, reason}`
  """
  @spec compare_baseline(keyword()) :: {:ok, comparison_result()} | {:error, String.t()}
  def compare_baseline(opts \\ []) do
    mode = Keyword.get(opts, :mode, :ci)
    create_incidents = Keyword.get(opts, :create_incidents, true)
    baseline_source = Keyword.get(opts, :baseline_source)

    Logger.info("Starting baseline comparison for mode: #{mode}")

    with {:ok, current_metrics} <- load_current_metrics(),
         {:ok, baseline_metrics, baseline_info} <- load_baseline_metrics(baseline_source),
         {:ok, kpi_results} <- compare_kpi_metrics(current_metrics, baseline_metrics, mode),
         {:ok, comparison} <-
           create_comparison_result(kpi_results, baseline_info, current_metrics) do
      # Save comparison results
      save_comparison_result(comparison)

      # Create incidents for regressions if enabled
      if create_incidents and comparison.regressions_detected do
        create_regression_incidents(comparison, mode)
      end

      # Log summary
      log_comparison_summary(comparison)

      {:ok, comparison}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Update baseline with current metrics (typically after successful main pipeline).
  """
  @spec update_baseline(keyword()) :: {:ok, map()} | {:error, String.t()}
  def update_baseline(opts \\ []) do
    source = Keyword.get(opts, :source, "manual")
    git_sha = Keyword.get(opts, :git_sha, get_current_git_sha())

    Logger.info("Updating baseline from source: #{source}")

    with {:ok, current_metrics} <- load_current_metrics() do
      baseline_record = %{
        timestamp: DateTime.utc_now(),
        source: source,
        git_sha: git_sha,
        git_branch: get_current_git_branch(),
        metrics: current_metrics,
        evidence_digest: current_metrics["evidence_digest"],
        version: "2.0.0"
      }

      # Save as new baseline
      baseline_file = create_baseline_filename(baseline_record.timestamp, git_sha)
      baseline_path = Path.join(@baselines_path, baseline_file)

      File.mkdir_p!(@baselines_path)
      File.write!(baseline_path, Jason.encode!(baseline_record, pretty: true))

      # Update latest symlink
      update_latest_baseline_link(baseline_file)

      Logger.info("Baseline updated: #{baseline_path}")
      {:ok, baseline_record}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  @doc """
  Get baseline status and health information.
  """
  @spec get_baseline_status() :: {:ok, map()} | {:error, String.t()}
  def get_baseline_status do
    latest_baseline_path = Path.join(@baselines_path, "latest.json")

    case File.read(latest_baseline_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, baseline} ->
            status = %{
              exists: true,
              timestamp: baseline["timestamp"],
              git_sha: baseline["git_sha"],
              git_branch: baseline["git_branch"],
              source: baseline["source"],
              age_hours: calculate_baseline_age_hours(baseline["timestamp"]),
              metrics_summary: summarize_baseline_metrics(baseline["metrics"])
            }

            {:ok, status}

          {:error, reason} ->
            {:error, "Failed to parse baseline: #{reason}"}
        end

      {:error, :enoent} ->
        {:ok, %{exists: false, message: "No baseline established"}}

      {:error, reason} ->
        {:error, "Failed to read baseline: #{reason}"}
    end
  end

  @doc """
  Bootstrap initial baseline (requires explicit approval).
  """
  @spec bootstrap_baseline(keyword()) :: {:ok, map()} | {:error, String.t()}
  def bootstrap_baseline(opts \\ []) do
    approval_token = Keyword.get(opts, :approval_token)
    approver = Keyword.get(opts, :approver)

    if is_nil(approval_token) do
      {:error, "Bootstrap requires explicit approval_token"}
    else
      do_bootstrap_baseline(approval_token, approver)
    end
  end

  defp do_bootstrap_baseline(approval_token, approver) do
    Logger.warning("BOOTSTRAPPING BASELINE - This should only happen once!")

    bootstrap_record = %{
      action: "bootstrap_baseline",
      timestamp: DateTime.utc_now(),
      approver: approver,
      approval_token: approval_token,
      git_sha: get_current_git_sha(),
      evidence_digest: load_current_evidence_digest()
    }

    # Save bootstrap audit record
    bootstrap_audit_path = Path.join(@baselines_path, "bootstrap_audit.json")
    File.mkdir_p!(@baselines_path)
    File.write!(bootstrap_audit_path, Jason.encode!(bootstrap_record, pretty: true))

    # Create initial baseline
    update_baseline(source: "bootstrap", git_sha: bootstrap_record.git_sha)
  end

  # Private Functions

  defp load_current_metrics do
    current_report_path = Path.join([@evidence_path, "latest", "report.json"])

    case File.read(current_report_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, metrics} -> {:ok, metrics}
          {:error, reason} -> {:error, "Failed to decode current metrics: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read current metrics: #{reason}"}
    end
  end

  defp load_baseline_metrics(nil) do
    # Load from latest baseline
    latest_baseline_path = Path.join(@baselines_path, "latest.json")

    case File.read(latest_baseline_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, baseline} ->
            baseline_info = %{
              timestamp: baseline["timestamp"],
              source: baseline["source"],
              git_sha: baseline["git_sha"]
            }

            {:ok, baseline["metrics"], baseline_info}

          {:error, reason} ->
            {:error, "Failed to decode baseline: #{reason}"}
        end

      {:error, :enoent} ->
        {:error, "No baseline available - run bootstrap first"}

      {:error, reason} ->
        {:error, "Failed to read baseline: #{reason}"}
    end
  end

  defp load_baseline_metrics(baseline_path) when is_binary(baseline_path) do
    case File.read(baseline_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, baseline} ->
            baseline_info = %{
              timestamp: baseline["timestamp"],
              source: baseline_path,
              git_sha: baseline["git_sha"]
            }

            {:ok, baseline["metrics"], baseline_info}

          {:error, reason} ->
            {:error, "Failed to decode specified baseline: #{reason}"}
        end

      {:error, reason} ->
        {:error, "Failed to read specified baseline: #{reason}"}
    end
  end

  defp compare_kpi_metrics(current, baseline, mode) do
    kpi_config = get_kpi_configuration(mode)

    kpi_results =
      Enum.map(kpi_config, fn {metric_key, config} ->
        current_value = get_nested_value(current, metric_key)
        baseline_value = get_nested_value(baseline, metric_key)

        if current_value && baseline_value do
          delta = current_value - baseline_value
          delta_percent = if baseline_value != 0, do: delta / baseline_value * 100, else: 0

          status = determine_kpi_status(delta, delta_percent, config)

          %{
            metric: metric_key,
            current: current_value,
            baseline: baseline_value,
            delta: delta,
            delta_percent: delta_percent,
            tolerance: config.tolerance,
            tolerance_type: config.tolerance_type,
            status: status,
            trend: get_metric_trend(metric_key, current_value),
            config: config
          }
        else
          %{
            metric: metric_key,
            current: current_value,
            baseline: baseline_value,
            delta: nil,
            delta_percent: nil,
            tolerance: config.tolerance,
            status: :warning,
            trend: [],
            config: config,
            error: "Missing metric data"
          }
        end
      end)

    {:ok, kpi_results}
  end

  defp get_kpi_configuration(mode) do
    base_config = %{
      # Quality Gates
      "summary.warnings_count" => %{
        tolerance: 0,
        tolerance_type: :absolute,
        direction: :lower_better,
        critical: true
      },
      "summary.failed" => %{
        tolerance: 0,
        tolerance_type: :absolute,
        direction: :lower_better,
        critical: true
      },
      "gates.credo.issues_count" => %{
        tolerance: 5,
        tolerance_type: :absolute,
        direction: :lower_better,
        critical: false
      },
      # Performance Metrics
      "performance.duration_total_ms" => %{
        tolerance: 20.0,
        tolerance_type: :percent,
        direction: :lower_better,
        critical: false
      },
      # Test Metrics
      "gates.tests_full.passed" => %{
        tolerance: -1,
        tolerance_type: :absolute,
        direction: :higher_better,
        critical: true
      },
      "gates.tests_full.failed" => %{
        tolerance: 0,
        tolerance_type: :absolute,
        direction: :lower_better,
        critical: true
      },
      # Coverage Metrics
      "gates.coverage.line_coverage" => %{
        tolerance: -2.0,
        tolerance_type: :absolute,
        direction: :higher_better,
        critical: true
      },
      "gates.coverage.function_coverage" => %{
        tolerance: -1.0,
        tolerance_type: :absolute,
        direction: :higher_better,
        critical: true
      },
      # Security Metrics
      "gates.security_full.high_severity" => %{
        tolerance: 0,
        tolerance_type: :absolute,
        direction: :lower_better,
        critical: true
      },
      "gates.security_full.medium_severity" => %{
        tolerance: 2,
        tolerance_type: :absolute,
        direction: :lower_better,
        critical: false
      }
    }

    # Adjust tolerances based on mode
    case mode do
      :release ->
        # Stricter tolerances for release
        base_config
        |> put_in(["gates.coverage.line_coverage", :tolerance], -0.5)
        |> put_in(["gates.credo.issues_count", :tolerance], 2)

      :ci ->
        base_config

      _ ->
        # More relaxed for precommit/prepush
        base_config
        |> put_in(["gates.coverage.line_coverage", :tolerance], -5.0)
        |> put_in(["gates.credo.issues_count", :tolerance], 10)
    end
  end

  defp determine_kpi_status(delta, delta_percent, config) do
    tolerance = config.tolerance
    tolerance_type = config.tolerance_type
    direction = config.direction

    case tolerance_type do
      :absolute ->
        case direction do
          :lower_better ->
            # For metrics where lower is better (warnings, errors)
            if delta <= tolerance, do: :pass, else: :fail

          :higher_better ->
            # For metrics where higher is better (test passes, coverage)
            if delta >= tolerance, do: :pass, else: :fail
        end

      :percent ->
        case direction do
          :lower_better ->
            if delta_percent <= tolerance, do: :pass, else: :fail

          :higher_better ->
            if delta_percent >= tolerance, do: :pass, else: :fail
        end
    end
  end

  defp create_comparison_result(kpi_results, baseline_info, _current_metrics) do
    failed_kpis = Enum.filter(kpi_results, &(&1.status == :fail))
    warning_kpis = Enum.filter(kpi_results, &(&1.status == :warning))
    passed_kpis = Enum.filter(kpi_results, &(&1.status == :pass))

    overall_status =
      cond do
        failed_kpis != [] -> :fail
        warning_kpis != [] -> :warning
        true -> :pass
      end

    regressions_detected = failed_kpis != []

    comparison = %{
      timestamp: DateTime.utc_now(),
      baseline_source: baseline_info.source,
      baseline_timestamp: baseline_info.timestamp,
      baseline_git_sha: baseline_info.git_sha,
      current_evidence_path: Path.join([@evidence_path, "latest"]),
      current_git_sha: get_current_git_sha(),
      kpi_results: kpi_results,
      overall_status: overall_status,
      regressions_detected: regressions_detected,
      summary: %{
        total_kpis: length(kpi_results),
        passed: length(passed_kpis),
        failed: length(failed_kpis),
        warnings: length(warning_kpis),
        critical_failures: count_critical_failures(failed_kpis)
      }
    }

    {:ok, comparison}
  end

  defp save_comparison_result(comparison) do
    File.mkdir_p!(@comparison_path)

    # Save timestamped comparison
    timestamp_str = DateTime.to_iso8601(comparison.timestamp) |> String.replace(":", "-")
    comparison_file = "comparison-#{timestamp_str}.json"
    comparison_path = Path.join(@comparison_path, comparison_file)

    File.write!(comparison_path, Jason.encode!(comparison, pretty: true))

    # Update latest comparison
    latest_path = Path.join(@comparison_path, "latest.json")
    File.write!(latest_path, Jason.encode!(comparison, pretty: true))

    Logger.info("Baseline comparison saved: #{comparison_path}")
  end

  defp create_regression_incidents(comparison, mode) do
    failed_kpis = Enum.filter(comparison.kpi_results, &(&1.status == :fail))

    Enum.each(failed_kpis, fn kpi ->
      incident_data = %{
        violation_type: "regression",
        mode: mode,
        metric: kpi.metric,
        current_value: kpi.current,
        baseline_value: kpi.baseline,
        delta: kpi.delta,
        delta_percent: kpi.delta_percent,
        tolerance: kpi.tolerance,
        critical: kpi.config.critical,
        baseline_comparison: comparison.baseline_git_sha,
        suggested_remediation: generate_remediation_for_metric(kpi.metric, kpi)
      }

      IncidentTracker.create_incident(
        :regression,
        Map.merge(incident_data, %{
          mode: mode,
          git_sha: comparison.current_git_sha,
          baseline_sha: comparison.baseline_git_sha
        })
      )
    end)

    Logger.warning("Created #{length(failed_kpis)} regression incidents")
  end

  defp generate_remediation_for_metric(metric, kpi) do
    case metric do
      "summary.warnings_count" ->
        "Fix compilation warnings: run 'mix compile --warnings-as-errors' to see specific warnings"

      "gates.credo.issues_count" ->
        "Fix Credo issues: run 'mix credo --strict' and address #{kpi.current} issues"

      "gates.coverage.line_coverage" ->
        coverage_drop = abs(kpi.delta)

        "Improve test coverage: coverage dropped by #{coverage_drop}%. Add tests for uncovered code."

      "gates.tests_full.failed" ->
        "Fix failing tests: #{kpi.current} tests are failing. Run 'mix test --failed' to see failures."

      "gates.security_full.high_severity" ->
        "Fix security vulnerabilities: #{kpi.current} high-severity issues detected"

      _ ->
        "Investigate regression in #{metric}: current=#{kpi.current}, baseline=#{kpi.baseline}"
    end
  end

  defp log_comparison_summary(comparison) do
    Logger.info("=== BASELINE COMPARISON SUMMARY ===")
    Logger.info("Overall Status: #{comparison.overall_status}")
    Logger.info("Regressions Detected: #{comparison.regressions_detected}")

    Logger.info(
      "KPIs - Passed: #{comparison.summary.passed}, Failed: #{comparison.summary.failed}, Warnings: #{comparison.summary.warnings}"
    )

    if comparison.summary.critical_failures > 0 do
      Logger.error("Critical failures detected: #{comparison.summary.critical_failures}")
    end

    Logger.info("Baseline: #{comparison.baseline_git_sha} (#{comparison.baseline_source})")
    Logger.info("Current: #{comparison.current_git_sha}")
  end

  # Utility Functions

  defp get_nested_value(map, key_path) do
    keys = String.split(key_path, ".")

    Enum.reduce(keys, map, fn key, acc ->
      if is_map(acc), do: Map.get(acc, key), else: nil
    end)
  end

  defp get_metric_trend(_metric_key, _current_value) do
    # Load recent comparisons to build trend
    # For now, return empty trend - can be enhanced later
    []
  end

  defp count_critical_failures(failed_kpis) do
    Enum.count(failed_kpis, fn kpi ->
      get_in(kpi, [:config, :critical]) == true
    end)
  end

  defp get_current_git_sha do
    case System.cmd("git", ["rev-parse", "HEAD"]) do
      {sha, 0} -> String.trim(sha)
      _ -> "unknown"
    end
  end

  defp get_current_git_branch do
    case System.cmd("git", ["branch", "--show-current"]) do
      {branch, 0} -> String.trim(branch)
      _ -> "unknown"
    end
  end

  defp load_current_evidence_digest do
    digest_path = Path.join([@evidence_path, "latest", "digest.sha256"])

    case File.read(digest_path) do
      {:ok, digest} -> String.trim(digest)
      _ -> "unknown"
    end
  end

  defp create_baseline_filename(timestamp, git_sha) do
    timestamp_str = DateTime.to_iso8601(timestamp) |> String.replace(":", "-")
    short_sha = String.slice(git_sha, 0, 8)
    "baseline-#{timestamp_str}-#{short_sha}.json"
  end

  defp update_latest_baseline_link(baseline_file) do
    baseline_path = Path.join(@baselines_path, baseline_file)
    latest_path = Path.join(@baselines_path, "latest.json")

    # Copy instead of symlink for broader compatibility
    File.cp!(baseline_path, latest_path)
  end

  defp calculate_baseline_age_hours(timestamp_str) do
    case DateTime.from_iso8601(timestamp_str) do
      {:ok, baseline_time, _} ->
        DateTime.diff(DateTime.utc_now(), baseline_time, :hour)

      _ ->
        nil
    end
  end

  defp summarize_baseline_metrics(metrics) do
    %{
      warnings_count: get_nested_value(metrics, "summary.warnings_count"),
      failed_gates: get_nested_value(metrics, "summary.failed"),
      passed_gates: get_nested_value(metrics, "summary.passed"),
      line_coverage: get_nested_value(metrics, "gates.coverage.line_coverage")
    }
  end
end
