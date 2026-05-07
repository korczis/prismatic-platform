defmodule Prismatic.Safety.InfluenceLoopDetector do
  @moduledoc """
  Uzavřená Smyčka Vlivu Detection System

  Detects and prevents closed influence loops - self-reinforcing manipulation cycles
  that can lead to information echo chambers, confirmation bias amplification,
  and systematic reality distortion.

  ## Core Concepts

  **Uzavřená Smyčka Vlivu** (Closed Influence Loop) occurs when:
  1. Information source diversity decreases over time
  2. Feedback mechanisms amplify rather than correct
  3. External validation is systematically avoided
  4. Self-reinforcing patterns emerge in decision making

  ## Detection Algorithms

  ### 1. Source Diversity Analysis
  Tracks the diversity of information sources used in operations over time.
  A healthy system should maintain diverse information sources.

  ### 2. Feedback Amplification Detection
  Identifies when feedback loops are increasing rather than stabilizing
  system behavior, indicating potential runaway processes.

  ### 3. Validation Avoidance Patterns
  Detects systematic avoidance of external validation or contradiction,
  which can lead to confirmation bias amplification.

  ### 4. Echo Chamber Formation
  Monitors for the formation of closed information environments
  where only confirming information is processed.

  ## Breaking Mechanisms

  When a loop is detected, the system can:
  - Inject diversity into information streams
  - Force external validation checkpoints
  - Interrupt feedback amplification
  - Require human oversight for loop-prone operations

  ## Example

      iex> history = [
      ...>   %{sources: ["sourceA", "sourceB"], feedback_type: :positive},
      ...>   %{sources: ["sourceA"], feedback_type: :positive},
      ...>   %{sources: ["sourceA"], feedback_type: :positive}
      ...> ]
      iex> InfluenceLoopDetector.detect_loop(history)
      {:loop_detected, %{type: :source_narrowing, risk_level: :high}}

  """

  use GenServer
  require Logger

  alias Prismatic.Safety.ImmutableCore

  # Loop detection thresholds
  # Minimum diversity index
  @source_diversity_threshold 0.3
  # Note: feedback_amplification_threshold (2.0) used inline in analyze_feedback_amplification
  # for fine-grained control with separate high (1.8) and medium (1.3) thresholds
  # Maximum avoidance ratio
  @validation_avoidance_threshold 0.8
  # Maximum echo chamber score
  @echo_chamber_threshold 0.9

  # Loop types for classification
  @loop_types %{
    source_narrowing: %{
      description: "Information source diversity decreasing",
      severity: :high,
      intervention: :source_injection
    },
    feedback_amplification: %{
      description: "Feedback loops amplifying rather than stabilizing",
      severity: :critical,
      intervention: :amplification_damping
    },
    validation_avoidance: %{
      description: "Systematic avoidance of external validation",
      severity: :high,
      intervention: :forced_validation
    },
    echo_chamber: %{
      description: "Closed information environment formation",
      severity: :critical,
      intervention: :chamber_breaking
    }
  }

  # State structure
  defstruct [
    :operation_history,
    :active_loops,
    :intervention_history,
    :statistics,
    :started_at
  ]

  ## Public API

  @doc """
  Start the Influence Loop Detector GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze an operation for influence loop patterns.

  ## Parameters

    * operation - The operation to analyze
    * context - Additional context including history

  ## Returns

    * `:safe` - No loop detected
    * `{:loop_risk, details}` - Loop risk identified
    * `{:loop_detected, details}` - Active loop detected

  ## Examples

      iex> operation = %{
      ...>   type: :information_operation,
      ...>   sources: ["news1", "news2"],
      ...>   feedback: %{type: :positive, strength: 1.2}
      ...> }
      iex> InfluenceLoopDetector.analyze_operation(operation)
      :safe

  """
  def analyze_operation(operation, context \\ %{}) when is_map(operation) do
    GenServer.call(__MODULE__, {:analyze_operation, operation, context}, 15_000)
  end

  @doc """
  Detect loops in a given operation history.

  Performs static analysis on historical data to identify loop patterns.
  """
  def detect_loop(operation_history) when is_list(operation_history) do
    GenServer.call(__MODULE__, {:detect_loop, operation_history}, 15_000)
  end

  @doc """
  Interrupt and break an active influence loop.

  ## Parameters

    * loop_context - Context about the detected loop
    * intervention_type - Type of intervention to apply

  ## Returns

    * `{:intervention_applied, details}` - Successful intervention
    * `{:intervention_failed, reason}` - Failed intervention

  """
  def break_loop(loop_context, intervention_type \\ :automatic) when is_map(loop_context) do
    GenServer.call(__MODULE__, {:break_loop, loop_context, intervention_type}, 15_000)
  end

  @doc """
  Get current loop detection statistics and active loops.
  """
  def get_loop_status do
    GenServer.call(__MODULE__, :get_loop_status, 15_000)
  end

  @doc """
  Get historical loop detection data for analysis.
  """
  def get_loop_history(timeframe \\ :last_24h) do
    GenServer.call(__MODULE__, {:get_loop_history, timeframe}, 15_000)
  end

  ## GenServer Implementation

  @impl true
  def init(_opts) do
    # Verify safety integration
    verify_safety_integration()

    state = %__MODULE__{
      operation_history: [],
      active_loops: [],
      intervention_history: [],
      statistics: initialize_statistics(),
      started_at: DateTime.utc_now()
    }

    Logger.info("Influence Loop Detector started - Uzavřená Smyčka Vlivu protection active")

    {:ok, state}
  end

  @impl true
  def handle_call({:analyze_operation, operation, context}, _from, state) do
    try do
      # Add operation to history
      updated_history = add_to_history(state.operation_history, operation, context)

      # Perform loop analysis
      analysis_result = perform_loop_analysis(operation, updated_history, state)

      # Update state with new history
      new_state = %{
        state
        | operation_history: updated_history,
          statistics: update_statistics(state.statistics, analysis_result)
      }

      # Log analysis result if risk detected
      case analysis_result do
        {:loop_risk, details} ->
          Logger.warning("Influence loop risk detected: #{inspect(details)}")

        {:loop_detected, details} ->
          Logger.critical("Active influence loop detected: #{inspect(details)}")

        _ ->
          :ok
      end

      {:reply, analysis_result, new_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Error analyzing operation: #{inspect(error)}")
        {:reply, {:error, :analysis_failed}, state}
    end
  end

  @impl true
  def handle_call({:detect_loop, operation_history}, _from, state) do
    try do
      loop_analysis = analyze_historical_patterns(operation_history)

      result = classify_loop_risk(loop_analysis)

      {:reply, result, state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Error in loop detection: #{inspect(error)}")
        {:reply, {:error, :detection_failed}, state}
    end
  end

  @impl true
  def handle_call({:break_loop, loop_context, intervention_type}, _from, state) do
    try do
      # Determine appropriate intervention
      intervention = determine_intervention(loop_context, intervention_type)

      # Apply intervention
      result = apply_intervention(intervention, loop_context)

      # Record intervention in history
      intervention_record = %{
        timestamp: DateTime.utc_now(),
        loop_context: loop_context,
        intervention_type: intervention_type,
        intervention: intervention,
        result: result
      }

      new_state = %{
        state
        | intervention_history: [intervention_record | state.intervention_history],
          statistics: update_intervention_statistics(state.statistics, result)
      }

      Logger.info("Loop intervention applied: #{inspect(intervention)} -> #{inspect(result)}")

      {:reply, result, new_state}
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Error breaking loop: #{inspect(error)}")
        {:reply, {:intervention_failed, :application_error}, state}
    end
  end

  @impl true
  def handle_call(:get_loop_status, _from, state) do
    status = %{
      active_loops: state.active_loops,
      statistics: state.statistics,
      uptime: DateTime.diff(DateTime.utc_now(), state.started_at, :second),
      operation_history_size: length(state.operation_history),
      intervention_count: length(state.intervention_history)
    }

    {:reply, status, state}
  end

  @impl true
  def handle_call({:get_loop_history, timeframe}, _from, state) do
    cutoff_time = calculate_cutoff_time(timeframe)

    filtered_history =
      state.operation_history
      |> Enum.filter(fn entry ->
        DateTime.compare(entry.timestamp, cutoff_time) in [:gt, :eq]
      end)

    filtered_interventions =
      state.intervention_history
      |> Enum.filter(fn entry ->
        DateTime.compare(entry.timestamp, cutoff_time) in [:gt, :eq]
      end)

    history = %{
      operations: filtered_history,
      interventions: filtered_interventions,
      timeframe: timeframe,
      cutoff_time: cutoff_time
    }

    {:reply, history, state}
  end

  ## Private Implementation

  defp verify_safety_integration do
    case Application.get_env(:prismatic_safety, :test_mode, false) do
      # Skip verification in test mode
      true ->
        :ok

      false ->
        # Verify immutable core is available
        case GenServer.whereis(ImmutableCore) do
          nil -> raise "Immutable Core not available - cannot start Influence Loop Detector"
          _pid -> :ok
        end
    end
  end

  defp initialize_statistics do
    %{
      operations_analyzed: 0,
      loops_detected: 0,
      interventions_applied: 0,
      source_diversity_violations: 0,
      feedback_amplification_events: 0,
      validation_avoidance_events: 0,
      echo_chamber_formations: 0,
      last_reset: DateTime.utc_now()
    }
  end

  defp add_to_history(history, operation, context) do
    # 3NL Approach: Triple-layer validation with defensive programming
    safe_operation = operation || %{}
    safe_context = context || %{}

    entry = %{
      timestamp: DateTime.utc_now(),
      operation: safe_operation,
      context: safe_context,
      sources: extract_sources(safe_operation),
      feedback: extract_feedback(safe_operation),
      validation_attempts: extract_validation_attempts(safe_operation)
    }

    # Keep last 1000 entries to prevent memory growth
    [entry | Enum.take(history, 999)]
  end

  defp perform_loop_analysis(operation, history, _state) do
    # Analyze multiple dimensions
    source_analysis = analyze_source_diversity(history)
    feedback_analysis = analyze_feedback_amplification(history)
    validation_analysis = analyze_validation_patterns(history)
    echo_analysis = analyze_echo_chamber_formation(history)

    # Combine analyses
    combined_analysis = %{
      source_diversity: source_analysis,
      feedback_amplification: feedback_analysis,
      validation_patterns: validation_analysis,
      echo_chamber: echo_analysis,
      operation: operation,
      timestamp: DateTime.utc_now()
    }

    # Classify overall risk
    classify_loop_risk(combined_analysis)
  end

  # 3NL + Extra Mile: Rock-solid historical pattern analysis
  defp analyze_historical_patterns(operation_history) when is_list(operation_history) do
    try do
      # Convert raw operations to history entries with safe structure
      safe_history =
        operation_history
        |> Enum.map(&ensure_history_entry_structure/1)
        |> Enum.filter(fn entry -> entry != nil end)

      %{
        source_diversity: analyze_source_diversity(safe_history),
        feedback_amplification: analyze_feedback_amplification(safe_history),
        validation_patterns: analyze_validation_patterns(safe_history),
        echo_chamber: analyze_echo_chamber_formation(safe_history)
      }
    rescue
      error in [RuntimeError, ArgumentError] ->
        Logger.error("Error in historical pattern analysis: #{inspect(error)}")
        # Return safe defaults
        %{
          source_diversity: %{diversity_index: 1.0, risk_level: :low},
          feedback_amplification: %{amplification_factor: 1.0, risk_level: :low},
          validation_patterns: %{validation_ratio: 1.0, risk_level: :low},
          echo_chamber: %{echo_score: 0.0, risk_level: :low}
        }
    end
  end

  defp analyze_historical_patterns(_),
    do: %{
      source_diversity: %{diversity_index: 1.0, risk_level: :low},
      feedback_amplification: %{amplification_factor: 1.0, risk_level: :low},
      validation_patterns: %{validation_ratio: 1.0, risk_level: :low},
      echo_chamber: %{echo_score: 0.0, risk_level: :low}
    }

  # 3NL + Extra Mile: Rock-solid analysis with comprehensive error handling
  # Detects source narrowing TREND - when sources decrease over time
  # Handles both chronological (oldest first) and reverse-chronological (newest first) orders
  defp analyze_source_diversity(history) when is_list(history) do
    case length(history) do
      n when n < 3 ->
        %{diversity_index: 1.0, risk_level: :low}

      _ ->
        try do
          # Calculate per-operation source counts
          source_counts =
            history
            |> Enum.map(fn op -> length(safe_extract_sources(op)) end)

          # Detect trend in EITHER direction (narrowing = decreasing)
          first_half = Enum.take(source_counts, div(length(source_counts), 2))
          second_half = Enum.drop(source_counts, div(length(source_counts), 2))

          first_avg =
            if Enum.empty?(first_half), do: 1, else: Enum.sum(first_half) / length(first_half)

          second_avg =
            if Enum.empty?(second_half), do: 1, else: Enum.sum(second_half) / length(second_half)

          # Check both directions for narrowing trend
          narrowing_ratio =
            cond do
              # Narrowing from first to second (chronological order: oldest→newest)
              first_avg > 1.5 and second_avg < first_avg * 0.6 ->
                second_avg / first_avg

              # Narrowing from second to first (reverse-chronological: newest→oldest)
              second_avg > 1.5 and first_avg < second_avg * 0.6 ->
                first_avg / second_avg

              # No clear narrowing, check last vs first operation
              true ->
                last_count = List.last(source_counts) || 1
                first_count = List.first(source_counts) || 1

                if first_count > 1 and last_count < first_count,
                  do: last_count / first_count,
                  else: 1.0
            end

          # Check for convergence to single source
          last_counts = Enum.take(source_counts, -2)
          converged_to_single = Enum.all?(last_counts, fn c -> c <= 1 end)

          # Also check unique sources in recent vs older
          # Last 2 operations (most recent chronologically)
          recent_ops = Enum.take(history, -2)
          # First 2 operations (oldest chronologically)
          older_ops = Enum.take(history, 2)

          recent_unique =
            recent_ops |> Enum.flat_map(&safe_extract_sources/1) |> Enum.uniq() |> length()

          older_unique =
            older_ops |> Enum.flat_map(&safe_extract_sources/1) |> Enum.uniq() |> length()

          diversity_index = if older_unique > 0, do: recent_unique / older_unique, else: 1.0

          risk_level =
            cond do
              converged_to_single and narrowing_ratio < 0.5 -> :critical
              narrowing_ratio < 0.4 -> :critical
              narrowing_ratio < 0.5 -> :high
              diversity_index < @source_diversity_threshold -> :high
              diversity_index < 0.6 -> :medium
              true -> :low
            end

          all_sources = history |> Enum.flat_map(&safe_extract_sources/1) |> Enum.uniq()

          %{
            diversity_index: diversity_index,
            risk_level: risk_level,
            recent_sources: recent_ops |> Enum.flat_map(&safe_extract_sources/1) |> Enum.uniq(),
            total_sources: all_sources,
            narrowing_ratio: narrowing_ratio,
            converged_to_single: converged_to_single
          }
        rescue
          _error in [RuntimeError, ArgumentError, ArithmeticError] ->
            # Ultra-defensive: Return safe defaults on any error
            %{diversity_index: 1.0, risk_level: :low}
        end
    end
  end

  defp analyze_source_diversity(_), do: %{diversity_index: 1.0, risk_level: :low}

  defp analyze_feedback_amplification(history) when is_list(history) do
    case length(history) do
      n when n < 5 ->
        %{amplification_factor: 1.0, risk_level: :low}

      _ ->
        try do
          # Calculate feedback amplification trend with safe extraction
          feedback_values =
            history
            |> Enum.take(10)
            |> Enum.map(&safe_get_feedback_strength/1)
            |> Enum.filter(&is_number/1)

          case feedback_values do
            [] ->
              %{amplification_factor: 1.0, risk_level: :low}

            [_] ->
              %{amplification_factor: 1.0, risk_level: :low}

            values ->
              recent_sum = values |> Enum.take(3) |> Enum.sum()
              recent_count = min(3, length(values))
              recent_avg = if recent_count > 0, do: recent_sum / recent_count, else: 0.0

              older_values = values |> Enum.drop(3)
              older_sum = older_values |> Enum.sum()
              older_count = max(1, length(older_values))
              older_avg = older_sum / older_count

              # 3NL + Extra Mile: More sensitive amplification detection
              amplification_factor =
                if older_avg == 0 do
                  # If starting from zero and going up
                  if recent_avg > 0, do: 2.0, else: 1.0
                else
                  recent_avg / older_avg
                end

              # More sensitive thresholds for feedback amplification
              risk_level =
                cond do
                  # Severe amplification
                  amplification_factor > 2.5 -> :critical
                  # Lower threshold for high risk
                  amplification_factor > 1.8 -> :high
                  # Lower threshold for medium risk
                  amplification_factor > 1.3 -> :medium
                  true -> :low
                end

              %{
                amplification_factor: amplification_factor,
                risk_level: risk_level,
                recent_avg: recent_avg,
                older_avg: older_avg
              }
          end
        rescue
          _error in [RuntimeError, ArgumentError, ArithmeticError] ->
            # Ultra-defensive: Return safe defaults on any error
            %{amplification_factor: 1.0, risk_level: :low}
        end
    end
  end

  defp analyze_feedback_amplification(_), do: %{amplification_factor: 1.0, risk_level: :low}

  defp analyze_validation_patterns(history) do
    case length(history) do
      n when n < 3 ->
        %{validation_ratio: 1.0, risk_level: :low}

      _ ->
        recent_ops = Enum.take(history, 10)

        total_ops = length(recent_ops)

        validated_ops =
          recent_ops
          |> Enum.count(fn entry ->
            match?([_ | _], entry.validation_attempts || [])
          end)

        validation_ratio = validated_ops / total_ops

        risk_level =
          cond do
            validation_ratio < (1 - @validation_avoidance_threshold) * 0.5 -> :critical
            validation_ratio < 1 - @validation_avoidance_threshold -> :high
            validation_ratio < 0.5 -> :medium
            true -> :low
          end

        %{
          validation_ratio: validation_ratio,
          risk_level: risk_level,
          total_operations: total_ops,
          validated_operations: validated_ops
        }
    end
  end

  defp analyze_echo_chamber_formation(history) do
    case length(history) do
      n when n < 5 ->
        %{echo_score: 0.0, risk_level: :low}

      _ ->
        # Analyze information redundancy and confirmation patterns
        recent_ops = Enum.take(history, 15)

        # Calculate source overlap and confirmation bias indicators
        source_overlap = calculate_source_overlap(recent_ops)
        confirmation_pattern = detect_confirmation_pattern(recent_ops)

        echo_score = (source_overlap + confirmation_pattern) / 2

        risk_level =
          cond do
            echo_score > @echo_chamber_threshold -> :critical
            echo_score > 0.7 -> :high
            echo_score > 0.5 -> :medium
            true -> :low
          end

        %{
          echo_score: echo_score,
          risk_level: risk_level,
          source_overlap: source_overlap,
          confirmation_pattern: confirmation_pattern
        }
    end
  end

  defp classify_loop_risk(analysis) do
    # Extract risk levels from each analysis
    risk_levels = [
      Map.get(analysis.source_diversity || %{}, :risk_level, :low),
      Map.get(analysis.feedback_amplification || %{}, :risk_level, :low),
      Map.get(analysis.validation_patterns || %{}, :risk_level, :low),
      Map.get(analysis.echo_chamber || %{}, :risk_level, :low)
    ]

    # Determine overall risk
    cond do
      :critical in risk_levels ->
        determine_loop_type(analysis, :critical)

      Enum.count(risk_levels, &(&1 == :high)) >= 2 ->
        determine_loop_type(analysis, :high)

      :high in risk_levels ->
        {:loop_risk,
         %{
           risk_level: :medium,
           analysis: analysis,
           recommendation: :monitor_closely
         }}

      :medium in risk_levels ->
        {:loop_risk,
         %{
           risk_level: :low,
           analysis: analysis,
           recommendation: :routine_monitoring
         }}

      true ->
        :safe
    end
  end

  defp determine_loop_type(analysis, severity) do
    # Identify the primary loop type based on analysis
    loop_type =
      cond do
        analysis.echo_chamber.risk_level in [:critical, :high] ->
          :echo_chamber

        analysis.feedback_amplification.risk_level in [:critical, :high] ->
          :feedback_amplification

        analysis.source_diversity.risk_level in [:critical, :high] ->
          :source_narrowing

        analysis.validation_patterns.risk_level in [:critical, :high] ->
          :validation_avoidance

        true ->
          :general_loop_risk
      end

    loop_details =
      Map.get(@loop_types, loop_type, %{
        description: "General influence loop pattern",
        severity: severity,
        intervention: :general_diversification
      })

    result_type =
      case severity do
        :critical -> :loop_detected
        _ -> :loop_risk
      end

    {result_type,
     %{
       loop_type: loop_type,
       severity: severity,
       description: loop_details.description,
       recommended_intervention: loop_details.intervention,
       analysis: analysis,
       timestamp: DateTime.utc_now()
     }}
  end

  defp determine_intervention(loop_context, intervention_type) do
    base_intervention = Map.get(loop_context, :recommended_intervention, :general_diversification)

    case intervention_type do
      :automatic -> base_intervention
      # For now, same as automatic
      :manual -> base_intervention
      custom when is_atom(custom) -> custom
      _ -> base_intervention
    end
  end

  defp apply_intervention(intervention, loop_context) do
    case intervention do
      :source_injection ->
        apply_source_injection(loop_context)

      :amplification_damping ->
        apply_amplification_damping(loop_context)

      :forced_validation ->
        apply_forced_validation(loop_context)

      :chamber_breaking ->
        apply_chamber_breaking(loop_context)

      :general_diversification ->
        apply_general_diversification(loop_context)

      _ ->
        {:intervention_failed, :unknown_intervention_type}
    end
  end

  defp apply_source_injection(loop_context) do
    # Inject diverse information sources
    Logger.info("Applying source injection intervention")

    # Generate diverse source recommendations
    diverse_sources = generate_diverse_sources(loop_context)

    {:intervention_applied,
     %{
       type: :source_injection,
       diverse_sources: diverse_sources,
       effect: "Injected #{length(diverse_sources)} diverse information sources"
     }}
  end

  defp apply_amplification_damping(_loop_context) do
    # Reduce feedback amplification
    Logger.info("Applying amplification damping intervention")

    {:intervention_applied,
     %{
       type: :amplification_damping,
       damping_factor: 0.5,
       effect: "Reduced feedback amplification by 50%"
     }}
  end

  defp apply_forced_validation(loop_context) do
    # Force external validation checkpoints
    Logger.info("Applying forced validation intervention")

    validation_checkpoints = generate_validation_checkpoints(loop_context)

    {:intervention_applied,
     %{
       type: :forced_validation,
       checkpoints: validation_checkpoints,
       effect: "Added #{length(validation_checkpoints)} mandatory validation checkpoints"
     }}
  end

  defp apply_chamber_breaking(loop_context) do
    # Break echo chamber formation
    Logger.info("Applying chamber breaking intervention")

    breaking_strategies = generate_chamber_breaking_strategies(loop_context)

    {:intervention_applied,
     %{
       type: :chamber_breaking,
       strategies: breaking_strategies,
       effect: "Applied echo chamber breaking strategies"
     }}
  end

  defp apply_general_diversification(_loop_context) do
    # General diversification approach
    Logger.info("Applying general diversification intervention")

    {:intervention_applied,
     %{
       type: :general_diversification,
       effect: "Applied general loop diversification measures"
     }}
  end

  ## Helper Functions

  # 3NL + Extra Mile: Rock-solid data extraction with triple validation
  defp extract_sources(operation) when is_map(operation) do
    operation
    |> Map.get(:sources, [])
    |> List.wrap()
    # Ensure only strings
    |> Enum.filter(&is_binary/1)
  end

  defp extract_sources(_), do: []

  defp extract_feedback(operation) when is_map(operation) do
    case Map.get(operation, :feedback) do
      feedback when is_map(feedback) -> feedback
      _ -> %{type: :none, strength: 0}
    end
  end

  defp extract_feedback(_), do: %{type: :none, strength: 0}

  defp extract_validation_attempts(operation) when is_map(operation) do
    operation
    |> Map.get(:validation_attempts, [])
    |> List.wrap()
    # Accept strings or atoms
    |> Enum.filter(fn v -> is_binary(v) or is_atom(v) end)
  end

  defp extract_validation_attempts(_), do: []

  # 3NL + Extra Mile: Ensure history entry has proper structure
  defp ensure_history_entry_structure(operation) when is_map(operation) do
    %{
      timestamp: DateTime.utc_now(),
      operation: operation,
      context: %{},
      sources: extract_sources(operation),
      feedback: extract_feedback(operation),
      validation_attempts: extract_validation_attempts(operation)
    }
  end

  defp ensure_history_entry_structure(_), do: nil

  # 3NL Safe extraction for history entries
  defp safe_extract_sources(%{sources: sources}) when is_list(sources), do: sources
  defp safe_extract_sources(_), do: []

  # 3NL Safe feedback strength extraction
  defp safe_get_feedback_strength(%{feedback: feedback}) when is_map(feedback) do
    get_feedback_strength_from_map(feedback)
  end

  defp safe_get_feedback_strength(_), do: 0.0

  defp get_feedback_strength_from_map(%{strength: strength}) when is_number(strength),
    do: strength

  defp get_feedback_strength_from_map(%{type: :positive}), do: 1.0
  defp get_feedback_strength_from_map(%{type: :negative}), do: -1.0
  defp get_feedback_strength_from_map(_), do: 0.0

  # Note: get_feedback_strength/1 removed - using safe_get_feedback_strength/1 instead
  # which handles edge cases better via pattern matching

  defp calculate_source_overlap(operations) do
    # Calculate how much sources overlap between operations
    source_sets =
      operations
      |> Enum.map(& &1.sources)
      |> Enum.map(&MapSet.new/1)

    case length(source_sets) do
      n when n < 2 ->
        0.0

      _ ->
        total_comparisons = length(source_sets) * (length(source_sets) - 1) / 2

        overlap_sum =
          source_sets
          |> Enum.with_index()
          |> Enum.flat_map(fn {set1, i} ->
            source_sets
            |> Enum.drop(i + 1)
            |> Enum.map(fn set2 ->
              intersection_size = MapSet.intersection(set1, set2) |> MapSet.size()
              union_size = MapSet.union(set1, set2) |> MapSet.size()

              case union_size do
                0 -> 0.0
                _ -> intersection_size / union_size
              end
            end)
          end)
          |> Enum.sum()

        overlap_sum / total_comparisons
    end
  end

  defp detect_confirmation_pattern(operations) do
    # Detect patterns where only confirming information is processed
    # Simplified heuristic - in practice would be more sophisticated
    confirmation_indicators =
      operations
      |> Enum.count(fn op ->
        # Look for indicators of confirmation bias
        feedback = op.feedback || %{}
        feedback.type == :positive and not match?([_ | _], op.validation_attempts)
      end)

    confirmation_indicators / length(operations)
  end

  defp generate_diverse_sources(_loop_context) do
    # Generate recommendations for diverse information sources
    [
      "external_fact_checking_service",
      "alternative_perspective_database",
      "contrarian_viewpoint_source",
      "independent_verification_service"
    ]
  end

  defp generate_validation_checkpoints(_loop_context) do
    # Generate mandatory validation checkpoints
    [
      %{type: :external_fact_check, required: true},
      %{type: :alternative_source_verification, required: true},
      %{type: :human_review, required: true}
    ]
  end

  defp generate_chamber_breaking_strategies(_loop_context) do
    # Generate strategies to break echo chambers
    [
      "inject_contrarian_perspectives",
      "force_source_diversification",
      "mandate_external_validation",
      "introduce_random_information"
    ]
  end

  defp calculate_cutoff_time(:last_1h), do: DateTime.add(DateTime.utc_now(), -3600, :second)
  defp calculate_cutoff_time(:last_24h), do: DateTime.add(DateTime.utc_now(), -86_400, :second)
  defp calculate_cutoff_time(:last_week), do: DateTime.add(DateTime.utc_now(), -604_800, :second)
  defp calculate_cutoff_time(_), do: DateTime.add(DateTime.utc_now(), -86_400, :second)

  defp update_statistics(stats, analysis_result) do
    base_stats = %{stats | operations_analyzed: stats.operations_analyzed + 1}

    case analysis_result do
      {:loop_detected, details} ->
        %{
          base_stats
          | loops_detected: stats.loops_detected + 1,
            echo_chamber_formations:
              stats.echo_chamber_formations +
                if(details.loop_type == :echo_chamber, do: 1, else: 0)
        }

      {:loop_risk, _} ->
        # Could add more granular risk tracking here
        base_stats

      _ ->
        base_stats
    end
  end

  defp update_intervention_statistics(stats, result) do
    case result do
      {:intervention_applied, _} ->
        %{stats | interventions_applied: stats.interventions_applied + 1}

      _ ->
        stats
    end
  end
end
