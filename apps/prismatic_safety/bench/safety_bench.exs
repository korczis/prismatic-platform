# Prismatic Safety Comprehensive Benchmark Suite
#
# 3NL (Three-Nested-Loops) Approach:
# - L1 (Logic): Logical validation of safety constraint enforcement
# - L2 (Neural): Pattern recognition for threat detection optimization
# - L3 (Linguistic): Human-readable safety status reporting
#
# Run with: mix run apps/prismatic_safety/bench/safety_bench.exs

# =============================================================================
# Helper Modules for Self-Contained Benchmarks
# =============================================================================

defmodule SafetyBench.Helpers do
  @moduledoc """
  Helper functions for safety benchmarks.
  """

  @doc "Generate random quality score"
  def random_quality_score do
    Enum.random(0..100)
  end

  @doc "Generate random violation"
  def random_violation do
    types = [:dialyzer, :credo, :compilation, :memory_safety, :timing_patterns, :typespec]
    severities = [:low, :medium, :high, :critical]

    %{
      type: Enum.random(types),
      severity: Enum.random(severities),
      file: "lib/#{Enum.random(~w(module handler worker service))}.ex",
      line: :rand.uniform(500),
      message: "Violation message #{:rand.uniform(1000)}",
      detected_at: DateTime.utc_now()
    }
  end

  @doc "Generate random threat"
  def random_threat do
    categories = [:evolution_safety, :weaponization, :normalization_effect, :agent_behavior, :communication_breach]
    severities = [:low, :medium, :high, :critical]

    %{
      id: Ecto.UUID.generate(),
      description: "Threat description #{:rand.uniform(1000)}",
      category: Enum.random(categories),
      severity: Enum.random(severities),
      detected_at: DateTime.utc_now(),
      status: :active
    }
  end

  @doc "Generate random action for validation"
  def random_action do
    actions = [
      "deploy_agent",
      "modify_genetics",
      "evolution_step",
      "external_api_call",
      "database_migration",
      "config_change"
    ]

    %{
      type: Enum.random(actions),
      target: "target_#{:rand.uniform(100)}",
      parameters: %{
        scope: Enum.random(~w(local global)),
        mode: Enum.random(~w(safe unsafe monitored)),
        priority: :rand.uniform(10)
      }
    }
  end

  @doc "Generate quality domain health map"
  def random_domain_health do
    domains = [:dialyzer, :credo, :compilation, :datetime_precision, :guard_functions,
               :impl_coverage, :memory_safety, :performance, :regression_prevention,
               :timing_patterns, :todo_management, :typespec_coverage, :unsafe_map_access]

    Enum.map(domains, fn domain ->
      {domain, %{
        violations: :rand.uniform(10) - 1,
        status: Enum.random([:healthy, :warning, :critical]),
        last_check: DateTime.utc_now()
      }}
    end)
    |> Map.new()
  end
end

defmodule SafetyBench.MockQualityGuardian do
  @moduledoc """
  Mock Quality Floor Guardian for benchmark isolation.
  """

  use GenServer

  defstruct [
    :quality_score,
    :enforcement_level,
    :last_check,
    :check_count,
    :violation_trend,
    :quality_ceiling,
    :regression_risk_score,
    :domain_health_map,
    :emergency_blocks_active,
    :predictive_alerts
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    {:ok, %__MODULE__{
      quality_score: 100,
      enforcement_level: :optimal,
      last_check: DateTime.utc_now(),
      check_count: 0,
      violation_trend: [],
      quality_ceiling: 163,
      regression_risk_score: 0.0,
      domain_health_map: SafetyBench.Helpers.random_domain_health(),
      emergency_blocks_active: false,
      predictive_alerts: []
    }}
  end

  def check_quality_now do
    GenServer.cast(__MODULE__, :check_quality)
  end

  def get_status do
    GenServer.call(__MODULE__, :get_status, 5_000)
  end

  def get_dashboard_metrics do
    GenServer.call(__MODULE__, :get_dashboard_metrics, 5_000)
  end

  def analyze_trend do
    GenServer.call(__MODULE__, :analyze_trend, 5_000)
  end

  def get_domain_health do
    GenServer.call(__MODULE__, :get_domain_health, 5_000)
  end

  def emergency_block(reason) do
    GenServer.call(__MODULE__, {:emergency_block, reason}, 5_000)
  end

  def set_quality_ceiling(ceiling) do
    GenServer.call(__MODULE__, {:set_quality_ceiling, ceiling}, 5_000)
  end

  def handle_cast(:check_quality, state) do
    new_state = %{state |
      quality_score: SafetyBench.Helpers.random_quality_score(),
      last_check: DateTime.utc_now(),
      check_count: state.check_count + 1
    }
    {:noreply, new_state}
  end

  def handle_call(:get_status, _from, state) do
    status = %{
      score: state.quality_score,
      level: state.enforcement_level,
      last_check: state.last_check,
      check_count: state.check_count,
      emergency_active: state.emergency_blocks_active
    }
    {:reply, status, state}
  end

  def handle_call(:get_dashboard_metrics, _from, state) do
    metrics = %{
      quality_score: state.quality_score,
      enforcement_level: state.enforcement_level,
      violation_trend: state.violation_trend,
      quality_ceiling: state.quality_ceiling,
      regression_risk_score: state.regression_risk_score,
      domain_health: state.domain_health_map,
      trend_direction: :stable,
      predictive_alerts: state.predictive_alerts,
      ceiling_margin: max(0, state.quality_ceiling - length(state.violation_trend)),
      health_status: :healthy
    }
    {:reply, metrics, state}
  end

  def handle_call(:analyze_trend, _from, state) do
    trend_analysis = %{
      trend_direction: :stable,
      regression_risk_score: state.regression_risk_score,
      violation_history: Enum.take(state.violation_trend, 10),
      predictive_alerts: state.predictive_alerts,
      recommendation: "OPTIMAL: Quality metrics within acceptable range"
    }
    {:reply, {:ok, trend_analysis}, state}
  end

  def handle_call(:get_domain_health, _from, state) do
    {:reply, state.domain_health_map, state}
  end

  def handle_call({:emergency_block, _reason}, _from, state) do
    {:reply, :ok, %{state | emergency_blocks_active: true}}
  end

  def handle_call({:set_quality_ceiling, ceiling}, _from, state) do
    {:reply, :ok, %{state | quality_ceiling: ceiling}}
  end
end

defmodule SafetyBench.MockNMNDCoordinator do
  @moduledoc """
  Mock NMND Coordinator for benchmark isolation.
  """

  use GenServer

  defstruct [
    :start_time,
    :active_threats,
    :system_status,
    :emergency_state,
    :validation_cache,
    :performance_metrics
  ]

  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(_opts) do
    {:ok, %__MODULE__{
      start_time: DateTime.utc_now(),
      active_threats: [],
      system_status: %{},
      emergency_state: false,
      validation_cache: %{},
      performance_metrics: %{
        safety_checks_performed: 0,
        threats_detected: 0,
        validation_requests: 0,
        cache_hits: 0,
        cache_misses: 0
      }
    }}
  end

  def get_safety_status do
    GenServer.call(__MODULE__, :get_safety_status, 5_000)
  end

  def comprehensive_safety_check do
    GenServer.call(__MODULE__, :comprehensive_safety_check, 30_000)
  end

  def validate_action(action) do
    GenServer.call(__MODULE__, {:validate_action, action}, 5_000)
  end

  def register_threat(threat, severity \\ :medium) do
    GenServer.cast(__MODULE__, {:register_threat, threat, severity})
  end

  def get_active_threats do
    GenServer.call(__MODULE__, :get_active_threats, 5_000)
  end

  def emergency_shutdown(reason) do
    GenServer.call(__MODULE__, {:emergency_shutdown, reason}, 5_000)
  end

  def handle_call(:get_safety_status, _from, state) do
    status = %{
      coordinator: %{
        started_at: state.start_time,
        uptime: DateTime.diff(DateTime.utc_now(), state.start_time),
        emergency_state: state.emergency_state,
        active_threat_count: length(state.active_threats)
      },
      overall_safety_level: determine_safety_level(state),
      metrics: state.performance_metrics
    }
    {:reply, status, state}
  end

  def handle_call(:comprehensive_safety_check, _from, state) do
    # Simulate safety check work
    result = %{
      result: :validation_passed,
      details: %{
        subsystem_validations: %{},
        threat_analysis: %{total_threats: length(state.active_threats)},
        integration_checks: %{status: :healthy}
      },
      validation_time_ms: :rand.uniform(100),
      timestamp: DateTime.utc_now()
    }
    {:reply, result, %{state | performance_metrics: update_metrics(state.performance_metrics)}}
  end

  def handle_call({:validate_action, action}, _from, state) do
    cache_key = :crypto.hash(:sha256, :erlang.term_to_binary(action))

    case Map.get(state.validation_cache, cache_key) do
      nil ->
        result = %{overall_result: :allowed, validated_at: DateTime.utc_now()}
        updated_cache = Map.put(state.validation_cache, cache_key, {result, DateTime.utc_now()})
        metrics = %{state.performance_metrics | cache_misses: state.performance_metrics.cache_misses + 1}
        {:reply, result, %{state | validation_cache: updated_cache, performance_metrics: metrics}}

      {cached_result, _} ->
        metrics = %{state.performance_metrics | cache_hits: state.performance_metrics.cache_hits + 1}
        {:reply, cached_result, %{state | performance_metrics: metrics}}
    end
  end

  def handle_call(:get_active_threats, _from, state) do
    {:reply, state.active_threats, state}
  end

  def handle_call({:emergency_shutdown, _reason}, _from, state) do
    result = %{status: :shutdown_complete, timestamp: DateTime.utc_now()}
    {:reply, result, %{state | emergency_state: true}}
  end

  def handle_cast({:register_threat, description, severity}, state) do
    threat = %{
      id: Ecto.UUID.generate(),
      description: description,
      severity: severity,
      detected_at: DateTime.utc_now(),
      status: :active
    }
    metrics = %{state.performance_metrics | threats_detected: state.performance_metrics.threats_detected + 1}
    {:noreply, %{state | active_threats: [threat | state.active_threats], performance_metrics: metrics}}
  end

  defp determine_safety_level(state) do
    cond do
      state.emergency_state -> :critical
      length(state.active_threats) > 5 -> :warning
      true -> :safe
    end
  end

  defp update_metrics(metrics) do
    %{metrics | safety_checks_performed: metrics.safety_checks_performed + 1}
  end
end

defmodule SafetyBench.ViolationDetector do
  @moduledoc """
  Mock violation detector for benchmarking.
  """

  @patterns [
    %{pattern: ~r/length\(\w+\)\s*>\s*0/, type: :empty_check, severity: :medium},
    %{pattern: ~r/Process\.sleep/, type: :timing_pattern, severity: :high},
    %{pattern: ~r/Map\.get\(\w+,\s*:\w+\)/, type: :unsafe_map_access, severity: :low},
    %{pattern: ~r/DateTime\.utc_now\(\)/, type: :datetime_precision, severity: :low},
    %{pattern: ~r/Enum\.count\(\w+\)\s*==\s*0/, type: :empty_check, severity: :medium}
  ]

  def detect_violations(code) when is_binary(code) do
    @patterns
    |> Enum.filter(fn %{pattern: pattern} ->
      Regex.match?(pattern, code)
    end)
    |> Enum.map(fn %{type: type, severity: severity} ->
      %{
        type: type,
        severity: severity,
        line: :rand.uniform(100),
        detected_at: DateTime.utc_now()
      }
    end)
  end

  def scan_file(file_path) do
    # Simulate file scanning
    Process.sleep(1)  # Simulate I/O
    Enum.map(1..:rand.uniform(5), fn _ ->
      SafetyBench.Helpers.random_violation()
    end)
  end

  def batch_scan(file_paths) do
    Enum.flat_map(file_paths, &scan_file/1)
  end
end

defmodule SafetyBench.ThreatAnalyzer do
  @moduledoc """
  Mock threat analyzer for benchmarking.
  """

  def analyze_threat_landscape(threats) do
    %{
      total_threats: length(threats),
      by_severity: group_by_severity(threats),
      by_category: group_by_category(threats),
      oldest_threat: find_oldest(threats),
      trend: analyze_trend(threats)
    }
  end

  def calculate_risk_score(threats) do
    severity_weights = %{low: 1, medium: 3, high: 7, critical: 15}

    total_weight = Enum.reduce(threats, 0, fn threat, acc ->
      acc + Map.get(severity_weights, threat.severity, 1)
    end)

    min(total_weight / 100.0, 1.0)
  end

  def classify_threat(description) do
    keywords = %{
      evolution_safety: ["evolution", "genetic", "mutation"],
      weaponization: ["weapon", "attack", "exploit"],
      normalization_effect: ["normalization", "desensitization"],
      agent_behavior: ["agent", "behavior", "action"],
      communication_breach: ["communication", "channel", "breach"]
    }

    description_lower = String.downcase(description)

    Enum.find(keywords, fn {_category, words} ->
      Enum.any?(words, &String.contains?(description_lower, &1))
    end)
    |> case do
      {category, _} -> category
      nil -> :general_safety
    end
  end

  defp group_by_severity(threats) do
    Enum.group_by(threats, & &1.severity)
    |> Enum.map(fn {k, v} -> {k, length(v)} end)
    |> Map.new()
  end

  defp group_by_category(threats) do
    Enum.group_by(threats, & &1[:category])
    |> Enum.map(fn {k, v} -> {k, length(v)} end)
    |> Map.new()
  end

  defp find_oldest([]), do: nil
  defp find_oldest(threats) do
    Enum.min_by(threats, & &1.detected_at, DateTime)
  end

  defp analyze_trend(threats) do
    if length(threats) > 5, do: :increasing, else: :stable
  end
end

# =============================================================================
# Setup
# =============================================================================

alias SafetyBench.{Helpers, MockNMNDCoordinator, MockQualityGuardian, ThreatAnalyzer, ViolationDetector}

# Start required processes
{:ok, _pid1} = MockQualityGuardian.start_link()
{:ok, _pid2} = MockNMNDCoordinator.start_link()

# Pre-generate test data
small_violation_set = Enum.map(1..10, fn _ -> Helpers.random_violation() end)
medium_violation_set = Enum.map(1..100, fn _ -> Helpers.random_violation() end)
large_violation_set = Enum.map(1..1000, fn _ -> Helpers.random_violation() end)

small_threat_set = Enum.map(1..5, fn _ -> Helpers.random_threat() end)
medium_threat_set = Enum.map(1..50, fn _ -> Helpers.random_threat() end)
large_threat_set = Enum.map(1..500, fn _ -> Helpers.random_threat() end)

sample_actions = Enum.map(1..100, fn _ -> Helpers.random_action() end)

sample_code_clean = """
defmodule Sample do
  def hello do
    :world
  end
end
"""

sample_code_violations = """
defmodule Sample do
  def process(list) do
    if not Enum.empty?(list) do
      Process.sleep(100)
      Map.get(data, :key)
    end
  end
end
"""

file_paths = Enum.map(1..20, fn i -> "lib/module_#{i}.ex" end)

# =============================================================================
# Benchmark Suite 1: Quality Guard Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 1: Quality Guard Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/QualityGuardian.get_status/simple" => fn ->
      MockQualityGuardian.get_status()
    end,
    "prismatic_safety/QualityGuardian.check_quality_now/simple" => fn ->
      MockQualityGuardian.check_quality_now()
    end,
    "prismatic_safety/QualityGuardian.get_dashboard_metrics/simple" => fn ->
      MockQualityGuardian.get_dashboard_metrics()
    end,
    "prismatic_safety/QualityGuardian.analyze_trend/simple" => fn ->
      MockQualityGuardian.analyze_trend()
    end,
    "prismatic_safety/QualityGuardian.get_domain_health/simple" => fn ->
      MockQualityGuardian.get_domain_health()
    end,
    "prismatic_safety/QualityGuardian.set_quality_ceiling/simple" => fn ->
      MockQualityGuardian.set_quality_ceiling(:rand.uniform(200))
    end,
    "prismatic_safety/QualityGuardian.emergency_block/simple" => fn ->
      MockQualityGuardian.emergency_block("Benchmark emergency")
    end,
    "prismatic_safety/QualityGuardian.cycle/full_status_check" => fn ->
      MockQualityGuardian.check_quality_now()
      MockQualityGuardian.get_status()
      MockQualityGuardian.get_dashboard_metrics()
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 2: Enforcement Level Determination
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 2: Enforcement Level Determination")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/EnforcementLevel.determine/optimal" => fn ->
      score = 100
      cond do
        score >= 99 -> :optimal
        score >= 98 -> :warning
        score >= 95 -> :critical
        true -> :emergency
      end
    end,
    "prismatic_safety/EnforcementLevel.determine/warning" => fn ->
      score = 98
      cond do
        score >= 99 -> :optimal
        score >= 98 -> :warning
        score >= 95 -> :critical
        true -> :emergency
      end
    end,
    "prismatic_safety/EnforcementLevel.determine/critical" => fn ->
      score = 96
      cond do
        score >= 99 -> :optimal
        score >= 98 -> :warning
        score >= 95 -> :critical
        true -> :emergency
      end
    end,
    "prismatic_safety/EnforcementLevel.determine/emergency" => fn ->
      score = 90
      cond do
        score >= 99 -> :optimal
        score >= 98 -> :warning
        score >= 95 -> :critical
        true -> :emergency
      end
    end,
    "prismatic_safety/EnforcementLevel.batch/determination" => fn ->
      Enum.map(1..100, fn _ ->
        score = :rand.uniform(100)
        cond do
          score >= 99 -> :optimal
          score >= 98 -> :warning
          score >= 95 -> :critical
          true -> :emergency
        end
      end)
    end,
    "prismatic_safety/EnforcementLevel.determine/with_trend_analysis" => fn ->
      score = 97
      trend = Enum.random([:improving, :stable, :degrading])
      base_level = cond do
        score >= 99 -> :optimal
        score >= 98 -> :warning
        score >= 95 -> :critical
        true -> :emergency
      end
      # Adjust based on trend
      case {base_level, trend} do
        {:warning, :degrading} -> :critical
        {:optimal, :degrading} -> :warning
        _ -> base_level
      end
    end,
    "prismatic_safety/EnforcementLevel.determine/with_domain_health" => fn ->
      score = 98
      domain_health = Helpers.random_domain_health()
      critical_domains = Enum.count(domain_health, fn {_, v} -> v.status == :critical end)

      base_level = cond do
        score >= 99 -> :optimal
        score >= 98 -> :warning
        score >= 95 -> :critical
        true -> :emergency
      end

      if critical_domains > 0 and base_level in [:optimal, :warning] do
        :critical
      else
        base_level
      end
    end
  },
  warmup: 1,
  time: 3,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 3: Violation Detection Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 3: Violation Detection Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/ViolationDetector.detect/clean_code" => fn ->
      ViolationDetector.detect_violations(sample_code_clean)
    end,
    "prismatic_safety/ViolationDetector.detect/with_violations" => fn ->
      ViolationDetector.detect_violations(sample_code_violations)
    end,
    "prismatic_safety/Regex.match/single_pattern" => fn ->
      Regex.match?(~r/length\(\w+\)\s*>\s*0/, sample_code_violations)
    end,
    "prismatic_safety/Regex.match/multiple_patterns" => fn ->
      patterns = [
        ~r/length\(\w+\)\s*>\s*0/,
        ~r/Process\.sleep/,
        ~r/Map\.get\(\w+,\s*:\w+\)/,
        ~r/DateTime\.utc_now\(\)/
      ]
      Enum.filter(patterns, &Regex.match?(&1, sample_code_violations))
    end,
    "prismatic_safety/Violation.classify/severity" => fn ->
      violation = Helpers.random_violation()
      case violation.severity do
        :critical -> 10
        :high -> 5
        :medium -> 2
        :low -> 1
      end
    end,
    "prismatic_safety/Violation.group/by_type" => fn ->
      Enum.group_by(medium_violation_set, & &1.type)
    end,
    "prismatic_safety/Violation.sort/by_severity" => fn ->
      severity_order = %{critical: 0, high: 1, medium: 2, low: 3}
      Enum.sort_by(medium_violation_set, fn v ->
        Map.get(severity_order, v.severity, 4)
      end)
    end,
    "prismatic_safety/Violation.deduplicate/by_key" => fn ->
      medium_violation_set
      |> Enum.uniq_by(fn v -> {v.type, v.file, v.line} end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 4: NMND Coordinator Operations
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 4: NMND Coordinator Operations")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/NMNDCoordinator.get_safety_status/simple" => fn ->
      MockNMNDCoordinator.get_safety_status()
    end,
    "prismatic_safety/NMNDCoordinator.comprehensive_safety_check/simple" => fn ->
      MockNMNDCoordinator.comprehensive_safety_check()
    end,
    "prismatic_safety/NMNDCoordinator.validate_action/simple" => fn ->
      MockNMNDCoordinator.validate_action(Helpers.random_action())
    end,
    "prismatic_safety/NMNDCoordinator.validate_action/cached" => fn ->
      # Use same action to hit cache
      action = %{type: "cached_action", target: "target_1"}
      MockNMNDCoordinator.validate_action(action)
    end,
    "prismatic_safety/NMNDCoordinator.register_threat/simple" => fn ->
      MockNMNDCoordinator.register_threat("Benchmark threat #{:rand.uniform(1000)}", :medium)
    end,
    "prismatic_safety/NMNDCoordinator.get_active_threats/simple" => fn ->
      MockNMNDCoordinator.get_active_threats()
    end,
    "prismatic_safety/NMNDCoordinator.validate_action/batch" => fn ->
      Enum.each(Enum.take(sample_actions, 10), fn action ->
        MockNMNDCoordinator.validate_action(action)
      end)
    end,
    "prismatic_safety/NMNDCoordinator.cycle/full_coordination" => fn ->
      MockNMNDCoordinator.get_safety_status()
      MockNMNDCoordinator.validate_action(Helpers.random_action())
      MockNMNDCoordinator.get_active_threats()
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 5: Threat Analysis Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 5: Threat Analysis Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/ThreatAnalyzer.analyze_landscape/small" => fn ->
      ThreatAnalyzer.analyze_threat_landscape(small_threat_set)
    end,
    "prismatic_safety/ThreatAnalyzer.analyze_landscape/medium" => fn ->
      ThreatAnalyzer.analyze_threat_landscape(medium_threat_set)
    end,
    "prismatic_safety/ThreatAnalyzer.analyze_landscape/large" => fn ->
      ThreatAnalyzer.analyze_threat_landscape(large_threat_set)
    end,
    "prismatic_safety/ThreatAnalyzer.calculate_risk_score/small" => fn ->
      ThreatAnalyzer.calculate_risk_score(small_threat_set)
    end,
    "prismatic_safety/ThreatAnalyzer.calculate_risk_score/large" => fn ->
      ThreatAnalyzer.calculate_risk_score(large_threat_set)
    end,
    "prismatic_safety/ThreatAnalyzer.classify_threat/simple" => fn ->
      ThreatAnalyzer.classify_threat("Evolution genetic mutation detected")
    end,
    "prismatic_safety/ThreatAnalyzer.classify_threat/batch" => fn ->
      descriptions = [
        "Evolution genetic mutation detected",
        "Weaponization attempt blocked",
        "Agent behavior anomaly",
        "Communication channel breach",
        "General safety violation"
      ]
      Enum.map(descriptions, &ThreatAnalyzer.classify_threat/1)
    end,
    "prismatic_safety/ThreatAnalyzer.sort/by_priority" => fn ->
      severity_order = %{critical: 0, high: 1, medium: 2, low: 3}
      Enum.sort_by(medium_threat_set, fn t ->
        Map.get(severity_order, t.severity, 4)
      end)
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 6: Quality Trend Analysis
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 6: Quality Trend Analysis")
IO.puts(String.duplicate("=", 80))

# Pre-generate trend data
trend_data_short = Enum.map(1..10, fn _ -> :rand.uniform(20) end)
trend_data_medium = Enum.map(1..50, fn _ -> :rand.uniform(20) end)
trend_data_long = Enum.map(1..200, fn _ -> :rand.uniform(20) end)

Benchee.run(
  %{
    "prismatic_safety/TrendAnalysis.compute_trajectory/short" => fn ->
      recent = Enum.take(trend_data_short, 5)
      older = Enum.drop(trend_data_short, 5) |> Enum.take(5)

      if not Enum.empty?(older) do
        recent_avg = Enum.sum(recent) / length(recent)
        older_avg = Enum.sum(older) / length(older)

        cond do
          recent_avg < older_avg - 5 -> :improving
          recent_avg > older_avg + 5 -> :degrading
          true -> :stable
        end
      else
        :unknown
      end
    end,
    "prismatic_safety/TrendAnalysis.compute_trajectory/long" => fn ->
      recent = Enum.take(trend_data_long, 5)
      older = Enum.drop(trend_data_long, 5) |> Enum.take(5)

      recent_avg = Enum.sum(recent) / length(recent)
      older_avg = Enum.sum(older) / length(older)

      cond do
        recent_avg < older_avg - 5 -> :improving
        recent_avg > older_avg + 5 -> :degrading
        true -> :stable
      end
    end,
    "prismatic_safety/TrendAnalysis.calculate_regression_risk/simple" => fn ->
      trend = trend_data_medium
      ceiling = 163

      recent = Enum.take(trend, 5)
      recent_max = Enum.max(recent)
      recent_avg = Enum.sum(recent) / length(recent)

      ceiling_proximity = min(1.0, recent_avg / max(ceiling, 1))
      max_impact = min(1.0, recent_max / max(ceiling, 1))

      Float.round(ceiling_proximity * 0.5 + max_impact * 0.5, 3)
    end,
    "prismatic_safety/TrendAnalysis.moving_average/calculation" => fn ->
      window_size = 5
      trend_data_medium
      |> Enum.chunk_every(window_size, 1, :discard)
      |> Enum.map(fn window ->
        Enum.sum(window) / window_size
      end)
    end,
    "prismatic_safety/TrendAnalysis.detect_direction/simple" => fn ->
      trend = trend_data_medium
      [recent, mid, older | _] = Enum.take(trend, 3) ++ [0, 0, 0]

      cond do
        recent > older + 10 and recent > mid -> :critical
        recent > older + 3 -> :degrading
        recent < older - 3 -> :improving
        true -> :stable
      end
    end,
    "prismatic_safety/TrendAnalysis.generate_alerts/predictive" => fn ->
      violation_count = 50
      ceiling = 163
      direction = :degrading
      risk_score = 0.75

      alerts = []

      alerts = if violation_count > ceiling do
        [%{type: :ceiling_breach, severity: :critical} | alerts]
      else
        alerts
      end

      alerts = if risk_score > 0.7 do
        [%{type: :high_regression_risk, severity: :high} | alerts]
      else
        alerts
      end

      if direction in [:degrading, :critical] do
        [%{type: :quality_degrading, severity: :medium} | alerts]
      else
        alerts
      end
    end,
    "prismatic_safety/TrendAnalysis.statistics/simple" => fn ->
      trend = trend_data_medium
      %{
        min: Enum.min(trend),
        max: Enum.max(trend),
        avg: Enum.sum(trend) / length(trend),
        count: length(trend)
      }
    end
  },
  warmup: 1,
  time: 3,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 7: Action Validation Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 7: Action Validation Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/ActionValidator.validate/safe_action" => fn ->
      action = %{type: "read_config", scope: :local}
      rules = [
        fn a -> a.type in ["read_config", "get_status"] end,
        fn a -> a.scope == :local end
      ]
      Enum.all?(rules, fn rule -> rule.(action) end)
    end,
    "prismatic_safety/ActionValidator.validate/unsafe_action" => fn ->
      action = %{type: "deploy_agent", scope: :global}
      dangerous_types = ["deploy_agent", "modify_genetics", "external_api_call"]
      not (action.type in dangerous_types) or action.scope == :local
    end,
    "prismatic_safety/ActionValidator.cache_key/generation" => fn ->
      action = Helpers.random_action()
      :crypto.hash(:sha256, :erlang.term_to_binary(action))
    end,
    "prismatic_safety/ActionValidator.validate/with_rules" => fn ->
      action = Helpers.random_action()
      rules = %{
        max_priority: 5,
        allowed_modes: [:safe, :monitored],
        required_scope: :local
      }

      action.parameters.priority <= rules.max_priority and
        action.parameters.mode in rules.allowed_modes
    end,
    "prismatic_safety/ActionValidator.batch/sequential" => fn ->
      Enum.map(sample_actions, fn action ->
        %{action: action, valid: action.parameters.mode == :safe}
      end)
    end,
    "prismatic_safety/ActionValidator.batch/parallel" => fn ->
      sample_actions
      |> Task.async_stream(fn action ->
        %{action: action, valid: action.parameters.mode == :safe}
      end, max_concurrency: 4)
      |> Enum.to_list()
    end,
    "prismatic_safety/ActionValidator.validate/complex_chain" => fn ->
      action = Helpers.random_action()

      # Chain of validations
      with {:ok, action} <- validate_type(action),
           {:ok, action} <- validate_scope(action),
           {:ok, action} <- validate_mode(action) do
        {:ok, action}
      end
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

defp validate_type(action) do
  if action.type in ["deploy_agent", "modify_genetics", "evolution_step", "external_api_call", "database_migration", "config_change"] do
    {:ok, action}
  else
    {:error, :invalid_type}
  end
end

defp validate_scope(action) do
  if action.parameters.scope in [:local, :global] do
    {:ok, action}
  else
    {:error, :invalid_scope}
  end
end

defp validate_mode(action) do
  if action.parameters.mode in [:safe, :unsafe, :monitored] do
    {:ok, action}
  else
    {:error, :invalid_mode}
  end
end

# =============================================================================
# Benchmark Suite 8: Domain Health Analysis
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 8: Domain Health Analysis")
IO.puts(String.duplicate("=", 80))

domain_health = Helpers.random_domain_health()

Benchee.run(
  %{
    "prismatic_safety/DomainHealth.get/all" => fn ->
      domain_health
    end,
    "prismatic_safety/DomainHealth.filter/healthy" => fn ->
      Enum.filter(domain_health, fn {_, v} -> v.status == :healthy end)
    end,
    "prismatic_safety/DomainHealth.filter/critical" => fn ->
      Enum.filter(domain_health, fn {_, v} -> v.status == :critical end)
    end,
    "prismatic_safety/DomainHealth.count/violations_by_domain" => fn ->
      Enum.map(domain_health, fn {k, v} -> {k, v.violations} end)
      |> Map.new()
    end,
    "prismatic_safety/DomainHealth.count/total_violations" => fn ->
      Enum.reduce(domain_health, 0, fn {_, v}, acc -> acc + v.violations end)
    end,
    "prismatic_safety/DomainHealth.sort/by_priority" => fn ->
      status_order = %{critical: 0, warning: 1, healthy: 2}
      Enum.sort_by(domain_health, fn {_, v} ->
        Map.get(status_order, v.status, 3)
      end)
    end,
    "prismatic_safety/DomainHealth.compute/overall" => fn ->
      critical_count = Enum.count(domain_health, fn {_, v} -> v.status == :critical end)
      warning_count = Enum.count(domain_health, fn {_, v} -> v.status == :warning end)

      cond do
        critical_count > 0 -> :critical
        warning_count > 2 -> :warning
        warning_count > 0 -> :degraded
        true -> :healthy
      end
    end,
    "prismatic_safety/DomainHealth.generate/report" => fn ->
      %{
        total_domains: map_size(domain_health),
        healthy: Enum.count(domain_health, fn {_, v} -> v.status == :healthy end),
        warning: Enum.count(domain_health, fn {_, v} -> v.status == :warning end),
        critical: Enum.count(domain_health, fn {_, v} -> v.status == :critical end),
        total_violations: Enum.reduce(domain_health, 0, fn {_, v}, acc -> acc + v.violations end),
        last_updated: DateTime.utc_now()
      }
    end
  },
  warmup: 1,
  time: 3,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 9: Emergency Response Performance
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 9: Emergency Response Performance")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/EmergencyResponse.trigger/block" => fn ->
      MockQualityGuardian.emergency_block("Benchmark emergency block")
    end,
    "prismatic_safety/EmergencyResponse.trigger/shutdown" => fn ->
      MockNMNDCoordinator.emergency_shutdown("Benchmark emergency shutdown")
    end,
    "prismatic_safety/EmergencyResponse.classify/emergency" => fn ->
      reason = "Critical weaponization threat detected"
      critical_keywords = ["critical", "emergency", "weaponization", "breach", "attack"]

      reason_lower = String.downcase(reason)
      severity = if Enum.any?(critical_keywords, &String.contains?(reason_lower, &1)) do
        :critical
      else
        :medium
      end

      %{severity: severity, requires_human_review: severity == :critical}
    end,
    "prismatic_safety/EmergencyResponse.generate/incident_id" => fn ->
      timestamp = DateTime.utc_now() |> DateTime.to_unix()
      random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
      "NMND-#{timestamp}-#{random}"
    end,
    "prismatic_safety/EmergencyResponse.capture/system_state_snapshot" => fn ->
      %{
        timestamp: DateTime.utc_now(),
        active_threats: length(medium_threat_set),
        violation_count: length(medium_violation_set),
        quality_score: Helpers.random_quality_score(),
        emergency_state: false
      }
    end,
    "prismatic_safety/EmergencyResponse.generate/notification" => fn ->
      # Simulate notification without actual side effects
      notification = %{
        type: :emergency,
        reason: "Critical threat detected",
        timestamp: DateTime.utc_now(),
        priority: :highest
      }
      Jason.encode!(notification)
    end,
    "prismatic_safety/EmergencyResponse.cycle/full_response" => fn ->
      # Simulate full emergency response
      incident_id = "NMND-#{System.system_time(:second)}-#{:rand.uniform(10000)}"

      classification = %{severity: :critical, requires_human_review: true}

      snapshot = %{
        timestamp: DateTime.utc_now(),
        incident_id: incident_id,
        classification: classification
      }

      _encoded = Jason.encode!(snapshot)
      :ok
    end
  },
  warmup: 1,
  time: 3,
  memory_time: 1,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Benchmark Suite 10: Concurrent Safety Operations
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Suite 10: Concurrent Safety Operations")
IO.puts(String.duplicate("=", 80))

Benchee.run(
  %{
    "prismatic_safety/Concurrent.quality_checks/2_procs" => fn ->
      Task.async_stream(1..2, fn _ ->
        Enum.each(1..25, fn _ ->
          MockQualityGuardian.get_status()
        end)
      end, max_concurrency: 2)
      |> Stream.run()
    end,
    "prismatic_safety/Concurrent.quality_checks/4_procs" => fn ->
      Task.async_stream(1..4, fn _ ->
        Enum.each(1..12, fn _ ->
          MockQualityGuardian.get_status()
        end)
      end, max_concurrency: 4)
      |> Stream.run()
    end,
    "prismatic_safety/Concurrent.action_validation/parallel" => fn ->
      Task.async_stream(sample_actions, fn action ->
        MockNMNDCoordinator.validate_action(action)
      end, max_concurrency: 8)
      |> Enum.to_list()
    end,
    "prismatic_safety/Concurrent.threat_registration/parallel" => fn ->
      threats = Enum.map(1..20, fn i -> "Threat #{i}" end)
      Task.async_stream(threats, fn threat ->
        MockNMNDCoordinator.register_threat(threat, :medium)
      end, max_concurrency: 4)
      |> Stream.run()
    end,
    "prismatic_safety/Concurrent.operations/mixed" => fn ->
      Task.async_stream(1..4, fn i ->
        case rem(i, 3) do
          0 -> MockQualityGuardian.get_status()
          1 -> MockNMNDCoordinator.validate_action(Helpers.random_action())
          2 -> MockNMNDCoordinator.get_active_threats()
        end
      end, max_concurrency: 4)
      |> Enum.to_list()
    end,
    "prismatic_safety/Sequential.quality_checks/baseline_50" => fn ->
      Enum.each(1..50, fn _ ->
        MockQualityGuardian.get_status()
      end)
    end,
    "prismatic_safety/Concurrent.contention/simulation" => fn ->
      parent = self()

      # Simulate high contention scenario
      Enum.each(1..10, fn i ->
        spawn(fn ->
          MockQualityGuardian.get_status()
          MockNMNDCoordinator.validate_action(Helpers.random_action())
          send(parent, {:done, i})
        end)
      end)

      Enum.each(1..10, fn _ ->
        receive do
          {:done, _} -> :ok
        end
      end)
    end
  },
  warmup: 1,
  time: 5,
  memory_time: 2,
  formatters: [{Benchee.Formatters.Console, extended_statistics: true}]
)

# =============================================================================
# Cleanup
# =============================================================================

GenServer.stop(MockQualityGuardian)
GenServer.stop(MockNMNDCoordinator)

IO.puts("\n" <> String.duplicate("=", 80))
IO.puts("Safety Benchmark Suite Complete")
IO.puts(String.duplicate("=", 80))
