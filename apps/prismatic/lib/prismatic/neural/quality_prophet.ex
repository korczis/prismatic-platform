defmodule Prismatic.Neural.QualityProphet do
  @moduledoc """
  AXON Quality Prophet - Predictive Quality Violation Intelligence

  This module provides predictive intelligence for quality violations,
  forecasting potential issues before they occur and recommending
  preventive actions.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    QUALITY PROPHET ENGINE                         |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Violation History |    | Code Pattern      |                   |
  |  | Analyzer          |    | Analyzer          |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +----------------------------------------+                       |
  |  |         Prediction Engine              |                       |
  |  |  (Neural Pattern + Time Series)        |                       |
  |  +--------------------+-------------------+                       |
  |                       |                                           |
  |           +-----------+-----------+                               |
  |           v                       v                               |
  |  +-------------------+    +-------------------+                   |
  |  | Risk Assessment   |    | Recommendations   |                   |
  |  | Engine            |    | Engine            |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Capabilities

  1. **Violation Prediction** - Forecast quality violations before they occur
  2. **Risk Assessment** - Calculate risk scores for code changes
  3. **Pattern Learning** - Learn from historical violations
  4. **Preventive Actions** - Recommend fixes before violations happen
  5. **Trend Analysis** - Track quality trends over time

  ## Usage

  ```elixir
  # Start the quality prophet
  {:ok, _pid} = Prismatic.Neural.QualityProphet.start_link()

  # Predict violations for a module
  {:ok, predictions} = QualityProphet.predict_violations("Prismatic.MCP.Server")

  # Assess risk of code changes
  {:ok, risk} = QualityProphet.assess_risk(%{
    module: "Prismatic.MCP.Server",
    changes: [:add_function, :modify_genserver_callback]
  })

  # Get recommendations for prevention
  {:ok, recommendations} = QualityProphet.get_recommendations("Prismatic.MCP.Server")
  ```
  """

  use GenServer
  require Logger

  alias Prismatic.Neural.PatternEngine

  # Violation types tracked
  @violation_types [
    :dialyzer,
    :credo,
    :compilation_warning,
    :timing_pattern,
    :memory_safety,
    :guard_function,
    :impl_coverage,
    :typespec_coverage,
    :unsafe_map_access,
    :regression
  ]

  # Risk thresholds
  @risk_thresholds %{
    critical: 0.9,
    high: 0.7,
    medium: 0.5,
    low: 0.3
  }

  defstruct [
    :prophet_id,
    :started_at,
    :config,
    :violation_history,
    :module_profiles,
    :predictions_cache,
    :metrics
  ]

  @type violation_prediction :: %{
          violation_type: atom(),
          module: String.t(),
          probability: float(),
          severity: atom(),
          predicted_at: DateTime.t(),
          confidence: float(),
          factors: [String.t()]
        }

  @type risk_assessment :: %{
          overall_risk: float(),
          risk_level: atom(),
          violation_risks: [%{type: atom(), probability: float()}],
          recommendations: [String.t()],
          assessed_at: DateTime.t()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Quality Prophet.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Predict potential violations for a module.

  ## Parameters

  - `module_name` - Name of the module to analyze
  - `opts` - Options including :min_probability

  ## Returns

  - `{:ok, [violation_prediction]}` - List of predicted violations
  """
  @spec predict_violations(String.t(), keyword()) ::
          {:ok, [violation_prediction()]} | {:error, term()}
  def predict_violations(module_name, opts \\ []) do
    GenServer.call(__MODULE__, {:predict_violations, module_name, opts}, 30_000)
  end

  @doc """
  Assess the risk of proposed code changes.

  ## Parameters

  - `change_spec` - Map describing the changes
  - `opts` - Additional options

  ## Returns

  - `{:ok, risk_assessment}` - Risk assessment result
  """
  @spec assess_risk(map(), keyword()) :: {:ok, risk_assessment()} | {:error, term()}
  def assess_risk(change_spec, opts \\ []) do
    GenServer.call(__MODULE__, {:assess_risk, change_spec, opts}, 30_000)
  end

  @doc """
  Get recommendations for preventing violations.

  ## Parameters

  - `module_name` - Module to get recommendations for
  - `opts` - Options including :violation_types

  ## Returns

  - `{:ok, [recommendation]}` - List of recommendations
  """
  @spec get_recommendations(String.t(), keyword()) :: {:ok, list()} | {:error, term()}
  def get_recommendations(module_name, opts \\ []) do
    GenServer.call(__MODULE__, {:get_recommendations, module_name, opts}, 30_000)
  end

  @doc """
  Record a violation for learning.

  ## Parameters

  - `violation` - Violation details

  ## Returns

  - :ok
  """
  @spec record_violation(map()) :: :ok
  def record_violation(violation) do
    GenServer.cast(__MODULE__, {:record_violation, violation})
  end

  @doc """
  Record a prevented violation (successful prediction).

  ## Parameters

  - `prediction_id` - ID of the prediction that was correct
  - `prevention_action` - Action taken to prevent

  ## Returns

  - :ok
  """
  @spec record_prevention(String.t(), String.t()) :: :ok
  def record_prevention(prediction_id, prevention_action) do
    GenServer.cast(__MODULE__, {:record_prevention, prediction_id, prevention_action})
  end

  @doc """
  Get quality trends analysis.

  ## Parameters

  - `timeframe` - :hour, :day, :week, :month

  ## Returns

  - `{:ok, trends}` - Trend analysis data
  """
  @spec get_trends(atom()) :: {:ok, map()} | {:error, term()}
  def get_trends(timeframe \\ :day) do
    GenServer.call(__MODULE__, {:get_trends, timeframe})
  end

  @doc """
  Get prophet statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    prophet_id = "quality-prophet-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      prophet_id: prophet_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        violation_types: @violation_types,
        risk_thresholds: @risk_thresholds,
        prediction_window_hours: Keyword.get(opts, :prediction_window_hours, 24),
        min_history_for_prediction: Keyword.get(opts, :min_history, 10)
      },
      violation_history: [],
      module_profiles: %{},
      predictions_cache: %{},
      metrics: %{
        predictions_made: 0,
        predictions_correct: 0,
        violations_recorded: 0,
        preventions_recorded: 0,
        accuracy_rate: 0.0
      }
    }

    Logger.info("[QualityProphet] Initialized: #{prophet_id}")

    # Schedule periodic prediction refresh
    schedule_prediction_refresh()

    {:ok, state}
  end

  @impl true
  def handle_call({:predict_violations, module_name, opts}, _from, state) do
    min_probability = Keyword.get(opts, :min_probability, 0.3)

    predictions = do_predict_violations(module_name, min_probability, state)

    new_metrics = %{state.metrics | predictions_made: state.metrics.predictions_made + 1}
    new_state = %{state | metrics: new_metrics}

    {:reply, {:ok, predictions}, new_state}
  end

  @impl true
  def handle_call({:assess_risk, change_spec, _opts}, _from, state) do
    assessment = do_assess_risk(change_spec, state)
    {:reply, {:ok, assessment}, state}
  end

  @impl true
  def handle_call({:get_recommendations, module_name, opts}, _from, state) do
    violation_types = Keyword.get(opts, :violation_types, @violation_types)
    recommendations = do_get_recommendations(module_name, violation_types, state)
    {:reply, {:ok, recommendations}, state}
  end

  @impl true
  def handle_call({:get_trends, timeframe}, _from, state) do
    trends = analyze_trends(timeframe, state)
    {:reply, {:ok, trends}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      prophet_id: state.prophet_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      metrics: state.metrics,
      history_size: length(state.violation_history),
      modules_profiled: map_size(state.module_profiles),
      predictions_cached: map_size(state.predictions_cache)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_cast({:record_violation, violation}, state) do
    new_state = do_record_violation(violation, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:record_prevention, prediction_id, prevention_action}, state) do
    new_state = do_record_prevention(prediction_id, prevention_action, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:refresh_predictions, state) do
    new_state = refresh_all_predictions(state)
    schedule_prediction_refresh()
    {:noreply, new_state}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp do_predict_violations(module_name, min_probability, state) do
    # Get module profile
    profile = Map.get(state.module_profiles, module_name, default_profile())

    # Get historical violations for this module
    module_history =
      Enum.filter(state.violation_history, fn v ->
        v.module == module_name
      end)

    # Calculate violation probabilities
    @violation_types
    |> Enum.map(fn violation_type ->
      probability =
        calculate_violation_probability(
          violation_type,
          profile,
          module_history,
          state
        )

      if probability >= min_probability do
        %{
          violation_type: violation_type,
          module: module_name,
          probability: Float.round(probability, 4),
          severity: determine_severity(violation_type, probability),
          predicted_at: DateTime.utc_now() |> DateTime.truncate(:second),
          confidence: calculate_prediction_confidence(module_history, violation_type),
          factors: identify_risk_factors(violation_type, profile, module_history)
        }
      else
        nil
      end
    end)
    |> Enum.reject(&is_nil/1)
    |> Enum.sort_by(& &1.probability, :desc)
  end

  defp calculate_violation_probability(violation_type, profile, history, state) do
    # Base probability from historical frequency
    historical_rate = calculate_historical_rate(violation_type, history)

    # Adjust based on module characteristics
    profile_factor = get_profile_factor(violation_type, profile)

    # Time-based adjustment (recent violations increase probability)
    recency_factor = calculate_recency_factor(violation_type, history)

    # Try to use neural pattern prediction if available
    neural_factor =
      try do
        case PatternEngine.predict_matching(
               :quality,
               %{
                 violation_type: violation_type,
                 module_complexity: profile.complexity
               },
               threshold: 0.5
             ) do
          {:ok, predictions} when predictions != [] ->
            hd(predictions).similarity

          _ ->
            0.5
        end
      rescue
        _ -> 0.5
      catch
        :exit, _ -> 0.5
      end

    # Combine factors
    base_prob =
      historical_rate * 0.4 + profile_factor * 0.2 + recency_factor * 0.2 + neural_factor * 0.2

    # Apply context adjustments
    adjust_for_context(base_prob, violation_type, state)
  end

  defp calculate_historical_rate(violation_type, history) do
    total = length(history)

    if total == 0 do
      # Default low probability for no history
      0.1
    else
      type_count = Enum.count(history, &(&1.type == violation_type))
      type_count / total
    end
  end

  defp get_profile_factor(violation_type, profile) do
    case violation_type do
      :dialyzer -> profile.typespec_coverage * 0.5 + 0.5
      :credo -> profile.complexity * 0.3
      :timing_pattern -> if profile.has_genserver, do: 0.4, else: 0.1
      :memory_safety -> profile.dynamic_atoms * 0.5
      :impl_coverage -> if profile.has_callbacks, do: 0.3, else: 0.0
      _ -> 0.2
    end
  end

  defp calculate_recency_factor(violation_type, history) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    recent_violations =
      Enum.filter(history, fn v ->
        # Last week
        v.type == violation_type and
          DateTime.diff(now, v.occurred_at, :hour) < 168
      end)

    case length(recent_violations) do
      0 -> 0.1
      n when n < 3 -> 0.3
      n when n < 10 -> 0.5
      _ -> 0.8
    end
  end

  defp adjust_for_context(probability, _violation_type, _state) do
    # Could adjust based on current sprint, team activity, etc.
    min(probability, 0.99)
  end

  defp determine_severity(violation_type, probability) do
    base_severity =
      case violation_type do
        :dialyzer -> :high
        :compilation_warning -> :medium
        :credo -> :low
        :memory_safety -> :critical
        :timing_pattern -> :medium
        _ -> :medium
      end

    if probability > 0.8 do
      case base_severity do
        :low -> :medium
        :medium -> :high
        :high -> :critical
        s -> s
      end
    else
      base_severity
    end
  end

  defp calculate_prediction_confidence(history, violation_type) do
    total = length(history)
    type_history = Enum.filter(history, &(&1.type == violation_type))

    if total < 5 do
      # Low confidence with little data
      0.3
    else
      # More history = more confidence
      base = min(total / 50, 0.5)

      # More type-specific history = more confidence
      type_factor = min(length(type_history) / 20, 0.3)

      base + type_factor + 0.2
    end
  end

  defp identify_risk_factors(violation_type, profile, history) do
    factors = []

    factors =
      if profile.complexity > 0.7 do
        ["High module complexity" | factors]
      else
        factors
      end

    factors =
      if !Enum.empty?(history) do
        recent_count =
          Enum.count(history, fn v ->
            v.type == violation_type and
              DateTime.diff(DateTime.utc_now(), v.occurred_at, :day) < 7
          end)

        if recent_count > 0 do
          ["#{recent_count} recent violations of same type" | factors]
        else
          factors
        end
      else
        factors
      end

    factors =
      case violation_type do
        :timing_pattern when profile.has_genserver ->
          ["Module uses GenServer without explicit timeouts" | factors]

        :memory_safety when profile.dynamic_atoms > 0 ->
          ["Module uses dynamic atom creation" | factors]

        :impl_coverage when profile.has_callbacks ->
          ["Module has callbacks without @impl" | factors]

        _ ->
          factors
      end

    factors
  end

  defp do_assess_risk(change_spec, state) do
    module = Map.get(change_spec, :module, "Unknown")
    changes = Map.get(change_spec, :changes, [])

    # Calculate risk for each violation type
    violation_risks =
      @violation_types
      |> Enum.map(fn vtype ->
        base_risk = get_change_type_risk(vtype, changes)
        historical_factor = get_historical_risk(vtype, module, state)

        %{
          type: vtype,
          probability: Float.round(base_risk * historical_factor, 4)
        }
      end)
      |> Enum.filter(&(&1.probability > 0.1))

    overall_risk =
      if violation_risks == [] do
        0.1
      else
        Enum.max_by(violation_risks, & &1.probability).probability
      end

    risk_level = categorize_risk(overall_risk)

    %{
      overall_risk: overall_risk,
      risk_level: risk_level,
      violation_risks: violation_risks,
      recommendations: generate_risk_recommendations(changes, violation_risks),
      assessed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp get_change_type_risk(violation_type, changes) do
    change_risks = %{
      add_function: %{dialyzer: 0.3, credo: 0.2, typespec_coverage: 0.4},
      modify_genserver_callback: %{timing_pattern: 0.5, dialyzer: 0.3},
      add_external_call: %{timing_pattern: 0.4, memory_safety: 0.2},
      modify_map_access: %{unsafe_map_access: 0.6},
      add_atom_creation: %{memory_safety: 0.8},
      add_guard_clause: %{guard_function: 0.5, dialyzer: 0.3}
    }

    risks =
      Enum.map(changes, fn change ->
        change_type_risks = Map.get(change_risks, change, %{})
        Map.get(change_type_risks, violation_type, 0.0)
      end)

    if risks == [] do
      0.1
    else
      Enum.max(risks)
    end
  end

  defp get_historical_risk(violation_type, module, state) do
    history =
      Enum.filter(state.violation_history, fn v ->
        v.module == module and v.type == violation_type
      end)

    case length(history) do
      # Unknown = moderate risk
      0 -> 0.8
      n when n < 3 -> 1.0
      n when n < 10 -> 1.2
      # High recurrence = high multiplier
      _ -> 1.5
    end
  end

  defp categorize_risk(risk) do
    cond do
      risk >= @risk_thresholds.critical -> :critical
      risk >= @risk_thresholds.high -> :high
      risk >= @risk_thresholds.medium -> :medium
      risk >= @risk_thresholds.low -> :low
      true -> :minimal
    end
  end

  defp generate_risk_recommendations(changes, violation_risks) do
    recommendations = []

    recommendations =
      if Enum.any?(violation_risks, &(&1.type == :dialyzer and &1.probability > 0.4)) do
        ["Add @spec annotations for all new functions" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(violation_risks, &(&1.type == :timing_pattern and &1.probability > 0.4)) do
        ["Add explicit timeouts to GenServer calls" | recommendations]
      else
        recommendations
      end

    recommendations =
      if Enum.any?(violation_risks, &(&1.type == :memory_safety and &1.probability > 0.4)) do
        ["Replace String.to_atom with String.to_existing_atom" | recommendations]
      else
        recommendations
      end

    recommendations =
      if :modify_genserver_callback in changes do
        ["Review GenServer callback timeouts and error handling" | recommendations]
      else
        recommendations
      end

    if recommendations == [] do
      ["Review changes for compliance with quality gates"]
    else
      recommendations
    end
  end

  defp do_get_recommendations(module_name, violation_types, state) do
    predictions = do_predict_violations(module_name, 0.2, state)

    # Filter to requested violation types
    relevant_predictions =
      Enum.filter(predictions, &(&1.violation_type in violation_types))

    # Generate recommendations for each predicted violation
    Enum.flat_map(relevant_predictions, fn prediction ->
      generate_prevention_recommendations(prediction)
    end)
    |> Enum.uniq()
  end

  defp generate_prevention_recommendations(prediction) do
    base_recommendations =
      case prediction.violation_type do
        :dialyzer ->
          [
            "Add @spec for public functions in #{prediction.module}",
            "Run dialyzer and fix type mismatches",
            "Ensure all callbacks have proper return types"
          ]

        :credo ->
          [
            "Review code style in #{prediction.module}",
            "Check function length and complexity",
            "Ensure consistent naming conventions"
          ]

        :timing_pattern ->
          [
            "Add explicit timeouts to GenServer.call in #{prediction.module}",
            "Consider using Task.async_stream with timeout for parallel work",
            "Review Process.send_after usage"
          ]

        :memory_safety ->
          [
            "Replace String.to_atom with String.to_existing_atom",
            "Add atom whitelist for dynamic atom creation",
            "Review ETS table memory usage"
          ]

        :impl_coverage ->
          [
            "Add @impl true annotations for all callback implementations",
            "Review behaviour module callbacks"
          ]

        :unsafe_map_access ->
          [
            "Use Map.get/3 or Map.fetch/2 instead of map.key",
            "Add pattern matching for map access",
            "Use Access behaviour for nested access"
          ]

        _ ->
          ["Review #{prediction.module} for #{prediction.violation_type} violations"]
      end

    # Add high-priority marker for high probability
    if prediction.probability > 0.7 do
      Enum.map(base_recommendations, &"[HIGH PRIORITY] #{&1}")
    else
      base_recommendations
    end
  end

  defp do_record_violation(violation, state) do
    # Create structured violation record
    violation_record = %{
      id: generate_violation_id(),
      type: Map.get(violation, :type, :unknown),
      module: Map.get(violation, :module, "Unknown"),
      severity: Map.get(violation, :severity, :medium),
      message: Map.get(violation, :message, ""),
      occurred_at: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: Map.get(violation, :metadata, %{})
    }

    # Add to history (keep last 1000)
    new_history =
      [violation_record | state.violation_history]
      |> Enum.take(1000)

    # Update module profile
    new_profiles =
      update_module_profile(
        state.module_profiles,
        violation_record.module,
        violation_record
      )

    # Record pattern for neural learning
    try do
      PatternEngine.encode_pattern(:quality, %{
        violation_type: violation_record.type,
        module: violation_record.module,
        severity: violation_record.severity
      })
    rescue
      _ -> :ok
    catch
      :exit, _ -> :ok
    end

    new_metrics = %{
      state.metrics
      | violations_recorded: state.metrics.violations_recorded + 1
    }

    Logger.debug(
      "[QualityProphet] Recorded violation: #{violation_record.type} in #{violation_record.module}"
    )

    %{state | violation_history: new_history, module_profiles: new_profiles, metrics: new_metrics}
  end

  defp do_record_prevention(prediction_id, prevention_action, state) do
    new_metrics = %{
      state.metrics
      | preventions_recorded: state.metrics.preventions_recorded + 1,
        predictions_correct: state.metrics.predictions_correct + 1,
        accuracy_rate: calculate_accuracy(state.metrics)
    }

    Logger.info("[QualityProphet] Prevention recorded: #{prediction_id} - #{prevention_action}")

    %{state | metrics: new_metrics}
  end

  defp calculate_accuracy(metrics) do
    total = metrics.predictions_made

    if total == 0 do
      0.0
    else
      metrics.predictions_correct / total
    end
  end

  defp update_module_profile(profiles, module_name, violation) do
    current = Map.get(profiles, module_name, default_profile())

    # Update violation counts
    updated = %{
      current
      | violation_counts:
          Map.update(
            current.violation_counts,
            violation.type,
            1,
            &(&1 + 1)
          ),
        last_violation: violation.occurred_at
    }

    Map.put(profiles, module_name, updated)
  end

  defp default_profile do
    %{
      complexity: 0.5,
      typespec_coverage: 0.5,
      has_genserver: false,
      has_callbacks: false,
      dynamic_atoms: 0,
      violation_counts: %{},
      last_violation: nil
    }
  end

  defp analyze_trends(timeframe, state) do
    hours =
      case timeframe do
        :hour -> 1
        :day -> 24
        :week -> 168
        :month -> 720
      end

    now = DateTime.utc_now() |> DateTime.truncate(:second)
    cutoff = DateTime.add(now, -hours * 3600, :second)

    recent_violations =
      Enum.filter(state.violation_history, fn v ->
        DateTime.compare(v.occurred_at, cutoff) == :gt
      end)

    # Count by type
    by_type = Enum.group_by(recent_violations, & &1.type)
    type_counts = Enum.map(by_type, fn {type, violations} -> {type, length(violations)} end)

    # Count by module
    by_module = Enum.group_by(recent_violations, & &1.module)

    top_modules =
      Enum.map(by_module, fn {module, violations} -> {module, length(violations)} end)
      |> Enum.sort_by(fn {_, count} -> count end, :desc)
      |> Enum.take(10)

    # Calculate trend direction
    mid_point = DateTime.add(cutoff, div(hours * 3600, 2), :second)

    first_half =
      Enum.filter(recent_violations, &(DateTime.compare(&1.occurred_at, mid_point) == :lt))

    second_half =
      Enum.filter(recent_violations, &(DateTime.compare(&1.occurred_at, mid_point) != :lt))

    trend_direction =
      cond do
        length(second_half) > length(first_half) * 1.2 -> :increasing
        length(second_half) < length(first_half) * 0.8 -> :decreasing
        true -> :stable
      end

    %{
      timeframe: timeframe,
      total_violations: length(recent_violations),
      by_type: Map.new(type_counts),
      top_modules: top_modules,
      trend_direction: trend_direction,
      analyzed_at: now
    }
  end

  defp refresh_all_predictions(state) do
    # Refresh predictions for all known modules
    modules = Map.keys(state.module_profiles)

    new_cache =
      Enum.reduce(modules, %{}, fn module, cache ->
        predictions = do_predict_violations(module, 0.3, state)
        Map.put(cache, module, predictions)
      end)

    %{state | predictions_cache: new_cache}
  end

  defp schedule_prediction_refresh do
    # Refresh every 30 minutes
    Process.send_after(self(), :refresh_predictions, 1_800_000)
  end

  defp generate_violation_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "violation-#{timestamp}-#{random}"
  end
end
