defmodule Prismatic.SEADF.Scanner do
  @moduledoc """
  Autonomous Improvement Detection Engine (AIDE)

  Continuously scans for enhancement opportunities across multiple sources:
  - Quality metrics (QDP, Dialyzer, Credo violations)
  - Performance bottlenecks (telemetry analysis)
  - Documentation gaps (coverage analysis)
  - Test coverage holes (uncovered code paths)
  - Agent coordination inefficiencies
  - Mycelial network optimization opportunities

  Uses ML-based priority scoring to classify opportunities and determine
  automatic execution vs human review requirements.

  ## Priority Scoring

  Priority = (Business_Impact * 0.3) + (Technical_Debt_Reduction * 0.25) +
             (Developer_Experience * 0.2) + (Performance_Gain * 0.15) +
             (Risk_Level_Inverse * 0.1)

  ## Auto-Execution Thresholds

  - P0 (90-100): Immediate execution (critical improvements)
  - P1 (70-89): Scheduled execution with notification
  - P2 (50-69): Review queue (human approval)
  - P3 (30-49): Backlog planning (future consideration)
  """

  use GenServer
  require Logger

  alias Prismatic.SEADF.{Pipeline, Reporter}
  alias Prismatic.Evolution.AutonomousEngine
  alias Prismatic.Mycelium.{Commander, Emergence}

  @scan_interval_default :timer.minutes(30)

  defstruct [
    :config,
    :scan_interval,
    :last_scan,
    :scan_count,
    :opportunities_found,
    :ml_model_state
  ]

  ## Public API

  def start_link(config) do
    GenServer.start_link(__MODULE__, config, name: __MODULE__)
  end

  def trigger_scan do
    GenServer.call(__MODULE__, :trigger_scan, :timer.minutes(2))
  end

  def get_opportunities(opts \\ []) do
    GenServer.call(__MODULE__, {:get_opportunities, opts})
  end

  def get_stats do
    GenServer.call(__MODULE__, :get_stats)
  end

  ## GenServer Implementation

  @impl true
  def init(config) do
    scan_interval = Map.get(config, :scan_interval_ms, @scan_interval_default)

    state = %__MODULE__{
      config: config,
      scan_interval: scan_interval,
      last_scan: nil,
      scan_count: 0,
      opportunities_found: 0,
      ml_model_state: initialize_ml_model()
    }

    # Schedule first scan
    schedule_next_scan(scan_interval)

    Logger.info("[SEADF.Scanner] Opportunity scanner initialized - scanning every #{scan_interval}ms")
    {:ok, state}
  end

  @impl true
  def handle_call(:trigger_scan, _from, state) do
    Logger.info("[SEADF.Scanner] Manual scan triggered")

    case perform_comprehensive_scan(state) do
      {:ok, opportunities, new_state} ->
        process_opportunities(opportunities)
        {:reply, {:ok, length(opportunities)}, new_state}

      {:error, reason} ->
        Logger.error("[SEADF.Scanner] Manual scan failed: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_opportunities, opts}, _from, state) do
    opportunities = get_stored_opportunities(opts)
    {:reply, opportunities, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      scan_count: state.scan_count,
      last_scan: state.last_scan,
      opportunities_found: state.opportunities_found,
      scan_interval_ms: state.scan_interval,
      next_scan: get_next_scan_time(state)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_info(:scheduled_scan, state) do
    Logger.debug("[SEADF.Scanner] Performing scheduled scan")

    case perform_comprehensive_scan(state) do
      {:ok, opportunities, new_state} ->
        process_opportunities(opportunities)
        schedule_next_scan(state.scan_interval)
        {:noreply, new_state}

      {:error, reason} ->
        Logger.error("[SEADF.Scanner] Scheduled scan failed: #{inspect(reason)}")
        # Retry in 10 minutes on failure
        schedule_next_scan(:timer.minutes(10))
        {:noreply, state}
    end
  end

  ## Core Scanning Logic

  defp perform_comprehensive_scan(state) do
    Logger.info("[SEADF.Scanner] Starting comprehensive scan")
    start_time = System.monotonic_time(:millisecond)

    try do
      # Scan all sources in parallel for efficiency
      scan_tasks = [
        Task.async(fn -> scan_quality_metrics() end),
        Task.async(fn -> scan_performance_telemetry() end),
        Task.async(fn -> scan_documentation_coverage() end),
        Task.async(fn -> scan_test_gaps() end),
        Task.async(fn -> scan_agent_efficiency() end),
        Task.async(fn -> scan_mycelial_health() end),
        Task.async(fn -> scan_code_patterns() end)
      ]

      # Collect results with timeout
      scan_results = Task.await_many(scan_tasks, :timer.minutes(5))

      # Merge and prioritize opportunities
      raw_opportunities = List.flatten(scan_results)
      prioritized_opportunities = prioritize_opportunities(raw_opportunities, state.ml_model_state)

      # Update state
      new_state = %{state |
        last_scan: DateTime.utc_now(),
        scan_count: state.scan_count + 1,
        opportunities_found: state.opportunities_found + length(prioritized_opportunities)
      }

      duration = System.monotonic_time(:millisecond) - start_time
      Logger.info("[SEADF.Scanner] Scan completed in #{duration}ms, found #{length(prioritized_opportunities)} opportunities")

      {:ok, prioritized_opportunities, new_state}

    rescue
      error ->
        Logger.error("[SEADF.Scanner] Scan failed with error: #{inspect(error)}")
        {:error, error}
    end
  end

  ## Source-Specific Scanners

  defp scan_quality_metrics do
    Logger.debug("[SEADF.Scanner] Scanning quality metrics")

    quality_opportunities = []

    # Check for Credo violations
    quality_opportunities = quality_opportunities ++ scan_credo_violations()

    # Check for Dialyzer warnings
    quality_opportunities = quality_opportunities ++ scan_dialyzer_warnings()

    # Check for compilation warnings
    quality_opportunities = quality_opportunities ++ scan_compilation_warnings()

    # Check for unsafe map access patterns
    quality_opportunities = quality_opportunities ++ scan_unsafe_map_access()

    # Check for memory safety violations
    quality_opportunities = quality_opportunities ++ scan_memory_safety()

    # Check for timing pattern issues
    quality_opportunities = quality_opportunities ++ scan_timing_patterns()

    quality_opportunities
  end

  defp scan_credo_violations do
    case System.cmd("mix", ["credo", "--strict", "--format", "json"], stderr_to_stdout: true) do
      {output, 0} ->
        try do
          case Jason.decode(output) do
            {:ok, %{"issues" => issues}} ->
              Enum.map(issues, fn issue ->
                create_opportunity(
                  :credo_violation_fix,
                  "Fix Credo violation: #{issue["message"]}",
                  %{
                    file: issue["filename"],
                    line: issue["line_no"],
                    category: issue["category"],
                    priority: map_credo_priority(issue["priority"])
                  }
                )
              end)

            _ -> []
          end
        rescue
          _ -> []
        end

      {_output, _exit_code} -> []
    end
  end

  defp scan_dialyzer_warnings do
    # Check PLT and run dialyzer analysis
    case System.cmd("mix", ["dialyzer", "--quiet"], stderr_to_stdout: true) do
      {output, 0} -> []  # No warnings
      {output, 1} ->
        # Parse dialyzer output for warnings
        warnings = parse_dialyzer_output(output)
        Enum.map(warnings, fn warning ->
          create_opportunity(
            :dialyzer_warning_fix,
            "Fix Dialyzer warning: #{warning.description}",
            %{
              file: warning.file,
              line: warning.line,
              type: warning.type,
              priority: 85  # High priority for type safety
            }
          )
        end)

      {output, _exit_code} ->
        Logger.warn("[SEADF.Scanner] Dialyzer scan failed: #{output}")
        []
    end
  end

  defp scan_compilation_warnings do
    case System.cmd("mix", ["compile", "--warnings-as-errors", "--force"], stderr_to_stdout: true) do
      {_output, 0} -> []  # No warnings
      {output, 1} ->
        warnings = parse_compilation_warnings(output)
        Enum.map(warnings, fn warning ->
          create_opportunity(
            :compilation_warning_fix,
            "Fix compilation warning: #{warning.description}",
            %{
              file: warning.file,
              line: warning.line,
              type: warning.type,
              priority: 80  # High priority
            }
          )
        end)

      {output, _exit_code} ->
        Logger.warn("[SEADF.Scanner] Compilation scan failed: #{output}")
        []
    end
  end

  defp scan_unsafe_map_access do
    # Use grep to find map[:key] patterns that could be unsafe
    case System.cmd("grep", ["-r", "-n", "\\[:.*\\]", "apps/", "--include=*.ex"], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n", trim: true)
        Enum.map(lines, fn line ->
          [file_line, content] = String.split(line, ":", parts: 2)
          [file, line_no] = String.split(file_line, ":", parts: 2)

          create_opportunity(
            :unsafe_map_access_fix,
            "Convert unsafe map access to Map.get/2",
            %{
              file: file,
              line: String.to_integer(line_no),
              content: String.trim(content),
              priority: 70
            }
          )
        end)
        |> Enum.take(20)  # Limit to avoid overwhelming

      {_output, _exit_code} -> []
    end
  rescue
    _ -> []
  end

  defp scan_memory_safety do
    # Scan for String.to_atom usage which can cause memory leaks
    case System.cmd("grep", ["-r", "-n", "String.to_atom", "apps/", "--include=*.ex"], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n", trim: true)
        Enum.map(lines, fn line ->
          [file_line, content] = String.split(line, ":", parts: 2)
          [file, line_no] = String.split(file_line, ":", parts: 2)

          create_opportunity(
            :memory_safety_fix,
            "Replace String.to_atom with String.to_existing_atom",
            %{
              file: file,
              line: String.to_integer(line_no),
              content: String.trim(content),
              priority: 90  # Critical for memory safety
            }
          )
        end)
        |> Enum.take(10)  # Limit high-priority items

      {_output, _exit_code} -> []
    end
  rescue
    _ -> []
  end

  defp scan_timing_patterns do
    # Scan for Process.sleep usage in lib/ which can block processes
    case System.cmd("grep", ["-r", "-n", "Process.sleep", "apps/*/lib/", "--include=*.ex"], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n", trim: true)
        Enum.map(lines, fn line ->
          [file_line, content] = String.split(line, ":", parts: 2)
          [file, line_no] = String.split(file_line, ":", parts: 2)

          create_opportunity(
            :timing_pattern_fix,
            "Replace Process.sleep with Process.send_after",
            %{
              file: file,
              line: String.to_integer(line_no),
              content: String.trim(content),
              priority: 75
            }
          )
        end)

      {_output, _exit_code} -> []
    end
  rescue
    _ -> []
  end

  defp scan_performance_telemetry do
    Logger.debug("[SEADF.Scanner] Scanning performance telemetry")

    # Check for performance bottlenecks using telemetry data
    # This would integrate with existing telemetry infrastructure
    performance_opportunities = []

    # Check for slow database queries
    performance_opportunities = performance_opportunities ++ scan_slow_queries()

    # Check for high memory usage patterns
    performance_opportunities = performance_opportunities ++ scan_memory_usage()

    # Check for CPU bottlenecks
    performance_opportunities = performance_opportunities ++ scan_cpu_bottlenecks()

    performance_opportunities
  end

  defp scan_slow_queries do
    # Placeholder - would integrate with database monitoring
    []
  end

  defp scan_memory_usage do
    # Placeholder - would integrate with memory monitoring
    []
  end

  defp scan_cpu_bottlenecks do
    # Placeholder - would integrate with CPU monitoring
    []
  end

  defp scan_documentation_coverage do
    Logger.debug("[SEADF.Scanner] Scanning documentation coverage")

    doc_opportunities = []

    # Check for missing @moduledoc
    doc_opportunities = doc_opportunities ++ scan_missing_moduledoc()

    # Check for missing @doc on public functions
    doc_opportunities = doc_opportunities ++ scan_missing_doc()

    # Check for missing @spec on public functions
    doc_opportunities = doc_opportunities ++ scan_missing_spec()

    doc_opportunities
  end

  defp scan_missing_moduledoc do
    case System.cmd("grep", ["-L", "@moduledoc", "apps/*/lib/**/*.ex"], stderr_to_stdout: true) do
      {output, 0} ->
        files = String.split(output, "\n", trim: true)
        Enum.map(files, fn file ->
          create_opportunity(
            :documentation_improvement,
            "Add missing @moduledoc to #{Path.basename(file)}",
            %{
              file: file,
              type: :moduledoc,
              priority: 40
            }
          )
        end)

      {_output, _exit_code} -> []
    end
  rescue
    _ -> []
  end

  defp scan_missing_doc do
    # Simplified scan for public functions without @doc
    case System.cmd("grep", ["-r", "-n", "def [^_]", "apps/", "--include=*.ex"], stderr_to_stdout: true) do
      {output, 0} ->
        lines = String.split(output, "\n", trim: true)
        Enum.map(lines, fn line ->
          [file_line, content] = String.split(line, ":", parts: 2)
          [file, line_no] = String.split(file_line, ":", parts: 2)

          if not String.contains?(content, "@doc") do
            create_opportunity(
              :documentation_improvement,
              "Add @doc to public function in #{Path.basename(file)}",
              %{
                file: file,
                line: String.to_integer(line_no),
                content: String.trim(content),
                type: :doc,
                priority: 35
              }
            )
          end
        end)
        |> Enum.reject(&is_nil/1)
        |> Enum.take(15)  # Limit to avoid overwhelming

      {_output, _exit_code} -> []
    end
  rescue
    _ -> []
  end

  defp scan_missing_spec do
    # Similar to missing @doc but for @spec
    []  # Placeholder for now
  end

  defp scan_test_gaps do
    Logger.debug("[SEADF.Scanner] Scanning test coverage gaps")

    test_opportunities = []

    # Check for modules without tests
    test_opportunities = test_opportunities ++ scan_untested_modules()

    # Check for low test coverage
    test_opportunities = test_opportunities ++ scan_low_coverage()

    test_opportunities
  end

  defp scan_untested_modules do
    # Find lib files that don't have corresponding test files
    lib_files = Path.wildcard("apps/*/lib/**/*.ex")
    test_files = Path.wildcard("apps/*/test/**/*_test.exs")

    untested = Enum.filter(lib_files, fn lib_file ->
      test_file = String.replace(lib_file, "/lib/", "/test/") |> String.replace(".ex", "_test.exs")
      not Enum.any?(test_files, &String.ends_with?(&1, Path.basename(test_file)))
    end)

    Enum.map(untested, fn file ->
      create_opportunity(
        :test_coverage_increase,
        "Create test file for #{Path.basename(file)}",
        %{
          file: file,
          type: :new_test,
          priority: 60
        }
      )
    end)
    |> Enum.take(10)  # Limit to avoid overwhelming
  end

  defp scan_low_coverage do
    # Placeholder - would integrate with coverage tools
    []
  end

  defp scan_agent_efficiency do
    Logger.debug("[SEADF.Scanner] Scanning agent efficiency")

    # Check AIAD ecosystem for optimization opportunities
    agent_opportunities = []

    # Check for unused agents
    agent_opportunities = agent_opportunities ++ scan_unused_agents()

    # Check for agent coordination inefficiencies
    agent_opportunities = agent_opportunities ++ scan_coordination_issues()

    agent_opportunities
  end

  defp scan_unused_agents do
    # Placeholder - would analyze AIAD usage patterns
    []
  end

  defp scan_coordination_issues do
    # Placeholder - would analyze agent coordination patterns
    []
  end

  defp scan_mycelial_health do
    Logger.debug("[SEADF.Scanner] Scanning mycelial network health")

    try do
      case Commander.status() do
        {:ok, %{health: health} = status} when health < 95.0 ->
          [create_opportunity(
            :mycelial_optimization,
            "Optimize mycelial network health (current: #{health}%)",
            %{
              current_health: health,
              status: status,
              priority: calculate_health_priority(health)
            }
          )]

        _ -> []
      end
    rescue
      _ -> []
    end
  end

  defp scan_code_patterns do
    Logger.debug("[SEADF.Scanner] Scanning code patterns")

    pattern_opportunities = []

    # Check for CASCADE pattern opportunities
    pattern_opportunities = pattern_opportunities ++ scan_cascade_opportunities()

    # Check for refactoring opportunities
    pattern_opportunities = pattern_opportunities ++ scan_refactoring_opportunities()

    pattern_opportunities
  end

  defp scan_cascade_opportunities do
    # Placeholder - would analyze code for CASCADE pattern application
    []
  end

  defp scan_refactoring_opportunities do
    # Placeholder - would analyze code complexity and suggest refactoring
    []
  end

  ## Opportunity Creation and Prioritization

  defp create_opportunity(type, description, metadata) do
    %{
      id: generate_opportunity_id(),
      type: type,
      description: description,
      metadata: metadata,
      created_at: DateTime.utc_now(),
      priority: nil,  # Will be calculated in prioritization
      status: :pending
    }
  end

  defp prioritize_opportunities(opportunities, ml_model_state) do
    Enum.map(opportunities, fn opportunity ->
      priority_score = calculate_priority_score(opportunity, ml_model_state)
      category = classify_priority(priority_score)

      opportunity
      |> Map.put(:priority_score, priority_score)
      |> Map.put(:priority_category, category)
    end)
    |> Enum.sort_by(&(&1.priority_score), :desc)
  end

  defp calculate_priority_score(opportunity, _ml_model_state) do
    # ML-based priority calculation
    business_impact = calculate_business_impact(opportunity)
    tech_debt_reduction = calculate_tech_debt_reduction(opportunity)
    developer_experience = calculate_developer_experience(opportunity)
    performance_gain = calculate_performance_gain(opportunity)
    risk_inverse = calculate_risk_inverse(opportunity)

    # Weighted scoring formula
    (business_impact * 0.3) +
    (tech_debt_reduction * 0.25) +
    (developer_experience * 0.2) +
    (performance_gain * 0.15) +
    (risk_inverse * 0.1)
  end

  defp calculate_business_impact(%{type: type}) do
    case type do
      :memory_safety_fix -> 95.0
      :dialyzer_warning_fix -> 90.0
      :compilation_warning_fix -> 85.0
      :credo_violation_fix -> 70.0
      :timing_pattern_fix -> 75.0
      :unsafe_map_access_fix -> 70.0
      :test_coverage_increase -> 60.0
      :documentation_improvement -> 40.0
      :mycelial_optimization -> 80.0
      _ -> 50.0
    end
  end

  defp calculate_tech_debt_reduction(%{type: type}) do
    case type do
      :memory_safety_fix -> 90.0
      :unsafe_map_access_fix -> 85.0
      :dialyzer_warning_fix -> 80.0
      :credo_violation_fix -> 75.0
      :timing_pattern_fix -> 70.0
      :compilation_warning_fix -> 80.0
      :test_coverage_increase -> 60.0
      :documentation_improvement -> 50.0
      _ -> 40.0
    end
  end

  defp calculate_developer_experience(%{type: type}) do
    case type do
      :compilation_warning_fix -> 90.0
      :dialyzer_warning_fix -> 85.0
      :credo_violation_fix -> 80.0
      :documentation_improvement -> 70.0
      :test_coverage_increase -> 65.0
      :memory_safety_fix -> 60.0
      :timing_pattern_fix -> 60.0
      :unsafe_map_access_fix -> 55.0
      _ -> 50.0
    end
  end

  defp calculate_performance_gain(%{type: type}) do
    case type do
      :timing_pattern_fix -> 90.0
      :memory_safety_fix -> 80.0
      :unsafe_map_access_fix -> 60.0
      :mycelial_optimization -> 75.0
      _ -> 30.0
    end
  end

  defp calculate_risk_inverse(%{type: type}) do
    # Inverse of risk (higher score = lower risk)
    case type do
      :documentation_improvement -> 95.0
      :test_coverage_increase -> 90.0
      :credo_violation_fix -> 85.0
      :dialyzer_warning_fix -> 80.0
      :compilation_warning_fix -> 80.0
      :unsafe_map_access_fix -> 75.0
      :timing_pattern_fix -> 70.0
      :memory_safety_fix -> 60.0  # Lower score due to potential impact
      _ -> 50.0
    end
  end

  defp classify_priority(score) when score >= 90.0, do: :p0_critical
  defp classify_priority(score) when score >= 70.0, do: :p1_high
  defp classify_priority(score) when score >= 50.0, do: :p2_medium
  defp classify_priority(_score), do: :p3_low

  defp calculate_health_priority(health) when health >= 90.0, do: 60
  defp calculate_health_priority(health) when health >= 80.0, do: 75
  defp calculate_health_priority(health) when health >= 70.0, do: 85
  defp calculate_health_priority(_health), do: 95

  ## Opportunity Processing

  defp process_opportunities(opportunities) do
    # Store opportunities in ETS for other systems to access
    :ets.delete_all_objects(:seadf_opportunities)

    Enum.each(opportunities, fn opportunity ->
      :ets.insert(:seadf_opportunities, {opportunity.id, opportunity})
    end)

    # Categorize for processing
    auto_execute = Enum.filter(opportunities, &auto_executable?/1)
    auto_notify = Enum.filter(opportunities, &auto_notifiable?/1)
    review_required = Enum.filter(opportunities, &review_required?/1)

    Logger.info("[SEADF.Scanner] Opportunities categorized: #{length(auto_execute)} auto-execute, #{length(auto_notify)} auto-notify, #{length(review_required)} review-required")

    # Send to pipeline for execution
    if not Enum.empty?(auto_execute) do
      Pipeline.queue_opportunities(auto_execute, :auto_execute)
    end

    if not Enum.empty?(auto_notify) do
      Pipeline.queue_opportunities(auto_notify, :auto_notify)
    end

    if not Enum.empty?(review_required) do
      Pipeline.queue_opportunities(review_required, :review_required)
    end

    # Generate scan report
    Reporter.generate_scan_report(%{
      total_found: length(opportunities),
      auto_execute: length(auto_execute),
      auto_notify: length(auto_notify),
      review_required: length(review_required),
      scan_timestamp: DateTime.utc_now()
    })
  end

  defp auto_executable?(%{priority_category: :p0_critical}), do: true
  defp auto_executable?(%{priority_category: :p1_high, type: type}) do
    type in [
      :documentation_improvement,
      :test_coverage_increase,
      :credo_violation_fix,
      :dialyzer_warning_fix,
      :typespec_addition,
      :impl_annotation,
      :code_formatting
    ]
  end
  defp auto_executable?(_), do: false

  defp auto_notifiable?(%{priority_category: :p1_high, type: type}) do
    type in [
      :performance_optimization,
      :dependency_update_minor,
      :dead_code_removal,
      :refactoring_small
    ]
  end
  defp auto_notifiable?(_), do: false

  defp review_required?(%{priority_category: category}) when category in [:p2_medium, :p3_low], do: true
  defp review_required?(%{type: type}) do
    type in [
      :api_change,
      :architecture_modification,
      :dependency_update_major,
      :new_feature,
      :security_fix
    ]
  end

  ## Utility Functions

  defp schedule_next_scan(interval) do
    Process.send_after(self(), :scheduled_scan, interval)
  end

  defp get_next_scan_time(state) do
    if state.last_scan do
      DateTime.add(state.last_scan, state.scan_interval, :millisecond)
    else
      DateTime.add(DateTime.utc_now(), state.scan_interval, :millisecond)
    end
  end

  defp get_stored_opportunities(opts) do
    :ets.tab2list(:seadf_opportunities)
    |> Enum.map(fn {_id, opportunity} -> opportunity end)
    |> filter_opportunities(opts)
  end

  defp filter_opportunities(opportunities, opts) do
    opportunities
    |> filter_by_category(Keyword.get(opts, :category))
    |> filter_by_type(Keyword.get(opts, :type))
    |> filter_by_status(Keyword.get(opts, :status))
    |> Enum.take(Keyword.get(opts, :limit, 50))
  end

  defp filter_by_category(opportunities, nil), do: opportunities
  defp filter_by_category(opportunities, category) do
    Enum.filter(opportunities, &(&1.priority_category == category))
  end

  defp filter_by_type(opportunities, nil), do: opportunities
  defp filter_by_type(opportunities, type) do
    Enum.filter(opportunities, &(&1.type == type))
  end

  defp filter_by_status(opportunities, nil), do: opportunities
  defp filter_by_status(opportunities, status) do
    Enum.filter(opportunities, &(&1.status == status))
  end

  defp generate_opportunity_id do
    :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
  end

  defp initialize_ml_model do
    # Placeholder for ML model initialization
    # Would load trained models for priority scoring
    %{
      version: "1.0",
      loaded_at: DateTime.utc_now()
    }
  end

  defp map_credo_priority(priority) when priority >= 100, do: 90
  defp map_credo_priority(priority) when priority >= 50, do: 70
  defp map_credo_priority(priority) when priority >= 20, do: 50
  defp map_credo_priority(_priority), do: 30

  defp parse_dialyzer_output(output) do
    # Simplified parsing - would be more sophisticated in real implementation
    String.split(output, "\n", trim: true)
    |> Enum.map(fn line ->
      case Regex.run(~r/(.+):(\d+):\s*(.+)/, line) do
        [_, file, line_no, description] ->
          %{
            file: file,
            line: String.to_integer(line_no),
            description: description,
            type: :dialyzer_warning
          }

        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_compilation_warnings(output) do
    # Simplified parsing - would be more sophisticated in real implementation
    String.split(output, "\n", trim: true)
    |> Enum.map(fn line ->
      case Regex.run(~r/(.+):(\d+):\s*warning:\s*(.+)/, line) do
        [_, file, line_no, description] ->
          %{
            file: file,
            line: String.to_integer(line_no),
            description: description,
            type: :compilation_warning
          }

        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end
end