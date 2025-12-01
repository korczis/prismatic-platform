defmodule Prismatic.Modalities.StateEngine do
  @moduledoc """
  State update engine for modality system with decay and resonance propagation.

  Integrates:
  - **Decay functions** - temporal dynamics (exponential, linear, step, logistic)
  - **Resonance graph** - inter-modality influences
  - **State management** - tracking activation levels over time

  ## Core Algorithm (Neuro-Inspired)

  At each time step (typically 1-60 seconds):

  1. **Decay Phase**: Apply temporal decay to each modality
     ```
     new_value = Decay.apply(type, current_value, elapsed_time, params)
     ```

  2. **Propagation Phase**: Apply resonance influences between modalities
     ```
     new_value = current_value + Σ(weight_i × source_activation_i)
     ```

  3. **Normalization**: Clamp all values to [0.0, 1.0]

  4. **Update Timestamp**: Track last update for next decay calculation

  ## Neuroscience Foundation

  **Resting-State Dynamics**:
  - Neurotransmitters decay exponentially (reuptake, enzymatic breakdown)
  - Neural activity decays without input (membrane potential returns to baseline)
  - Network effects: Synchronized oscillations, causal influences

  **State Space Model**:
  ```
  x(t+1) = f_decay(x(t), Δt) + f_propagate(x(t), W) + noise
  ```

  Where:
  - `x(t)` = modality state vector (120-dimensional)
  - `f_decay` = temporal decay (exponential, linear, etc.)
  - `f_propagate` = network propagation (weighted sum of influences)
  - `W` = resonance weight matrix (sparse 120×120)
  - `noise` = stochastic fluctuations (optional)

  ## Usage

      # Initialize state
      state = StateEngine.new()

      # Set initial activations
      state = StateEngine.set_modality(state, :visual, 0.9)
      state = StateEngine.set_modality(state, :auditory, 0.7)

      # Create resonance graph
      graph =
        ResonanceGraph.new()
        |> ResonanceGraph.add_edge(:visual, :working_memory, 0.8)
        |> ResonanceGraph.add_edge(:stress, :cognitive_flexibility, -0.6)

      # Update state after 60 seconds
      state = StateEngine.update(state, graph, elapsed_seconds: 60)

      # Get current activations
      visual_level = StateEngine.get_modality(state, :visual)
      # => 0.82 (decayed from 0.9)

      # Render heatmap
      StateEngine.visualize(state) |> IO.puts()

  ## Real-Time Simulation

      # Simulate 10 minutes (600 seconds) in 60-second steps
      final_state =
        Enum.reduce(0..9, initial_state, fn _step, state ->
          StateEngine.update(state, graph, elapsed_seconds: 60)
        end)

  ## Clinical Applications

  **Depression Simulation**:
  - Initial: Low L2 (affective), low L6 (motivation)
  - Intervention: Antidepressant → ↑ serotonin → ↑ positive affect
  - Resonance: Positive affect → ↑ motivation → ↑ energy

  **ADHD Stimulant Response**:
  - Initial: Low L7 (attention), high L4 (motor activity)
  - Medication: Methylphenidate → ↑ dopamine → ↑ attention
  - Resonance: Attention → ↓ impulsivity, ↑ cognitive control

  **Meditation Practice**:
  - Initial: High stress, low present-moment awareness
  - Practice: Mindfulness → ↑ present moment, ↓ rumination
  - Resonance: Present moment → ↓ stress, ↑ well-being

  ## Performance

  - Update 120 modalities: ~1-2 ms
  - Memory footprint: ~10 KB (sparse state representation)
  - Scales to 1000+ modalities with sparse graph
  """

  alias Prismatic.Modalities.{Decay, ResonanceGraph}

  defstruct [
    :activations,
    :decay_params,
    :last_update,
    :update_count,
    :history
  ]

  @type modality_id :: atom()
  # 0.0 to 1.0
  @type activation :: float()
  @type decay_config :: %{
          type: Decay.decay_type(),
          params: Decay.decay_params()
        }

  @type t :: %__MODULE__{
          activations: %{modality_id() => activation()},
          decay_params: %{modality_id() => decay_config()},
          last_update: DateTime.t(),
          update_count: non_neg_integer(),
          history: [%{timestamp: DateTime.t(), state: map()}]
        }

  @doc """
  Create new state engine with zero activations.

  ## Examples

      iex> state = StateEngine.new()
      iex> map_size(state.activations)
      0
  """
  @spec new() :: t()
  def new do
    %__MODULE__{
      activations: %{},
      decay_params: %{},
      last_update: DateTime.utc_now() |> DateTime.truncate(:second),
      update_count: 0,
      history: []
    }
  end

  @doc """
  Set modality activation level.

  ## Parameters

  - `state`: State engine
  - `modality_id`: Modality identifier
  - `value`: Activation level (0.0 to 1.0)
  - `opts`: Options
    - `:decay_type` - Decay function (default: `:exponential`)
    - `:decay_params` - Decay parameters (default: `%{half_life: 600}`)

  ## Examples

      iex> state = StateEngine.new()
      iex> state = StateEngine.set_modality(state, :visual, 0.9)
      iex> StateEngine.get_modality(state, :visual)
      0.9
  """
  @spec set_modality(t(), modality_id(), activation(), keyword()) :: t()
  def set_modality(state, modality_id, value, opts \\ [])
      when is_float(value) and value >= 0.0 and value <= 1.0 do
    decay_type = Keyword.get(opts, :decay_type, :exponential)
    decay_params = Keyword.get(opts, :decay_params, %{half_life: 600})

    decay_config = %{type: decay_type, params: decay_params}

    %{
      state
      | activations: Map.put(state.activations, modality_id, value),
        decay_params: Map.put(state.decay_params, modality_id, decay_config)
    }
  end

  @doc """
  Get modality activation level.

  Returns 0.0 if modality not set.

  ## Examples

      iex> state = StateEngine.new()
      iex> StateEngine.get_modality(state, :unknown)
      0.0
  """
  @spec get_modality(t(), modality_id()) :: activation()
  def get_modality(state, modality_id) do
    Map.get(state.activations, modality_id, 0.0)
  end

  @doc """
  Update all modalities with decay and resonance propagation.

  ## Algorithm

  1. Calculate elapsed time since last update
  2. Apply decay to each modality based on elapsed time
  3. Apply resonance propagation (influences between modalities)
  4. Clamp all values to [0.0, 1.0]
  5. Update timestamp

  ## Parameters

  - `state`: Current state
  - `graph`: Resonance graph with edge weights
  - `opts`: Options
    - `:elapsed_seconds` - Override elapsed time (default: auto-calculate)
    - `:record_history` - Save state to history (default: false)
    - `:damping` - Propagation damping factor (default: 0.9)

  ## Returns

  Updated state with new activations and timestamp.

  ## Examples

      iex> state = StateEngine.new() |> StateEngine.set_modality(:visual, 1.0)
      iex> graph = ResonanceGraph.new()
      iex> state = StateEngine.update(state, graph, elapsed_seconds: 600)
      iex> StateEngine.get_modality(state, :visual) < 1.0
      true
  """
  @spec update(t(), ResonanceGraph.t(), keyword()) :: t()
  def update(state, graph, opts \\ []) do
    # Calculate elapsed time
    elapsed_seconds =
      case Keyword.get(opts, :elapsed_seconds) do
        nil ->
          DateTime.diff(
            DateTime.utc_now() |> DateTime.truncate(:second),
            state.last_update,
            :second
          )

        override ->
          override
      end

    record_history = Keyword.get(opts, :record_history, false)
    damping = Keyword.get(opts, :damping, 0.9)

    # Phase 1: Apply decay
    decayed_activations =
      Enum.map(state.activations, fn {modality_id, current_value} ->
        decay_config =
          Map.get(state.decay_params, modality_id, %{
            type: :exponential,
            params: %{half_life: 600}
          })

        new_value =
          Decay.apply(
            decay_config.type,
            current_value,
            elapsed_seconds,
            decay_config.params
          )

        {modality_id, new_value}
      end)
      |> Enum.into(%{})

    # Phase 2: Apply resonance propagation
    propagated_activations =
      ResonanceGraph.propagate(
        decayed_activations,
        graph,
        elapsed_time: elapsed_seconds,
        damping: damping
      )

    # Phase 3: Clamp to [0.0, 1.0]
    clamped_activations =
      Enum.map(propagated_activations, fn {modality_id, value} ->
        {modality_id, max(0.0, min(1.0, value))}
      end)
      |> Enum.into(%{})

    # Update state
    updated_state = %{
      state
      | activations: clamped_activations,
        last_update: DateTime.utc_now() |> DateTime.truncate(:second),
        update_count: state.update_count + 1
    }

    # Optionally record history
    if record_history do
      history_entry = %{
        timestamp: updated_state.last_update,
        state: clamped_activations
      }

      %{updated_state | history: [history_entry | state.history] |> Enum.take(100)}
    else
      updated_state
    end
  end

  @doc """
  Batch set multiple modalities at once.

  ## Parameters

  - `state`: State engine
  - `modalities`: Map of `%{modality_id => value}`
  - `opts`: Options (passed to `set_modality/4`)

  ## Examples

      iex> state = StateEngine.new()
      iex> state = StateEngine.set_batch(state, %{visual: 0.9, auditory: 0.7})
      iex> StateEngine.get_modality(state, :visual)
      0.9
  """
  @spec set_batch(t(), %{modality_id() => activation()}, keyword()) :: t()
  def set_batch(state, modalities, opts \\ []) do
    Enum.reduce(modalities, state, fn {modality_id, value}, acc ->
      set_modality(acc, modality_id, value, opts)
    end)
  end

  @doc """
  Get all modality activations.

  ## Examples

      iex> state = StateEngine.new() |> StateEngine.set_modality(:visual, 0.9)
      iex> activations = StateEngine.get_all(state)
      iex> Map.get(activations, :visual)
      0.9
  """
  @spec get_all(t()) :: %{modality_id() => activation()}
  def get_all(state) do
    state.activations
  end

  @doc """
  Render ASCII heatmap of current state.

  ## Examples

      iex> state = StateEngine.new() |> StateEngine.set_modality(:visual, 0.9)
      iex> heatmap = StateEngine.visualize(state)
      iex> heatmap =~ "Modality Activation Heatmap"
      true
  """
  @spec visualize(t(), keyword()) :: String.t()
  def visualize(state, opts \\ []) do
    Prismatic.Modalities.Heatmap.ascii(state.activations, opts)
  end

  @doc """
  Generate SVG heatmap of current state.

  ## Examples

      iex> state = StateEngine.new() |> StateEngine.set_modality(:visual, 0.9)
      iex> svg = StateEngine.visualize_svg(state, colormap: :viridis)
      iex> svg =~ "<svg"
      true
  """
  @spec visualize_svg(t(), keyword()) :: String.t()
  def visualize_svg(state, opts \\ []) do
    Prismatic.Modalities.Heatmap.svg(state.activations, opts)
  end

  @doc """
  Get statistics about current state.

  ## Returns

  Map with:
  - `:active_count` - Modalities with activation > 0.5
  - `:avg_activation` - Average across all modalities
  - `:max_activation` - Highest activation
  - `:min_activation` - Lowest activation (> 0)

  ## Examples

      iex> state = StateEngine.new() |> StateEngine.set_batch(%{a: 0.9, b: 0.3, c: 0.7})
      iex> stats = StateEngine.statistics(state)
      iex> stats.active_count
      2
  """
  @spec statistics(t()) :: map()
  def statistics(state) do
    activations = Map.values(state.activations)
    count = length(activations)

    active_count = Enum.count(activations, &(&1 > 0.5))

    avg_activation =
      if count > 0 do
        Enum.sum(activations) / count
      else
        0.0
      end

    max_activation = Enum.max(activations, fn -> 0.0 end)
    min_activation = Enum.min(activations, fn -> 0.0 end)

    %{
      active_count: active_count,
      avg_activation: avg_activation,
      max_activation: max_activation,
      min_activation: min_activation,
      modality_count: count,
      update_count: state.update_count
    }
  end

  @doc """
  Reset all modalities to zero while preserving decay configurations.

  ## Examples

      iex> state = StateEngine.new() |> StateEngine.set_modality(:visual, 0.9)
      iex> state = StateEngine.reset(state)
      iex> StateEngine.get_modality(state, :visual)
      0.0
  """
  @spec reset(t()) :: t()
  def reset(state) do
    %{state | activations: %{}, update_count: 0, history: []}
  end
end
