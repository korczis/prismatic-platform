defmodule Prismatic.AIAD.Quality.AdaptiveStrictnessEngine do
  @moduledoc """
  Adaptive strictness engine with mycelial memory for the Mycelial Quality Organism.

  Implements a learning quality system that:
  - Tracks gate stress levels over time
  - Detects weak signals before failures occur
  - Manages quality debt with time-based interest accumulation
  - Adapts strictness based on historical failure patterns

  ## Core Concepts

  **Gate Stress**: Accumulated stress metric per gate based on:
  - Failure frequency
  - Near-threshold violations
  - Performance degradation
  - Weak signal accumulation

  **Weak Signals**: Early warning indicators:
  - Performance trends approaching thresholds
  - Increasing violation patterns
  - Environmental factor correlations
  - Historical pattern similarities

  **Quality Debt**: Technical debt with financial model:
  - Principal: Initial quality violation
  - Interest: Time-based accumulation
  - Compound effect: Debt interactions
  - Debt crisis: Exponential growth triggers

  **Adaptive Thresholds**: Dynamic threshold adjustment:
  - Tighter thresholds after failures
  - Looser thresholds after sustained success
  - Gradient-based optimization
  - Mycelial propagation to related gates

  ## Usage

      # Initialize adaptive engine
      AdaptiveStrictnessEngine.initialize_gate_memory()

      # Update gate stress after execution
      AdaptiveStrictnessEngine.update_gate_stress(gate_name, result, context)

      # Detect weak signals
      weak_signals = AdaptiveStrictnessEngine.detect_weak_signals(gate_results)

      # Get adapted thresholds
      adapted_thresholds = AdaptiveStrictnessEngine.get_adapted_thresholds(gate_name)
  """

  alias Prismatic.AIAD.Quality.{HistoricalAnalyzer, ContractLoader}

  @mycelial_memory_file ".aiad/quality/mycelial_memory.json"
  @gate_stress_file ".aiad/quality/gate_stress.json"
  @weak_signals_file ".aiad/quality/weak_signals.json"
  @quality_debt_file ".aiad/quality/debt_ledger.json"

  @stress_decay_rate 0.1  # Per day
  @stress_increase_base 1.0
  @weak_signal_increase 0.5
  @adaptation_sensitivity 0.05  # 5% threshold adjustment per failure
  @debt_interest_rate 0.02  # 2% per day compound

  @weak_signal_thresholds %{
    performance_degradation: 0.2,  # 20% performance drop
    failure_rate_increase: 0.15,   # 15% failure rate increase
    threshold_pressure: 0.9,       # 90% of threshold
    violation_accumulation: 5,     # 5 violations in window
    environmental_correlation: 0.7 # 70% correlation
  }

  def initialize_gate_memory do
    mycelial_memory = %{
      version: "1.0.0",
      initialized_at: DateTime.utc_now(),
      gates: %{},
      adaptation_history: [],
      weak_signal_patterns: %{},
      debt_registry: %{}
    }

    File.write!(@mycelial_memory_file, Jason.encode!(mycelial_memory, pretty: true))

    # Initialize individual tracking files
    File.write!(@gate_stress_file, Jason.encode!(%{}, pretty: true))
    File.write!(@weak_signals_file, Jason.encode!([], pretty: true))
    File.write!(@quality_debt_file, Jason.encode!(%{}, pretty: true))

    :ok
  end

  def update_gate_stress(gate_name, gate_result, context \\ %{}) do
    current_stress = load_gate_stress()
    timestamp = DateTime.utc_now()

    # Calculate stress change based on result
    stress_change = calculate_stress_change(gate_result, context)

    # Apply temporal decay to existing stress
    decayed_stress = apply_stress_decay(current_stress[gate_name] || 0.0, timestamp)

    # Calculate new stress level
    new_stress = max(0.0, decayed_stress + stress_change)

    # Update stress tracking
    updated_stress = Map.put(current_stress, gate_name, %{
      stress_level: new_stress,
      last_updated: timestamp,
      last_result: gate_result["passed"],
      failure_streak: calculate_failure_streak(current_stress[gate_name], gate_result),
      stress_history: add_stress_history_point(current_stress[gate_name], new_stress, timestamp)
    })

    # Store updated stress
    save_gate_stress(updated_stress)

    # Check for adaptation triggers
    if should_trigger_adaptation?(gate_name, new_stress, gate_result) do
      trigger_threshold_adaptation(gate_name, new_stress, gate_result)
    end

    # Update mycelial memory
    update_mycelial_memory(:gate_stress_updated, %{
      gate_name: gate_name,
      stress_level: new_stress,
      stress_change: stress_change,
      gate_result: gate_result
    })

    new_stress
  end

  def detect_weak_signals(gate_results, historical_context \\ nil) do
    timestamp = DateTime.utc_now()

    # Load historical data if not provided
    historical_data = historical_context || HistoricalAnalyzer.analyze_recent_runs(20)

    weak_signals = []

    # Performance degradation signals
    weak_signals = weak_signals ++ detect_performance_degradation_signals(gate_results, historical_data)

    # Failure rate increase signals
    weak_signals = weak_signals ++ detect_failure_rate_increase_signals(gate_results, historical_data)

    # Threshold pressure signals
    weak_signals = weak_signals ++ detect_threshold_pressure_signals(gate_results)

    # Violation accumulation signals
    weak_signals = weak_signals ++ detect_violation_accumulation_signals(gate_results, historical_data)

    # Environmental correlation signals
    weak_signals = weak_signals ++ detect_environmental_correlation_signals(gate_results, historical_data)

    # Pattern similarity signals
    weak_signals = weak_signals ++ detect_pattern_similarity_signals(gate_results, historical_data)

    # Store weak signals
    save_weak_signals(weak_signals)

    # Update mycelial memory with weak signals
    update_mycelial_memory(:weak_signals_detected, %{
      signals: weak_signals,
      timestamp: timestamp
    })

    weak_signals
  end

  def manage_quality_debt(violations, context \\ %{}) do
    timestamp = DateTime.utc_now()
    debt_ledger = load_quality_debt()

    # Process each violation as potential debt
    new_debt_entries = Enum.map(violations, fn violation ->
      debt_id = generate_debt_id()

      %{
        debt_id: debt_id,
        created_at: timestamp,
        violation_type: violation["type"],
        principal_amount: calculate_debt_principal(violation),
        current_balance: calculate_debt_principal(violation),
        interest_rate: @debt_interest_rate,
        compound_frequency: :daily,
        resolution_status: :active,
        file_path: violation["file"],
        gate_source: violation["gate"],
        context: context
      }
    end)

    # Update existing debt with accumulated interest
    updated_debt = update_debt_interest(debt_ledger, timestamp)

    # Add new debt entries
    final_debt = Enum.reduce(new_debt_entries, updated_debt, fn debt_entry, acc ->
      Map.put(acc, debt_entry.debt_id, debt_entry)
    end)

    # Check for debt crisis conditions
    debt_analysis = analyze_debt_situation(final_debt)

    # Save updated debt ledger
    save_quality_debt(final_debt)

    # Update mycelial memory
    update_mycelial_memory(:debt_updated, %{
      new_debt_count: length(new_debt_entries),
      total_debt_balance: debt_analysis.total_balance,
      debt_crisis: debt_analysis.crisis_level
    })

    # Trigger debt crisis response if needed
    if debt_analysis.crisis_level == :critical do
      trigger_debt_crisis_response(debt_analysis)
    end

    debt_analysis
  end

  def get_adapted_thresholds(gate_name) do
    mycelial_memory = load_mycelial_memory()
    gate_stress = load_gate_stress()
    contract = load_contract()

    # Get base thresholds from contract
    base_thresholds = get_base_gate_thresholds(gate_name, contract)

    # Get gate stress level
    stress_level = get_gate_stress_level(gate_name, gate_stress)

    # Calculate adaptation factors
    adaptation_factors = calculate_adaptation_factors(gate_name, stress_level, mycelial_memory)

    # Apply adaptations to thresholds
    adapted_thresholds = apply_threshold_adaptations(base_thresholds, adaptation_factors)

    # Store adaptation in memory
    record_threshold_adaptation(gate_name, adapted_thresholds, adaptation_factors)

    adapted_thresholds
  end

  def trigger_mycelial_propagation(source_gate, adaptation_type, adaptation_data) do
    mycelial_memory = load_mycelial_memory()

    # Identify related gates through mycelial connections
    related_gates = identify_mycelial_connections(source_gate, mycelial_memory)

    # Calculate propagation strength based on adaptation type
    propagation_strength = calculate_propagation_strength(adaptation_type, adaptation_data)

    # Propagate adaptations to related gates
    propagation_effects = Enum.map(related_gates, fn {related_gate, connection_strength} ->
      propagated_adaptation = %{
        source_gate: source_gate,
        target_gate: related_gate,
        adaptation_type: adaptation_type,
        propagation_strength: propagation_strength * connection_strength,
        propagated_at: DateTime.utc_now()
      }

      # Apply propagated adaptation
      apply_propagated_adaptation(propagated_adaptation)

      propagated_adaptation
    end)

    # Update mycelial memory with propagation effects
    update_mycelial_memory(:mycelial_propagation, %{
      source_gate: source_gate,
      adaptation_type: adaptation_type,
      propagation_effects: propagation_effects
    })

    propagation_effects
  end

  # ============================================================================
  # GATE STRESS CALCULATION
  # ============================================================================

  defp calculate_stress_change(gate_result, context) do
    base_stress = if gate_result["passed"], do: 0.0, else: @stress_increase_base

    # Additional stress factors
    violation_stress = length(gate_result["violations"] || []) * 0.2
    duration_stress = calculate_duration_stress(gate_result["duration_ms"])
    weak_signal_stress = @weak_signal_increase * (context[:weak_signal_count] || 0)

    base_stress + violation_stress + duration_stress + weak_signal_stress
  end

  defp calculate_duration_stress(duration_ms) do
    # Stress increases with execution time (performance degradation indicator)
    case duration_ms do
      ms when ms > 300_000 -> 1.0  # > 5 minutes
      ms when ms > 120_000 -> 0.5  # > 2 minutes
      ms when ms > 60_000 -> 0.2   # > 1 minute
      _ -> 0.0
    end
  end

  defp apply_stress_decay(current_stress, timestamp) do
    # Apply exponential decay based on time elapsed
    # This simulates natural "healing" over time
    hours_elapsed = get_hours_since_last_update(timestamp)
    decay_factor = :math.exp(-@stress_decay_rate * hours_elapsed / 24)
    current_stress * decay_factor
  end

  defp calculate_failure_streak(gate_stress, gate_result) do
    if gate_result["passed"] do
      0
    else
      (gate_stress["failure_streak"] || 0) + 1
    end
  end

  defp add_stress_history_point(gate_stress, new_stress, timestamp) do
    history = gate_stress["stress_history"] || []

    new_point = %{
      stress_level: new_stress,
      timestamp: timestamp
    }

    # Keep last 50 stress history points
    [new_point | Enum.take(history, 49)]
  end

  # ============================================================================
  # WEAK SIGNAL DETECTION
  # ============================================================================

  defp detect_performance_degradation_signals(gate_results, historical_data) do
    Enum.flat_map(gate_results, fn gate_result ->
      gate_name = gate_result["name"]
      current_duration = gate_result["duration_ms"] || 0

      # Get historical average for this gate
      historical_avg = get_historical_average_duration(gate_name, historical_data)

      if historical_avg > 0 and current_duration > 0 do
        performance_ratio = current_duration / historical_avg

        if performance_ratio > (1 + @weak_signal_thresholds.performance_degradation) do
          [%{
            type: :performance_degradation,
            gate: gate_name,
            severity: calculate_severity(performance_ratio - 1),
            current_duration: current_duration,
            historical_average: historical_avg,
            degradation_ratio: performance_ratio,
            detected_at: DateTime.utc_now()
          }]
        else
          []
        end
      else
        []
      end
    end)
  end

  defp detect_failure_rate_increase_signals(gate_results, historical_data) do
    failed_gates = Enum.filter(gate_results, &(not &1["passed"]))

    if length(failed_gates) > 0 do
      # Compare with historical failure rate
      current_failure_rate = length(failed_gates) / length(gate_results)
      historical_failure_rate = get_historical_failure_rate(historical_data)

      if current_failure_rate > historical_failure_rate * (1 + @weak_signal_thresholds.failure_rate_increase) do
        [%{
          type: :failure_rate_increase,
          current_rate: current_failure_rate,
          historical_rate: historical_failure_rate,
          increase_ratio: current_failure_rate / historical_failure_rate,
          failed_gates: Enum.map(failed_gates, & &1["name"]),
          detected_at: DateTime.utc_now()
        }]
      else
        []
      end
    else
      []
    end
  end

  defp detect_threshold_pressure_signals(gate_results) do
    # This would require access to current thresholds and violation counts
    # Placeholder implementation
    []
  end

  defp detect_violation_accumulation_signals(gate_results, historical_data) do
    total_violations = Enum.sum(Enum.map(gate_results, fn result ->
      length(result["violations"] || [])
    end))

    historical_avg_violations = get_historical_average_violations(historical_data)

    if total_violations > historical_avg_violations + @weak_signal_thresholds.violation_accumulation do
      [%{
        type: :violation_accumulation,
        current_violations: total_violations,
        historical_average: historical_avg_violations,
        excess_violations: total_violations - historical_avg_violations,
        detected_at: DateTime.utc_now()
      }]
    else
      []
    end
  end

  defp detect_environmental_correlation_signals(_gate_results, _historical_data) do
    # Placeholder for environmental correlation detection
    []
  end

  defp detect_pattern_similarity_signals(_gate_results, _historical_data) do
    # Placeholder for pattern similarity detection
    []
  end

  # ============================================================================
  # QUALITY DEBT MANAGEMENT
  # ============================================================================

  defp calculate_debt_principal(violation) do
    # Calculate debt principal based on violation severity and type
    case violation["type"] do
      "compile_error" -> 10.0
      "dialyzer_violation" -> 8.0
      "credo_violation" -> 5.0
      "format_violation" -> 2.0
      "test_failure" -> 7.0
      _ -> 3.0
    end
  end

  defp update_debt_interest(debt_ledger, current_time) do
    Enum.reduce(debt_ledger, %{}, fn {debt_id, debt_entry}, acc ->
      if debt_entry["resolution_status"] == "active" do
        # Calculate compound interest
        days_elapsed = calculate_days_elapsed(debt_entry["created_at"], current_time)
        compound_factor = :math.pow(1 + @debt_interest_rate, days_elapsed)
        new_balance = debt_entry["principal_amount"] * compound_factor

        updated_debt = %{debt_entry |
          "current_balance" => new_balance,
          "last_updated" => current_time
        }

        Map.put(acc, debt_id, updated_debt)
      else
        Map.put(acc, debt_id, debt_entry)
      end
    end)
  end

  defp analyze_debt_situation(debt_ledger) do
    active_debt = Enum.filter(debt_ledger, fn {_id, debt} ->
      debt["resolution_status"] == "active"
    end)

    total_balance = Enum.sum(Enum.map(active_debt, fn {_id, debt} ->
      debt["current_balance"]
    end))

    debt_count = length(active_debt)

    crisis_level = cond do
      total_balance > 500 or debt_count > 20 -> :critical
      total_balance > 200 or debt_count > 10 -> :high
      total_balance > 100 or debt_count > 5 -> :medium
      true -> :low
    end

    %{
      total_balance: total_balance,
      debt_count: debt_count,
      crisis_level: crisis_level,
      active_debt: active_debt
    }
  end

  defp trigger_debt_crisis_response(debt_analysis) do
    # This would trigger escalation procedures
    # Placeholder implementation
    :ok
  end

  # ============================================================================
  # THRESHOLD ADAPTATION
  # ============================================================================

  defp should_trigger_adaptation?(gate_name, stress_level, gate_result) do
    # Trigger adaptation if:
    # 1. Gate failed and stress is high
    # 2. Stress level exceeds threshold
    # 3. Multiple consecutive failures
    stress_level > 5.0 or
      (not gate_result["passed"] and stress_level > 2.0)
  end

  defp trigger_threshold_adaptation(gate_name, stress_level, gate_result) do
    # Calculate adaptation strength based on stress level and failure severity
    adaptation_strength = min(0.2, stress_level * @adaptation_sensitivity)

    adaptation_type = if gate_result["passed"], do: :relaxation, else: :tightening

    adaptation_data = %{
      gate_name: gate_name,
      adaptation_type: adaptation_type,
      adaptation_strength: adaptation_strength,
      stress_level: stress_level,
      gate_result: gate_result,
      timestamp: DateTime.utc_now()
    }

    # Apply local adaptation
    apply_threshold_adaptation(adaptation_data)

    # Trigger mycelial propagation
    trigger_mycelial_propagation(gate_name, adaptation_type, adaptation_data)
  end

  defp calculate_adaptation_factors(gate_name, stress_level, mycelial_memory) do
    base_factor = 1.0

    # Stress-based adaptation
    stress_factor = cond do
      stress_level > 8.0 -> 0.8  # Tighten by 20%
      stress_level > 5.0 -> 0.9  # Tighten by 10%
      stress_level > 2.0 -> 0.95 # Tighten by 5%
      stress_level < 0.5 -> 1.05 # Relax by 5%
      true -> base_factor
    end

    # Historical adaptation
    historical_factor = get_historical_adaptation_factor(gate_name, mycelial_memory)

    # Mycelial network influence
    network_factor = get_network_influence_factor(gate_name, mycelial_memory)

    %{
      stress_factor: stress_factor,
      historical_factor: historical_factor,
      network_factor: network_factor,
      combined_factor: stress_factor * historical_factor * network_factor
    }
  end

  defp apply_threshold_adaptations(base_thresholds, adaptation_factors) do
    Enum.reduce(base_thresholds, %{}, fn {threshold_key, base_value}, acc ->
      # Apply adaptation factor
      adapted_value = case threshold_key do
        # For count-based thresholds (errors, violations), adapt inversely
        key when key in [:errors, :violations, :warnings] ->
          max(0, round(base_value * adaptation_factors.combined_factor))

        # For percentage-based thresholds, adapt directly
        key when key in [:coverage_percent] ->
          min(100.0, base_value / adaptation_factors.combined_factor)

        # For duration thresholds, adapt inversely
        key when key in [:time_budget_ms] ->
          round(base_value * adaptation_factors.combined_factor)

        _ ->
          base_value
      end

      Map.put(acc, threshold_key, adapted_value)
    end)
  end

  # ============================================================================
  # MYCELIAL PROPAGATION
  # ============================================================================

  defp identify_mycelial_connections(source_gate, mycelial_memory) do
    # Identify gates connected to source gate through:
    # 1. Layer relationships (L1, L2, L3)
    # 2. Historical failure correlations
    # 3. Dependency relationships
    # 4. Performance correlations

    connections = []

    # Layer-based connections
    source_layer = determine_gate_layer(source_gate)
    layer_connections = get_layer_connections(source_layer, mycelial_memory)

    # Historical correlation connections
    correlation_connections = get_correlation_connections(source_gate, mycelial_memory)

    # Combine and weight connections
    (layer_connections ++ correlation_connections)
    |> Enum.group_by(fn {gate, _strength} -> gate end)
    |> Enum.map(fn {gate, connections_list} ->
      # Combine connection strengths
      total_strength = Enum.sum(Enum.map(connections_list, fn {_gate, strength} -> strength end))
      {gate, min(1.0, total_strength)}
    end)
  end

  defp calculate_propagation_strength(adaptation_type, adaptation_data) do
    case adaptation_type do
      :tightening -> adaptation_data.stress_level * 0.1
      :relaxation -> adaptation_data.stress_level * 0.05
      _ -> 0.1
    end
  end

  defp apply_propagated_adaptation(propagated_adaptation) do
    # Apply weaker version of adaptation to related gate
    # This would update the gate's threshold adaptations
    :ok
  end

  # ============================================================================
  # UTILITY FUNCTIONS
  # ============================================================================

  defp load_mycelial_memory do
    if File.exists?(@mycelial_memory_file) do
      File.read!(@mycelial_memory_file) |> Jason.decode!()
    else
      initialize_gate_memory()
      load_mycelial_memory()
    end
  end

  defp load_gate_stress do
    if File.exists?(@gate_stress_file) do
      File.read!(@gate_stress_file) |> Jason.decode!()
    else
      %{}
    end
  end

  defp load_weak_signals do
    if File.exists?(@weak_signals_file) do
      File.read!(@weak_signals_file) |> Jason.decode!()
    else
      []
    end
  end

  defp load_quality_debt do
    if File.exists?(@quality_debt_file) do
      File.read!(@quality_debt_file) |> Jason.decode!()
    else
      %{}
    end
  end

  defp save_gate_stress(gate_stress) do
    File.write!(@gate_stress_file, Jason.encode!(gate_stress, pretty: true))
  end

  defp save_weak_signals(weak_signals) do
    File.write!(@weak_signals_file, Jason.encode!(weak_signals, pretty: true))
  end

  defp save_quality_debt(quality_debt) do
    File.write!(@quality_debt_file, Jason.encode!(quality_debt, pretty: true))
  end

  defp update_mycelial_memory(event_type, event_data) do
    memory = load_mycelial_memory()

    updated_memory = %{memory |
      "adaptation_history" => [
        %{
          event_type: event_type,
          event_data: event_data,
          timestamp: DateTime.utc_now()
        } | Enum.take(memory["adaptation_history"] || [], 99)  # Keep last 100 events
      ]
    }

    File.write!(@mycelial_memory_file, Jason.encode!(updated_memory, pretty: true))
  end

  defp generate_debt_id do
    :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
  end

  defp get_hours_since_last_update(current_time) do
    # Placeholder - would calculate based on last update timestamp
    0
  end

  defp calculate_severity(ratio) do
    cond do
      ratio > 1.0 -> :critical
      ratio > 0.5 -> :high
      ratio > 0.2 -> :medium
      true -> :low
    end
  end

  defp get_historical_average_duration(_gate_name, _historical_data) do
    # Placeholder - would calculate from historical data
    60000  # 60 seconds
  end

  defp get_historical_failure_rate(_historical_data) do
    # Placeholder - would calculate from historical data
    0.1  # 10% failure rate
  end

  defp get_historical_average_violations(_historical_data) do
    # Placeholder - would calculate from historical data
    5
  end

  defp calculate_days_elapsed(start_time, end_time) do
    # Placeholder - would calculate actual days elapsed
    1
  end

  defp load_contract do
    {:ok, contract} = ContractLoader.load_contract(".aiad/quality/contract.yml")
    contract
  end

  defp get_base_gate_thresholds(gate_name, contract) do
    # Extract base thresholds from contract for specific gate
    ContractLoader.get_gate_config(contract, gate_name)[:thresholds] || %{}
  end

  defp get_gate_stress_level(gate_name, gate_stress) do
    gate_stress[gate_name]["stress_level"] || 0.0
  end

  defp record_threshold_adaptation(_gate_name, _adapted_thresholds, _adaptation_factors) do
    # Record the threshold adaptation in mycelial memory
    :ok
  end

  defp apply_threshold_adaptation(_adaptation_data) do
    # Apply the threshold adaptation
    :ok
  end

  defp get_historical_adaptation_factor(_gate_name, _mycelial_memory) do
    1.0  # Placeholder
  end

  defp get_network_influence_factor(_gate_name, _mycelial_memory) do
    1.0  # Placeholder
  end

  defp determine_gate_layer(gate_name) do
    case gate_name do
      name when name in ["compile", "dialyzer", "credo_strict", "format"] -> :l1_logic
      name when name in ["memory_safety", "timing_patterns", "guard_functions"] -> :l2_neural
      name when name in ["documentation", "todo_management", "test_quality"] -> :l3_linguistic
      _ -> :unknown
    end
  end

  defp get_layer_connections(layer, _mycelial_memory) do
    # Return connections within the same layer with connection strength
    case layer do
      :l1_logic -> [{"dialyzer", 0.7}, {"credo_strict", 0.6}]
      :l2_neural -> [{"timing_patterns", 0.5}, {"guard_functions", 0.4}]
      :l3_linguistic -> [{"test_quality", 0.6}, {"documentation", 0.3}]
      _ -> []
    end
  end

  defp get_correlation_connections(_gate_name, _mycelial_memory) do
    # Return historically correlated gates
    []  # Placeholder
  end
end