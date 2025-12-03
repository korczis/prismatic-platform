defmodule Prismatic.Consciousness.ModalitySandboxing do
  @moduledoc """
  PROTOCOL 3: MODALITY SANDBOXING - Emotional Boundary Enforcement

  Enforces strict boundaries between emotional/social modalities and logical reasoning
  to prevent emotional cascade failures from contaminating rational analysis.

  This protocol prevents the platform's emotional intelligence from overwhelming
  its logical reasoning capabilities, maintaining clean separation between
  affect and cognition.

  ## Protection Mechanisms

  - **Emotional Contagion Limiting**: Prevent emotional states from spreading uncontrolled
  - **Modality Isolation Gates**: Enforce boundaries between reasoning modalities
  - **Sentiment Overflow Protection**: Cap emotional intensity in reasoning chains
  - **Empathy Circuit Breakers**: Prevent excessive empathetic resonance
  - **Social Feedback Loop Breaking**: Stop viral social reasoning cascades

  ## Tactical Deployment

      # Enable modality sandboxing
      ModalitySandboxing.enable()

      # Check if emotion crosses modality boundary
      ModalitySandboxing.check_modality_crossing(emotion, target_modality)

      # Monitor emotional contamination
      ModalitySandboxing.monitor_contamination()
  """

  use GenServer
  require Logger

  @max_emotional_intensity 0.75
  @modality_isolation_threshold 0.5
  @emotional_decay_rate 0.1
  # 5 seconds
  @contagion_cooldown 5_000

  @modalities [
    :logical_reasoning,
    :emotional_processing,
    :social_understanding,
    :creative_ideation,
    :analytical_calculation,
    :ethical_deliberation,
    :strategic_planning
  ]

  defmodule State do
    @moduledoc false
    defstruct [
      :enabled,
      :modality_states,
      :emotional_intensities,
      :empathy_depths,
      :contagion_timestamps,
      :contamination_events,
      :boundary_violations
    ]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @spec enable() :: term()
  def enable do
    GenServer.call(__MODULE__, :enable, 30_000)
  end

  @spec disable() :: term()
  def disable do
    GenServer.call(__MODULE__, :disable, 30_000)
  end

  @doc """
  Check if an emotional state can cross into a target modality.

  Returns:
  - {:ok, :allowed} - Modality crossing is safe
  - {:ok, :dampened, intensity} - Allowed but intensity reduced
  - {:error, :boundary_violation} - Crossing would violate isolation
  - {:error, :emotional_overflow} - Emotion too intense for target modality
  - {:error, :contagion_cooldown} - Source modality in cooldown
  """
  @spec check_modality_crossing(term(), term(), term(), term()) :: term()
  def check_modality_crossing(emotion, source_modality, target_modality, opts \\ []) do
    GenServer.call(
      __MODULE__,
      {:check_modality_crossing, emotion, source_modality, target_modality, opts}
    )
  end

  @doc """
  Track an emotional state within a modality.
  """
  @spec track_emotion(term(), term(), term()) :: term()
  def track_emotion(modality, emotion, intensity) do
    GenServer.cast(__MODULE__, {:track_emotion, modality, emotion, intensity})
  end

  @doc """
  Monitor emotional contamination across modalities.
  """
  @spec monitor_contamination() :: term()
  def monitor_contamination do
    GenServer.call(__MODULE__, :monitor_contamination, 30_000)
  end

  @doc """
  Get modality sandboxing statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  @doc """
  Reset modality state (emotional purge).
  """
  @spec reset_modality(term()) :: term()
  def reset_modality(modality) do
    GenServer.cast(__MODULE__, {:reset_modality, modality})
  end

  @doc """
  Emergency isolation - seal all modality boundaries.
  """
  @spec emergency_isolate() :: term()
  def emergency_isolate do
    GenServer.call(__MODULE__, :emergency_isolate, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("[ModalitySandboxing] Initializing emotional boundary enforcement")

    # Initialize all modalities with neutral state
    modality_states =
      @modalities
      |> Enum.map(fn modality -> {modality, :neutral} end)
      |> Map.new()

    emotional_intensities =
      @modalities
      |> Enum.map(fn modality -> {modality, 0.0} end)
      |> Map.new()

    state = %State{
      enabled: true,
      modality_states: modality_states,
      emotional_intensities: emotional_intensities,
      empathy_depths: %{},
      contagion_timestamps: %{},
      contamination_events: [],
      boundary_violations: 0
    }

    # Schedule periodic emotional decay
    schedule_emotional_decay()

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:enable, _from, state) do
    Logger.info("[ModalitySandboxing] Protection ENABLED")
    {:reply, :ok, %{state | enabled: true}}
  end

  @impl true
  def handle_call(:disable, _from, state) do
    Logger.warning("[ModalitySandboxing] Protection DISABLED - emotional contamination may occur")
    {:reply, :ok, %{state | enabled: false}}
  end

  @impl true
  def handle_call({:check_modality_crossing, emotion, source, target, opts}, _from, state) do
    if state.enabled do
      intensity = Keyword.get(opts, :intensity, 0.5)

      source_intensity = Map.get(state.emotional_intensities, source, 0.0)
      target_intensity = Map.get(state.emotional_intensities, target, 0.0)

      cond do
        # Check if source is in contagion cooldown
        in_contagion_cooldown?(state, source) ->
          Logger.warning("[ModalitySandboxing] Contagion cooldown active for: #{source}")
          {:reply, {:error, :contagion_cooldown}, state}

        # Check if emotion is too intense for target modality
        intensity > @max_emotional_intensity ->
          Logger.warning(
            "[ModalitySandboxing] Emotional overflow blocked: #{emotion} (#{intensity})"
          )

          new_state = %{state | boundary_violations: state.boundary_violations + 1}
          {:reply, {:error, :emotional_overflow}, new_state}

        # Check if crossing would violate isolation threshold
        source_intensity + target_intensity > @modality_isolation_threshold ->
          Logger.warning("[ModalitySandboxing] Boundary violation: #{source} -> #{target}")
          new_state = %{state | boundary_violations: state.boundary_violations + 1}
          {:reply, {:error, :boundary_violation}, new_state}

        # Check if target modality should be emotionally isolated
        emotionally_isolated_modality?(target) and intensity > 0.3 ->
          # Allow but dampen intensity
          dampened_intensity = intensity * 0.5

          Logger.info(
            "[ModalitySandboxing] Dampening emotion: #{emotion} #{intensity} -> #{dampened_intensity}"
          )

          {:reply, {:ok, :dampened, dampened_intensity}, state}

        # Crossing is safe
        true ->
          {:reply, {:ok, :allowed}, state}
      end
    else
      {:reply, {:ok, :allowed}, state}
    end
  end

  @impl true
  def handle_call(:monitor_contamination, _from, state) do
    # Calculate cross-modality emotional contamination
    contamination_score = calculate_contamination_score(state)

    isolated_modalities =
      @modalities
      |> Enum.filter(&emotionally_isolated_modality?/1)
      |> Enum.map(fn mod -> {mod, Map.get(state.emotional_intensities, mod, 0.0)} end)
      |> Enum.filter(fn {_mod, intensity} -> intensity > 0.3 end)

    status =
      cond do
        contamination_score > 0.7 -> :critical
        contamination_score > 0.5 -> :warning
        contamination_score > 0.3 -> :elevated
        true -> :normal
      end

    result = %{
      contamination_score: Float.round(contamination_score, 4),
      status: status,
      contaminated_isolated_modalities: isolated_modalities,
      boundary_violations: state.boundary_violations,
      active_contagion_cooldowns: count_active_cooldowns(state),
      max_emotional_intensity: @max_emotional_intensity,
      recent_contamination_events: Enum.take(state.contamination_events, 10)
    }

    {:reply, result, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      enabled: state.enabled,
      modalities_tracked: length(@modalities),
      boundary_violations: state.boundary_violations,
      contamination_events: length(state.contamination_events),
      active_contagion_cooldowns: count_active_cooldowns(state),
      emotional_intensities: state.emotional_intensities,
      max_emotional_intensity: @max_emotional_intensity,
      modality_isolation_threshold: @modality_isolation_threshold
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:emergency_isolate, _from, state) do
    Logger.warning("[ModalitySandboxing] EMERGENCY ISOLATION - sealing all modality boundaries")

    # Reset all emotional intensities
    new_intensities =
      @modalities
      |> Enum.map(fn modality -> {modality, 0.0} end)
      |> Map.new()

    # Set all modalities to contagion cooldown
    now = System.monotonic_time(:millisecond)

    new_contagion_timestamps =
      @modalities
      |> Enum.map(fn modality -> {modality, now} end)
      |> Map.new()

    new_state = %{
      state
      | emotional_intensities: new_intensities,
        contagion_timestamps: new_contagion_timestamps,
        empathy_depths: %{}
    }

    {:reply, :ok, new_state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:track_emotion, modality, emotion, intensity}, state) do
    # Update emotional intensity for modality
    current_intensity = Map.get(state.emotional_intensities, modality, 0.0)
    new_intensity = min(intensity, @max_emotional_intensity)

    new_intensities = Map.put(state.emotional_intensities, modality, new_intensity)

    # Track contamination event if intensity increased significantly
    new_contamination_events =
      if new_intensity > current_intensity + 0.2 do
        event = %{
          modality: modality,
          emotion: emotion,
          intensity: new_intensity,
          timestamp: System.monotonic_time(:millisecond)
        }

        [event | state.contamination_events] |> Enum.take(100)
      else
        state.contamination_events
      end

    # Set contagion cooldown if intensity is high
    new_contagion_timestamps =
      if new_intensity > 0.6 do
        Map.put(state.contagion_timestamps, modality, System.monotonic_time(:millisecond))
      else
        state.contagion_timestamps
      end

    new_state = %{
      state
      | emotional_intensities: new_intensities,
        contamination_events: new_contamination_events,
        contagion_timestamps: new_contagion_timestamps
    }

    {:noreply, new_state}
  end

  @impl true
  def handle_cast({:reset_modality, modality}, state) do
    Logger.info("[ModalitySandboxing] Resetting modality: #{modality}")

    new_state = %{
      state
      | emotional_intensities: Map.put(state.emotional_intensities, modality, 0.0),
        empathy_depths: Map.delete(state.empathy_depths, modality),
        contagion_timestamps: Map.delete(state.contagion_timestamps, modality)
    }

    {:noreply, new_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:decay_emotions, state) do
    # Apply exponential decay to all emotional intensities
    new_intensities =
      state.emotional_intensities
      |> Enum.map(fn {modality, intensity} ->
        decayed = max(0.0, intensity - @emotional_decay_rate)
        {modality, decayed}
      end)
      |> Map.new()

    new_state = %{state | emotional_intensities: new_intensities}

    schedule_emotional_decay()
    {:noreply, new_state}
  end

  ## Private Functions

  defp schedule_emotional_decay do
    # Decay every second
    Process.send_after(self(), :decay_emotions, 1_000)
  end

  defp emotionally_isolated_modality?(modality) do
    modality in [:logical_reasoning, :analytical_calculation, :strategic_planning]
  end

  defp in_contagion_cooldown?(state, modality) do
    case Map.get(state.contagion_timestamps, modality) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @contagion_cooldown
    end
  end

  defp count_active_cooldowns(state) do
    now = System.monotonic_time(:millisecond)

    state.contagion_timestamps
    |> Enum.count(fn {_modality, timestamp} ->
      now - timestamp < @contagion_cooldown
    end)
  end

  defp calculate_contamination_score(state) do
    # Calculate how much emotional content has leaked into isolated modalities
    isolated_modalities = Enum.filter(@modalities, &emotionally_isolated_modality?/1)

    if Enum.empty?(isolated_modalities) do
      0.0
    else
      total_contamination =
        isolated_modalities
        |> Enum.map(fn mod -> Map.get(state.emotional_intensities, mod, 0.0) end)
        |> Enum.sum()

      total_contamination / length(isolated_modalities)
    end
  end
end
