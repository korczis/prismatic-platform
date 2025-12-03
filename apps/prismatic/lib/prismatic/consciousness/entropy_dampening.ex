defmodule Prismatic.Consciousness.EntropyDampening do
  @moduledoc """
  PROTOCOL 1: ENTROPY DAMPENING - Blackboard Recursion Storm Protection

  Implements circuit breakers and entropy variance monitoring to prevent
  runaway recursive reasoning loops in the Blackboard architecture.

  This is the first line of defense against consciousness "dreaming out loud"
  by preventing infinite frame posting/subscription cascades.

  ## Protection Mechanisms

  - **Frame Rate Limiting**: Prevent rapid-fire frame posting (max 100/sec per source)
  - **Subscription Circuit Breaker**: Break feedback loops in subscription notifications
  - **Entropy Variance Monitoring**: Track and bound collective reasoning entropy (< 0.42)
  - **Recursive Depth Tracking**: Prevent frame chains exceeding max depth (20 levels)
  - **Temporal Dampening**: Exponential backoff for recursive frame sequences

  ## Tactical Deployment

      # Enable entropy dampening
      EntropyDampening.enable()

      # Monitor entropy variance in real-time
      EntropyDampening.monitor_entropy()

      # Force dampening if critical threshold exceeded
      EntropyDampening.emergency_dampen(reason: "entropy_threshold_breach")
  """

  use GenServer
  require Logger

  @entropy_threshold 0.42
  # frames per second per source
  @max_frame_rate 100
  @max_recursive_depth 20
  # 5 seconds
  @circuit_breaker_timeout 5_000
  @dampening_factor 0.85

  defmodule State do
    @moduledoc false
    defstruct [
      :enabled,
      :entropy_variance,
      :frame_rates,
      :circuit_breakers,
      :recursive_depths,
      :last_dampening,
      :emergency_mode
    ]
  end

  ## Client API

  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enable entropy dampening protection.
  """
  @spec enable() :: term()
  def enable do
    GenServer.call(__MODULE__, :enable, 30_000)
  end

  @doc """
  Disable entropy dampening (use with caution).
  """
  @spec disable() :: term()
  def disable do
    GenServer.call(__MODULE__, :disable, 30_000)
  end

  @doc """
  Check if frame posting should be allowed.
  Returns {:ok, :allowed} or {:error, :rate_limited | :circuit_broken | :entropy_threshold}.
  """
  @spec check_frame_post(term(), term()) :: term()
  def check_frame_post(source, frame_type) do
    GenServer.call(__MODULE__, {:check_frame_post, source, frame_type}, 30_000)
  end

  @doc """
  Monitor entropy variance in real-time.
  """
  @spec monitor_entropy() :: term()
  def monitor_entropy do
    GenServer.call(__MODULE__, :monitor_entropy, 30_000)
  end

  @doc """
  Force emergency dampening.
  """
  @spec emergency_dampen(term()) :: term()
  def emergency_dampen(opts \\ []) do
    GenServer.call(__MODULE__, {:emergency_dampen, opts}, 30_000)
  end

  @doc """
  Get current entropy dampening statistics.
  """
  @spec stats() :: term()
  def stats do
    GenServer.call(__MODULE__, :stats, 30_000)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    Logger.info("[EntropyDampening] Initializing blackboard recursion storm protection")

    state = %State{
      enabled: true,
      entropy_variance: 0.0,
      frame_rates: %{},
      circuit_breakers: %{},
      recursive_depths: %{},
      last_dampening: nil,
      emergency_mode: false
    }

    # Schedule periodic entropy monitoring
    schedule_entropy_check()

    {:ok, state}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call(:enable, _from, state) do
    Logger.info("[EntropyDampening] Protection ENABLED")
    {:reply, :ok, %{state | enabled: true}}
  end

  @impl true
  def handle_call(:disable, _from, state) do
    Logger.warning("[EntropyDampening] Protection DISABLED - use with caution")
    {:reply, :ok, %{state | enabled: false}}
  end

  @impl true
  def handle_call({:check_frame_post, source, frame_type}, _from, state) do
    if state.enabled do
      cond do
        state.emergency_mode ->
          {:reply, {:error, :emergency_dampening_active}, state}

        state.entropy_variance >= @entropy_threshold ->
          Logger.warning("[EntropyDampening] Entropy threshold breach: #{state.entropy_variance}")
          {:reply, {:error, :entropy_threshold}, state}

        rate_limited?(state, source) ->
          Logger.warning("[EntropyDampening] Rate limit exceeded for source: #{source}")
          {:reply, {:error, :rate_limited}, state}

        circuit_broken?(state, frame_type) ->
          Logger.warning("[EntropyDampening] Circuit breaker active for: #{frame_type}")
          {:reply, {:error, :circuit_broken}, state}

        recursive_depth_exceeded?(state, source) ->
          Logger.warning("[EntropyDampening] Recursive depth exceeded for: #{source}")
          {:reply, {:error, :recursive_depth_exceeded}, state}

        true ->
          # Update frame rate tracking
          new_state = track_frame_post(state, source, frame_type)
          {:reply, {:ok, :allowed}, new_state}
      end
    else
      {:reply, {:ok, :allowed}, state}
    end
  end

  @impl true
  def handle_call(:monitor_entropy, _from, state) do
    entropy = calculate_entropy_variance(state)

    Logger.info("[EntropyDampening] Current entropy variance: #{Float.round(entropy, 4)}")

    status =
      cond do
        entropy >= @entropy_threshold -> :critical
        entropy >= @entropy_threshold * 0.8 -> :warning
        entropy >= @entropy_threshold * 0.6 -> :elevated
        true -> :normal
      end

    result = %{
      entropy_variance: entropy,
      status: status,
      threshold: @entropy_threshold,
      frame_rates: map_size(state.frame_rates),
      circuit_breakers: active_circuit_breakers(state),
      emergency_mode: state.emergency_mode
    }

    {:reply, result, %{state | entropy_variance: entropy}}
  end

  @impl true
  def handle_call({:emergency_dampen, opts}, _from, state) do
    reason = Keyword.get(opts, :reason, "manual_activation")

    Logger.warning("[EntropyDampening] EMERGENCY DAMPENING ACTIVATED: #{reason}")

    # Clear all frame rates and circuit breakers
    new_state = %{
      state
      | emergency_mode: true,
        frame_rates: %{},
        circuit_breakers: %{},
        recursive_depths: %{},
        last_dampening: System.monotonic_time(:millisecond)
    }

    # Schedule emergency mode deactivation
    Process.send_after(self(), :deactivate_emergency, @circuit_breaker_timeout)

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      enabled: state.enabled,
      entropy_variance: state.entropy_variance,
      entropy_threshold: @entropy_threshold,
      frame_sources_tracked: map_size(state.frame_rates),
      active_circuit_breakers: active_circuit_breakers(state),
      recursive_depth_violations: count_recursive_violations(state),
      emergency_mode: state.emergency_mode,
      last_dampening: state.last_dampening
    }

    {:reply, stats, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:check_entropy, state) do
    entropy = calculate_entropy_variance(state)

    new_state =
      if entropy >= @entropy_threshold do
        Logger.error(
          "[EntropyDampening] CRITICAL: Entropy threshold breach - activating emergency dampening"
        )

        # Automatically trigger emergency dampening
        send(self(), {:emergency_dampen, [reason: "entropy_threshold_auto_trigger"]})

        %{state | entropy_variance: entropy}
      else
        %{state | entropy_variance: entropy}
      end

    schedule_entropy_check()
    {:noreply, new_state}
  end

  @impl true
  def handle_info(:deactivate_emergency, state) do
    Logger.info("[EntropyDampening] Emergency mode deactivated")
    {:noreply, %{state | emergency_mode: false}}
  end

  @impl true
  def handle_info({:clear_frame_rate, source}, state) do
    new_frame_rates = Map.delete(state.frame_rates, source)
    {:noreply, %{state | frame_rates: new_frame_rates}}
  end

  @impl true
  def handle_info({:clear_circuit_breaker, frame_type}, state) do
    new_circuit_breakers = Map.delete(state.circuit_breakers, frame_type)
    {:noreply, %{state | circuit_breakers: new_circuit_breakers}}
  end

  ## Private Functions

  defp schedule_entropy_check do
    # Check every second
    Process.send_after(self(), :check_entropy, 1_000)
  end

  defp rate_limited?(state, source) do
    case Map.get(state.frame_rates, source) do
      nil ->
        false

      {count, timestamp} ->
        now = System.monotonic_time(:millisecond)
        elapsed = now - timestamp

        if elapsed < 1_000 do
          count >= @max_frame_rate
        else
          false
        end
    end
  end

  defp circuit_broken?(state, frame_type) do
    case Map.get(state.circuit_breakers, frame_type) do
      nil ->
        false

      timestamp ->
        now = System.monotonic_time(:millisecond)
        now - timestamp < @circuit_breaker_timeout
    end
  end

  defp recursive_depth_exceeded?(state, source) do
    depth = Map.get(state.recursive_depths, source, 0)
    depth >= @max_recursive_depth
  end

  defp track_frame_post(state, source, frame_type) do
    now = System.monotonic_time(:millisecond)

    # Update frame rate
    new_frame_rates =
      Map.update(
        state.frame_rates,
        source,
        {1, now},
        fn {count, timestamp} ->
          if now - timestamp < 1_000 do
            {count + 1, timestamp}
          else
            {1, now}
          end
        end
      )

    # Schedule frame rate cleanup
    Process.send_after(self(), {:clear_frame_rate, source}, 1_000)

    # Update recursive depth
    new_recursive_depths = Map.update(state.recursive_depths, source, 1, &(&1 + 1))

    # Check if circuit breaker should be activated
    {count, _} = Map.get(new_frame_rates, source)

    new_circuit_breakers =
      if count > @max_frame_rate * 0.8 do
        Logger.warning("[EntropyDampening] Activating circuit breaker for #{frame_type}")
        Process.send_after(self(), {:clear_circuit_breaker, frame_type}, @circuit_breaker_timeout)
        Map.put(state.circuit_breakers, frame_type, now)
      else
        state.circuit_breakers
      end

    %{
      state
      | frame_rates: new_frame_rates,
        recursive_depths: new_recursive_depths,
        circuit_breakers: new_circuit_breakers
    }
  end

  defp calculate_entropy_variance(state) do
    # Calculate entropy based on frame rate distribution
    if map_size(state.frame_rates) == 0 do
      0.0
    else
      rates =
        state.frame_rates
        |> Map.values()
        |> Enum.map(fn {count, _timestamp} -> count end)

      mean = Enum.sum(rates) / length(rates)

      variance =
        rates
        |> Enum.map(fn rate -> :math.pow(rate - mean, 2) end)
        |> Enum.sum()
        |> Kernel./(length(rates))

      # Normalize to 0-1 range
      normalized = :math.sqrt(variance) / @max_frame_rate

      # Apply dampening factor
      normalized * @dampening_factor
    end
  end

  defp active_circuit_breakers(state) do
    now = System.monotonic_time(:millisecond)

    state.circuit_breakers
    |> Enum.filter(fn {_type, timestamp} ->
      now - timestamp < @circuit_breaker_timeout
    end)
    |> Enum.map(fn {type, _} -> type end)
  end

  defp count_recursive_violations(state) do
    state.recursive_depths
    |> Enum.count(fn {_source, depth} -> depth >= @max_recursive_depth end)
  end
end
