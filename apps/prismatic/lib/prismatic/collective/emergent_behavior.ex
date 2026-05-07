defmodule Prismatic.Collective.EmergentBehavior do
  @moduledoc """
  INDIA SQUAD - Emergent Behavior: Detection, Amplification, and Steering Systems

  Implements advanced emergent behavior management for collective intelligence:
  - Pattern detection in agent interactions
  - Behavior amplification for beneficial emergent properties
  - Steering mechanisms for directing collective behavior
  - Feedback loops for self-reinforcing patterns

  ## Features

  - Real-time emergent pattern detection
  - Behavior classification (beneficial/neutral/harmful)
  - Amplification of positive emergent behaviors
  - Dampening of harmful collective patterns
  - Steering vectors for behavior guidance
  - Entropy monitoring for system health

  ## Architecture

  ```
  EmergentBehavior
  ├── Detection Engine
  │   ├── Pattern recognition
  │   ├── Anomaly detection
  │   └── Trend analysis
  ├── Classification System
  │   ├── Benefit scoring
  │   ├── Risk assessment
  │   └── Impact prediction
  ├── Amplification Module
  │   ├── Positive reinforcement
  │   ├── Resource allocation
  │   └── Signal boosting
  └── Steering Controller
      ├── Gradient descent
      ├── Constraint enforcement
      └── Goal alignment
  ```

  ## Usage

  ```elixir
  # Initialize emergent behavior system
  {:ok, _pid} = Prismatic.Collective.EmergentBehavior.start_link([])

  # Record an agent interaction
  :ok = EmergentBehavior.record_interaction(%{
    agents: ["agent_a", "agent_b"],
    type: :collaboration,
    outcome: :success,
    metrics: %{efficiency: 0.95}
  })

  # Detect emergent patterns
  {:ok, patterns} = EmergentBehavior.detect_patterns()

  # Amplify beneficial behavior
  :ok = EmergentBehavior.amplify("pattern_123", factor: 1.5)

  # Apply steering vector
  :ok = EmergentBehavior.steer(direction: :cooperation, strength: 0.8)
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @pattern_detection_window_ms 60_000
  @min_pattern_occurrences 3
  @amplification_max_factor 3.0
  @dampening_min_factor 0.1
  @entropy_warning_threshold 0.8

  # Behavior classifications
  @classifications [:beneficial, :neutral, :harmful, :unknown]

  @type agent_id :: String.t()
  @type pattern_id :: String.t()

  @type interaction :: %{
          id: String.t(),
          agents: list(agent_id()),
          type: atom(),
          outcome: atom(),
          metrics: map(),
          timestamp: DateTime.t()
        }

  @type pattern :: %{
          id: pattern_id(),
          type: atom(),
          agents: list(agent_id()),
          occurrences: non_neg_integer(),
          classification: atom(),
          benefit_score: float(),
          risk_score: float(),
          amplification_factor: float(),
          first_seen: DateTime.t(),
          last_seen: DateTime.t(),
          metadata: map()
        }

  @type steering_vector :: %{
          direction: atom(),
          strength: float(),
          target_agents: list(agent_id()) | :all,
          constraints: list(atom()),
          active: boolean(),
          created_at: DateTime.t()
        }

  @type state :: %{
          interactions: list(interaction()),
          patterns: %{pattern_id() => pattern()},
          steering_vectors: list(steering_vector()),
          entropy: float(),
          stats: map(),
          config: map()
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Starts the Emergent Behavior GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Records an agent interaction for pattern detection.

  ## Examples

      :ok = EmergentBehavior.record_interaction(%{
        agents: ["agent_alpha", "agent_beta"],
        type: :task_handoff,
        outcome: :success,
        metrics: %{latency_ms: 50, quality: 0.98}
      })

  """
  @spec record_interaction(map()) :: :ok | {:error, term()}
  def record_interaction(interaction) do
    GenServer.cast(__MODULE__, {:record_interaction, interaction})
  end

  @doc """
  Detects emergent patterns from recorded interactions.

  ## Options

  - `:window_ms` - Time window for pattern detection
  - `:min_occurrences` - Minimum occurrences to form a pattern

  """
  @spec detect_patterns(keyword()) :: {:ok, list(pattern())} | {:error, term()}
  def detect_patterns(opts \\ []) do
    GenServer.call(__MODULE__, {:detect_patterns, opts}, 5_000)
  end

  @doc """
  Gets a specific pattern by ID.
  """
  @spec get_pattern(pattern_id()) :: {:ok, pattern()} | {:error, :not_found}
  def get_pattern(pattern_id) do
    GenServer.call(__MODULE__, {:get_pattern, pattern_id}, 5_000)
  end

  @doc """
  Classifies a pattern as beneficial, neutral, or harmful.
  """
  @spec classify_pattern(pattern_id(), atom()) :: :ok | {:error, term()}
  def classify_pattern(pattern_id, classification) when classification in @classifications do
    GenServer.call(__MODULE__, {:classify_pattern, pattern_id, classification}, 5_000)
  end

  @doc """
  Amplifies a beneficial emergent behavior.

  ## Options

  - `:factor` - Amplification factor (default: 1.5, max: 3.0)

  """
  @spec amplify(pattern_id(), keyword()) :: :ok | {:error, term()}
  def amplify(pattern_id, opts \\ []) do
    GenServer.call(__MODULE__, {:amplify, pattern_id, opts}, 5_000)
  end

  @doc """
  Dampens a harmful emergent behavior.

  ## Options

  - `:factor` - Dampening factor (default: 0.5, min: 0.1)

  """
  @spec dampen(pattern_id(), keyword()) :: :ok | {:error, term()}
  def dampen(pattern_id, opts \\ []) do
    GenServer.call(__MODULE__, {:dampen, pattern_id, opts}, 5_000)
  end

  @doc """
  Applies a steering vector to guide collective behavior.

  ## Options

  - `:direction` - Steering direction (:cooperation, :competition, :specialization, :generalization)
  - `:strength` - Steering strength (0.0 to 1.0)
  - `:target_agents` - Specific agents or :all
  - `:constraints` - Behavioral constraints

  """
  @spec steer(keyword()) :: :ok | {:error, term()}
  def steer(opts) do
    GenServer.call(__MODULE__, {:steer, opts}, 5_000)
  end

  @doc """
  Gets the current system entropy (measure of disorder/unpredictability).
  """
  @spec get_entropy() :: {:ok, float()}
  def get_entropy do
    GenServer.call(__MODULE__, :get_entropy, 5_000)
  end

  @doc """
  Gets all active steering vectors.
  """
  @spec get_steering_vectors() :: {:ok, list(steering_vector())}
  def get_steering_vectors do
    GenServer.call(__MODULE__, :get_steering_vectors, 5_000)
  end

  @doc """
  Clears a steering vector.
  """
  @spec clear_steering(atom()) :: :ok
  def clear_steering(direction) do
    GenServer.call(__MODULE__, {:clear_steering, direction}, 5_000)
  end

  @doc """
  Gets emergent behavior statistics.
  """
  @spec stats() :: map()
  def stats do
    GenServer.call(__MODULE__, :stats, 5_000)
  end

  @doc """
  Resets the emergent behavior system.
  """
  @spec reset() :: :ok
  def reset do
    GenServer.call(__MODULE__, :reset, 5_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %{
      interactions: [],
      patterns: %{},
      steering_vectors: [],
      entropy: 0.0,
      config: %{
        pattern_window_ms: Keyword.get(opts, :pattern_window_ms, @pattern_detection_window_ms),
        min_occurrences: Keyword.get(opts, :min_occurrences, @min_pattern_occurrences),
        max_interactions: Keyword.get(opts, :max_interactions, 10_000)
      },
      stats: %{
        interactions_recorded: 0,
        patterns_detected: 0,
        patterns_amplified: 0,
        patterns_dampened: 0,
        steering_applied: 0,
        beneficial_patterns: 0,
        harmful_patterns: 0
      }
    }

    # Create ETS tables
    :ets.new(:emergent_interactions, [:named_table, :ordered_set, :public])
    :ets.new(:emergent_patterns, [:named_table, :set, :public, read_concurrency: true])

    # Schedule periodic pattern detection
    schedule_pattern_detection()

    Logger.info("[EmergentBehavior] Started with config: #{inspect(state.config)}")

    {:ok, state}
  end

  @impl true
  def handle_cast({:record_interaction, interaction_data}, state) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    interaction = %{
      id: generate_interaction_id(),
      agents: Map.get(interaction_data, :agents, []),
      type: Map.get(interaction_data, :type, :unknown),
      outcome: Map.get(interaction_data, :outcome, :unknown),
      metrics: Map.get(interaction_data, :metrics, %{}),
      timestamp: now
    }

    # Store in ETS with timestamp as key for ordering
    :ets.insert(:emergent_interactions, {System.system_time(:millisecond), interaction})

    # Keep interactions list bounded
    new_interactions = [interaction | state.interactions]

    trimmed_interactions =
      if Enum.count(new_interactions) > state.config.max_interactions do
        Enum.take(new_interactions, state.config.max_interactions)
      else
        new_interactions
      end

    new_stats = Map.update!(state.stats, :interactions_recorded, &(&1 + 1))

    {:noreply, %{state | interactions: trimmed_interactions, stats: new_stats}}
  end

  @impl true
  def handle_call({:detect_patterns, opts}, _from, state) do
    window_ms = Keyword.get(opts, :window_ms, state.config.pattern_window_ms)
    min_occurrences = Keyword.get(opts, :min_occurrences, state.config.min_occurrences)

    cutoff = System.system_time(:millisecond) - window_ms

    # Get recent interactions
    recent_interactions =
      Enum.filter(state.interactions, fn i ->
        DateTime.to_unix(i.timestamp, :millisecond) >= cutoff
      end)

    # Detect patterns
    detected_patterns = detect_interaction_patterns(recent_interactions, min_occurrences)

    # Merge with existing patterns
    {new_patterns, new_pattern_count} =
      Enum.reduce(detected_patterns, {state.patterns, 0}, fn pattern, {acc, count} ->
        case Map.get(acc, pattern.id) do
          nil ->
            {Map.put(acc, pattern.id, pattern), count + 1}

          existing ->
            updated = %{
              existing
              | occurrences: existing.occurrences + pattern.occurrences,
                last_seen: pattern.last_seen
            }

            {Map.put(acc, pattern.id, updated), count}
        end
      end)

    # Store in ETS
    Enum.each(new_patterns, fn {id, pattern} ->
      :ets.insert(:emergent_patterns, {id, pattern})
    end)

    # Calculate entropy
    new_entropy = calculate_entropy(new_patterns)

    new_stats = Map.update!(state.stats, :patterns_detected, &(&1 + new_pattern_count))

    new_state = %{
      state
      | patterns: new_patterns,
        entropy: new_entropy,
        stats: new_stats
    }

    {:reply, {:ok, Map.values(new_patterns)}, new_state}
  end

  @impl true
  def handle_call({:get_pattern, pattern_id}, _from, state) do
    case Map.get(state.patterns, pattern_id) do
      nil -> {:reply, {:error, :not_found}, state}
      pattern -> {:reply, {:ok, pattern}, state}
    end
  end

  @impl true
  def handle_call({:classify_pattern, pattern_id, classification}, _from, state) do
    case Map.get(state.patterns, pattern_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      pattern ->
        updated = %{pattern | classification: classification}
        new_patterns = Map.put(state.patterns, pattern_id, updated)
        :ets.insert(:emergent_patterns, {pattern_id, updated})

        new_stats =
          case classification do
            :beneficial -> Map.update!(state.stats, :beneficial_patterns, &(&1 + 1))
            :harmful -> Map.update!(state.stats, :harmful_patterns, &(&1 + 1))
            _ -> state.stats
          end

        {:reply, :ok, %{state | patterns: new_patterns, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:amplify, pattern_id, opts}, _from, state) do
    factor = min(Keyword.get(opts, :factor, 1.5), @amplification_max_factor)

    case Map.get(state.patterns, pattern_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      pattern ->
        new_factor = min(pattern.amplification_factor * factor, @amplification_max_factor)
        updated = %{pattern | amplification_factor: new_factor}
        new_patterns = Map.put(state.patterns, pattern_id, updated)
        :ets.insert(:emergent_patterns, {pattern_id, updated})

        new_stats = Map.update!(state.stats, :patterns_amplified, &(&1 + 1))

        Logger.info(
          "[EmergentBehavior] Amplified pattern #{pattern_id} by #{factor}x (new: #{new_factor})"
        )

        {:reply, :ok, %{state | patterns: new_patterns, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:dampen, pattern_id, opts}, _from, state) do
    factor = max(Keyword.get(opts, :factor, 0.5), @dampening_min_factor)

    case Map.get(state.patterns, pattern_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      pattern ->
        new_factor = max(pattern.amplification_factor * factor, @dampening_min_factor)
        updated = %{pattern | amplification_factor: new_factor}
        new_patterns = Map.put(state.patterns, pattern_id, updated)
        :ets.insert(:emergent_patterns, {pattern_id, updated})

        new_stats = Map.update!(state.stats, :patterns_dampened, &(&1 + 1))

        Logger.info(
          "[EmergentBehavior] Dampened pattern #{pattern_id} by #{factor}x (new: #{new_factor})"
        )

        {:reply, :ok, %{state | patterns: new_patterns, stats: new_stats}}
    end
  end

  @impl true
  def handle_call({:steer, opts}, _from, state) do
    direction = Keyword.get(opts, :direction, :neutral)
    strength = Keyword.get(opts, :strength, 0.5) |> max(0.0) |> min(1.0)
    target_agents = Keyword.get(opts, :target_agents, :all)
    constraints = Keyword.get(opts, :constraints, [])

    steering_vector = %{
      direction: direction,
      strength: strength,
      target_agents: target_agents,
      constraints: constraints,
      active: true,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    # Replace existing vector for same direction or add new
    new_vectors =
      state.steering_vectors
      |> Enum.reject(fn v -> v.direction == direction end)
      |> then(fn vectors -> [steering_vector | vectors] end)

    new_stats = Map.update!(state.stats, :steering_applied, &(&1 + 1))

    Logger.info("[EmergentBehavior] Applied steering: #{direction} @ #{strength}")

    {:reply, :ok, %{state | steering_vectors: new_vectors, stats: new_stats}}
  end

  @impl true
  def handle_call(:get_entropy, _from, state) do
    {:reply, {:ok, state.entropy}, state}
  end

  @impl true
  def handle_call(:get_steering_vectors, _from, state) do
    active_vectors = Enum.filter(state.steering_vectors, & &1.active)
    {:reply, {:ok, active_vectors}, state}
  end

  @impl true
  def handle_call({:clear_steering, direction}, _from, state) do
    new_vectors =
      Enum.map(state.steering_vectors, fn v ->
        if v.direction == direction, do: %{v | active: false}, else: v
      end)

    {:reply, :ok, %{state | steering_vectors: new_vectors}}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        active_patterns: map_size(state.patterns),
        active_steering_vectors: Enum.count(state.steering_vectors, & &1.active),
        current_entropy: state.entropy,
        entropy_status: entropy_status(state.entropy),
        recent_interactions: length(state.interactions)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(:emergent_interactions)
    :ets.delete_all_objects(:emergent_patterns)

    new_state = %{
      state
      | interactions: [],
        patterns: %{},
        steering_vectors: [],
        entropy: 0.0,
        stats: %{
          interactions_recorded: 0,
          patterns_detected: 0,
          patterns_amplified: 0,
          patterns_dampened: 0,
          steering_applied: 0,
          beneficial_patterns: 0,
          harmful_patterns: 0
        }
    }

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:detect_patterns_periodic, state) do
    # Periodic pattern detection
    cutoff = System.system_time(:millisecond) - state.config.pattern_window_ms

    recent_interactions =
      Enum.filter(state.interactions, fn i ->
        DateTime.to_unix(i.timestamp, :millisecond) >= cutoff
      end)

    detected = detect_interaction_patterns(recent_interactions, state.config.min_occurrences)

    new_patterns =
      Enum.reduce(detected, state.patterns, fn pattern, acc ->
        case Map.get(acc, pattern.id) do
          nil ->
            Map.put(acc, pattern.id, pattern)

          existing ->
            Map.put(acc, pattern.id, %{
              existing
              | occurrences: existing.occurrences + 1,
                last_seen: pattern.last_seen
            })
        end
      end)

    new_entropy = calculate_entropy(new_patterns)

    # Warn if entropy is high
    if new_entropy > @entropy_warning_threshold do
      Logger.warning("[EmergentBehavior] High entropy detected: #{Float.round(new_entropy, 3)}")
    end

    schedule_pattern_detection()

    {:noreply, %{state | patterns: new_patterns, entropy: new_entropy}}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ============================================================================
  # Private Functions - Pattern Detection
  # ============================================================================

  defp detect_interaction_patterns(interactions, min_occurrences) do
    _now = DateTime.utc_now() |> DateTime.truncate(:second)

    # Group by interaction type and agent combinations
    interactions
    |> Enum.group_by(fn i -> {i.type, Enum.sort(i.agents)} end)
    |> Enum.filter(fn {_key, items} -> Enum.count(items) >= min_occurrences end)
    |> Enum.map(fn {{type, agents}, items} ->
      first_item = List.last(items)
      last_item = List.first(items)

      # Calculate metrics
      outcomes = Enum.map(items, & &1.outcome)
      outcomes_count = Enum.count(outcomes)
      success_rate = Enum.count(outcomes, &(&1 == :success)) / outcomes_count

      %{
        id: generate_pattern_id(type, agents),
        type: type,
        agents: agents,
        occurrences: length(items),
        classification: classify_by_success_rate(success_rate),
        benefit_score: success_rate,
        risk_score: 1.0 - success_rate,
        amplification_factor: 1.0,
        first_seen: first_item.timestamp,
        last_seen: last_item.timestamp,
        metadata: %{
          success_rate: success_rate,
          avg_metrics: average_metrics(items)
        }
      }
    end)
  end

  defp classify_by_success_rate(rate) when rate >= 0.8, do: :beneficial
  defp classify_by_success_rate(rate) when rate >= 0.5, do: :neutral
  defp classify_by_success_rate(rate) when rate >= 0.2, do: :harmful
  defp classify_by_success_rate(_rate), do: :harmful

  defp average_metrics(items) do
    all_metrics =
      items
      |> Enum.flat_map(fn i -> Map.to_list(i.metrics) end)
      |> Enum.group_by(fn {k, _v} -> k end, fn {_k, v} -> v end)

    Map.new(all_metrics, fn {k, values} ->
      numeric_values = Enum.filter(values, &is_number/1)

      avg =
        if Enum.any?(numeric_values) do
          numeric_count = Enum.count(numeric_values)
          Enum.sum(numeric_values) / numeric_count
        else
          0
        end

      {k, avg}
    end)
  end

  # ============================================================================
  # Private Functions - Entropy Calculation
  # ============================================================================

  defp calculate_entropy(patterns) when patterns == %{}, do: 0.0

  defp calculate_entropy(patterns) do
    # Shannon entropy based on pattern distribution
    total = Enum.sum(Enum.map(patterns, fn {_id, p} -> p.occurrences end))

    if total == 0 do
      0.0
    else
      patterns
      |> Enum.map(fn {_id, p} ->
        prob = p.occurrences / total

        if prob > 0 do
          -prob * :math.log2(prob)
        else
          0
        end
      end)
      |> Enum.sum()
      |> then(&(&1 / :math.log2(max(map_size(patterns), 2))))
      |> min(1.0)
    end
  end

  defp entropy_status(entropy) when entropy < 0.3, do: :low
  defp entropy_status(entropy) when entropy < 0.6, do: :moderate
  defp entropy_status(entropy) when entropy < 0.8, do: :high
  defp entropy_status(_entropy), do: :critical

  # ============================================================================
  # Private Functions - Utilities
  # ============================================================================

  defp generate_interaction_id do
    "int_#{:erlang.unique_integer([:positive])}_#{System.system_time(:millisecond)}"
  end

  defp generate_pattern_id(type, agents) do
    agent_hash =
      agents
      |> Enum.join(",")
      |> then(&:crypto.hash(:sha256, &1))
      |> Base.encode16(case: :lower)
      |> String.slice(0, 8)

    "pat_#{type}_#{agent_hash}"
  end

  defp schedule_pattern_detection do
    Process.send_after(self(), :detect_patterns_periodic, @pattern_detection_window_ms)
  end
end
