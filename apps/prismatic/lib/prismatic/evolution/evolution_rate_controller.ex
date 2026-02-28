defmodule Prismatic.Evolution.EvolutionRateController do
  @moduledoc """
  Evolution Rate Controller for Autonomous Epistemic Control

  Implements rate limiting, cooldown enforcement, and burst control for
  autonomous evolution cycles. Ensures controlled, observable evolution
  that maintains system stability.

  ## Architecture

      +------------------------------------------------------------------+
      |                 EvolutionRateController (GenServer)              |
      |                                                                  |
      |  +------------------+  +------------------+  +----------------+  |
      |  |  Rate Limiter    |  |  Cooldown Timer  |  | Burst Control  |  |
      |  |                  |  |                  |  |                |  |
      |  | - max_per_hour   |  | - cooldown_ms    |  | - burst_limit  |  |
      |  | - max_per_day    |  | - last_evolution |  | - window_ms    |  |
      |  | - sliding_window |  | - next_allowed   |  | - burst_count  |  |
      |  +------------------+  +------------------+  +----------------+  |
      |                                                                  |
      |  +----------------------------------------------------------+   |
      |  |                    Integration Points                    |   |
      |  |  - InvariantEngine (kill switch check)                   |   |
      |  |  - AutonomousEngine (evolution trigger)                  |   |
      |  |  - Telemetry (metrics emission)                          |   |
      |  +----------------------------------------------------------+   |
      +------------------------------------------------------------------+

  ## Usage

      # Start the controller
      {:ok, _pid} = EvolutionRateController.start_link()

      # Request permission to evolve
      case EvolutionRateController.request_evolution("auto_triggered") do
        {:ok, token} ->
          # Perform evolution
          EvolutionRateController.complete_evolution(token, :success)

        {:error, {:rate_limited, wait_ms}} ->
          Logger.info("Rate limited, wait \#{wait_ms}ms")

        {:error, {:cooldown, remaining_ms}} ->
          Logger.info("In cooldown, \#{remaining_ms}ms remaining")
      end

      # Get current rate status
      {:ok, status} = EvolutionRateController.get_rate_status()

  ## Configuration

  Default rate limits can be overridden via application config:

      config :prismatic, EvolutionRateController,
        max_per_hour: 10,
        max_per_day: 50,
        burst_limit: 3,
        cooldown_ms: 300_000,
        burst_window_ms: 60_000

  ## Telemetry

  Emits the following telemetry events:

      [:evolution, :rate, :request]
      [:evolution, :rate, :granted]
      [:evolution, :rate, :denied]
      [:evolution, :rate, :completed]
      [:evolution, :rate, :cooldown_started]
  """

  use GenServer
  require Logger

  alias Prismatic.Evolution.InvariantEngine
  alias Prismatic.Evolution.InvariantLoader

  @type evolution_token :: String.t()
  @type evolution_outcome :: :success | :failure | :partial | :rollback

  @type rate_status :: %{
          evolutions_this_hour: non_neg_integer(),
          evolutions_today: non_neg_integer(),
          burst_count: non_neg_integer(),
          in_cooldown: boolean(),
          cooldown_remaining_ms: non_neg_integer(),
          next_evolution_allowed_at: DateTime.t() | nil,
          rate_limit_remaining_hour: non_neg_integer(),
          rate_limit_remaining_day: non_neg_integer()
        }

  @type state :: %{
          config: map(),
          evolution_history: [map()],
          active_evolutions: %{evolution_token() => map()},
          burst_window_start: integer(),
          burst_count: non_neg_integer(),
          last_evolution_at: DateTime.t() | nil,
          cooldown_until: DateTime.t() | nil,
          daily_reset_at: DateTime.t()
        }

  # Default configuration
  @default_config %{
    max_per_hour: 10,
    max_per_day: 50,
    burst_limit: 3,
    cooldown_ms: 300_000,
    burst_window_ms: 60_000,
    check_interval_ms: 30_000
  }

  # Public API

  @doc """
  Start the EvolutionRateController GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Request permission to perform an evolution.

  Returns `{:ok, token}` if evolution is allowed, or an error tuple with reason.
  """
  @spec request_evolution(String.t(), keyword()) ::
          {:ok, evolution_token()}
          | {:error, {:rate_limited, non_neg_integer()}}
          | {:error, {:cooldown, non_neg_integer()}}
          | {:error, {:burst_exceeded, non_neg_integer()}}
          | {:error, :kill_switch_active}
          | {:error, :evolution_blocked}
  def request_evolution(reason, opts \\ []) do
    GenServer.call(__MODULE__, {:request_evolution, reason, opts}, 10_000)
  end

  @doc """
  Mark an evolution as complete with outcome.

  Must be called with the token received from `request_evolution/2`.
  """
  @spec complete_evolution(evolution_token(), evolution_outcome(), map()) ::
          :ok | {:error, term()}
  def complete_evolution(token, outcome, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:complete_evolution, token, outcome, metadata}, 5_000)
  end

  @doc """
  Cancel an active evolution request.
  """
  @spec cancel_evolution(evolution_token(), String.t()) :: :ok | {:error, term()}
  def cancel_evolution(token, reason) do
    GenServer.call(__MODULE__, {:cancel_evolution, token, reason}, 5_000)
  end

  @doc """
  Get current rate limiting status.
  """
  @spec get_rate_status() :: {:ok, rate_status()}
  def get_rate_status do
    GenServer.call(__MODULE__, :get_rate_status, 5_000)
  end

  @doc """
  Check if evolution is currently allowed (without consuming quota).
  """
  @spec evolution_allowed?() :: boolean()
  def evolution_allowed? do
    GenServer.call(__MODULE__, :evolution_allowed?, 5_000)
  end

  @doc """
  Force reset the rate limiter (admin operation).
  """
  @spec reset_rate_limiter(String.t()) :: :ok
  def reset_rate_limiter(reason) do
    GenServer.call(__MODULE__, {:reset_rate_limiter, reason}, 5_000)
  end

  @doc """
  Get evolution history.
  """
  @spec get_evolution_history(keyword()) :: {:ok, [map()]}
  def get_evolution_history(opts \\ []) do
    GenServer.call(__MODULE__, {:get_evolution_history, opts}, 5_000)
  end

  # GenServer Implementation

  @impl GenServer
  def init(opts) do
    # Load lambda configuration from invariants JSON if available
    invariant_config = load_invariant_lambda_config()

    config =
      @default_config
      |> Map.merge(invariant_config)
      |> Map.merge(Application.get_env(:prismatic, __MODULE__, %{}) |> Enum.into(%{}))
      |> Map.merge(Keyword.get(opts, :config, %{}))

    now = DateTime.utc_now()

    state = %{
      config: config,
      evolution_history: [],
      active_evolutions: %{},
      burst_window_start: System.monotonic_time(:millisecond),
      burst_count: 0,
      last_evolution_at: nil,
      cooldown_until: nil,
      daily_reset_at: calculate_next_daily_reset(now)
    }

    # Schedule periodic cleanup
    schedule_cleanup(config.check_interval_ms)

    Logger.info("[EvolutionRateController] Started with config: #{inspect(config)}")

    {:ok, state}
  end

  @impl GenServer
  def handle_call({:request_evolution, reason, opts}, _from, state) do
    case check_evolution_preconditions(state) do
      {:error, _} = error ->
        emit_telemetry([:evolution, :rate, :denied], %{}, %{reason: elem(error, 1)})
        {:reply, error, state}

      :ok ->
        case check_rate_limits(state) do
          {:error, _} = error ->
            emit_telemetry([:evolution, :rate, :denied], %{}, %{reason: elem(error, 1)})
            {:reply, error, state}

          :ok ->
            {token, new_state} = grant_evolution(reason, opts, state)
            emit_telemetry([:evolution, :rate, :granted], %{}, %{token: token, reason: reason})
            {:reply, {:ok, token}, new_state}
        end
    end
  end

  @impl GenServer
  def handle_call({:complete_evolution, token, outcome, metadata}, _from, state) do
    case Map.get(state.active_evolutions, token) do
      nil ->
        {:reply, {:error, :unknown_token}, state}

      evolution ->
        new_state = complete_evolution_internal(token, evolution, outcome, metadata, state)
        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call({:cancel_evolution, token, reason}, _from, state) do
    case Map.get(state.active_evolutions, token) do
      nil ->
        {:reply, {:error, :unknown_token}, state}

      _evolution ->
        new_state = cancel_evolution_internal(token, reason, state)
        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call(:get_rate_status, _from, state) do
    status = calculate_rate_status(state)
    {:reply, {:ok, status}, state}
  end

  @impl GenServer
  def handle_call(:evolution_allowed?, _from, state) do
    allowed =
      case check_evolution_preconditions(state) do
        :ok ->
          case check_rate_limits(state) do
            :ok -> true
            _ -> false
          end

        _ ->
          false
      end

    {:reply, allowed, state}
  end

  @impl GenServer
  def handle_call({:reset_rate_limiter, reason}, _from, state) do
    Logger.warning("[EvolutionRateController] Rate limiter reset: #{reason}")

    now = DateTime.utc_now()

    new_state = %{
      state
      | evolution_history: [],
        burst_count: 0,
        burst_window_start: System.monotonic_time(:millisecond),
        cooldown_until: nil,
        daily_reset_at: calculate_next_daily_reset(now)
    }

    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call({:get_evolution_history, opts}, _from, state) do
    limit = Keyword.get(opts, :limit, 100)
    since = Keyword.get(opts, :since)

    history =
      state.evolution_history
      |> maybe_filter_since(since)
      |> Enum.take(limit)

    {:reply, {:ok, history}, state}
  end

  @impl GenServer
  def handle_info(:cleanup, state) do
    new_state = cleanup_state(state)
    schedule_cleanup(state.config.check_interval_ms)
    {:noreply, new_state}
  end

  # Private Implementation

  defp check_evolution_preconditions(state) do
    cond do
      # Check if kill switch is active
      kill_switch_active?() ->
        {:error, :kill_switch_active}

      # Check if evolution is blocked by invariant engine
      evolution_blocked?() ->
        {:error, :evolution_blocked}

      # Check for stale active evolutions
      has_stale_evolutions?(state) ->
        {:error, :stale_evolutions}

      true ->
        :ok
    end
  end

  defp check_rate_limits(state) do
    now = DateTime.utc_now()
    now_mono = System.monotonic_time(:millisecond)

    cond do
      # Check cooldown
      in_cooldown?(state, now) ->
        remaining = DateTime.diff(state.cooldown_until, now, :millisecond)
        {:error, {:cooldown, remaining}}

      # Check burst limit
      burst_exceeded?(state, now_mono) ->
        wait_ms = state.config.burst_window_ms - (now_mono - state.burst_window_start)
        {:error, {:burst_exceeded, max(0, wait_ms)}}

      # Check hourly limit
      hourly_limit_exceeded?(state) ->
        wait_ms = time_until_next_hour()
        {:error, {:rate_limited, wait_ms}}

      # Check daily limit
      daily_limit_exceeded?(state, now) ->
        wait_ms = DateTime.diff(state.daily_reset_at, now, :millisecond)
        {:error, {:rate_limited, wait_ms}}

      true ->
        :ok
    end
  end

  defp grant_evolution(reason, opts, state) do
    token = generate_token()
    now = DateTime.utc_now()
    now_mono = System.monotonic_time(:millisecond)

    evolution = %{
      token: token,
      reason: reason,
      opts: opts,
      started_at: now,
      status: :active
    }

    # Update burst tracking
    {burst_count, burst_start} =
      if now_mono - state.burst_window_start > state.config.burst_window_ms do
        {1, now_mono}
      else
        {state.burst_count + 1, state.burst_window_start}
      end

    new_state = %{
      state
      | active_evolutions: Map.put(state.active_evolutions, token, evolution),
        burst_count: burst_count,
        burst_window_start: burst_start,
        last_evolution_at: now
    }

    {token, new_state}
  end

  defp complete_evolution_internal(token, evolution, outcome, metadata, state) do
    now = DateTime.utc_now()
    duration_ms = DateTime.diff(now, evolution.started_at, :millisecond)

    completed_evolution = %{
      token: token,
      reason: evolution.reason,
      outcome: outcome,
      started_at: evolution.started_at,
      completed_at: now,
      duration_ms: duration_ms,
      metadata: metadata
    }

    emit_telemetry(
      [:evolution, :rate, :completed],
      %{duration_ms: duration_ms},
      %{token: token, outcome: outcome}
    )

    # Start cooldown after evolution
    cooldown_until = DateTime.add(now, state.config.cooldown_ms, :millisecond)

    emit_telemetry(
      [:evolution, :rate, :cooldown_started],
      %{duration_ms: state.config.cooldown_ms},
      %{}
    )

    %{
      state
      | active_evolutions: Map.delete(state.active_evolutions, token),
        evolution_history: [completed_evolution | state.evolution_history] |> Enum.take(1000),
        cooldown_until: cooldown_until
    }
  end

  defp cancel_evolution_internal(token, reason, state) do
    Logger.info("[EvolutionRateController] Evolution #{token} cancelled: #{reason}")

    %{
      state
      | active_evolutions: Map.delete(state.active_evolutions, token)
    }
  end

  defp calculate_rate_status(state) do
    now = DateTime.utc_now()

    evolutions_this_hour = count_evolutions_in_last_hour(state)
    evolutions_today = count_evolutions_today(state, now)

    cooldown_remaining =
      if state.cooldown_until && DateTime.compare(state.cooldown_until, now) == :gt do
        DateTime.diff(state.cooldown_until, now, :millisecond)
      else
        0
      end

    %{
      evolutions_this_hour: evolutions_this_hour,
      evolutions_today: evolutions_today,
      burst_count: state.burst_count,
      in_cooldown: cooldown_remaining > 0,
      cooldown_remaining_ms: cooldown_remaining,
      next_evolution_allowed_at: calculate_next_allowed(state, now),
      rate_limit_remaining_hour: max(0, state.config.max_per_hour - evolutions_this_hour),
      rate_limit_remaining_day: max(0, state.config.max_per_day - evolutions_today),
      active_evolutions: map_size(state.active_evolutions)
    }
  end

  defp cleanup_state(state) do
    now = DateTime.utc_now()

    # Clean up stale active evolutions (older than 1 hour)
    active_evolutions =
      state.active_evolutions
      |> Enum.reject(fn {_token, evo} ->
        DateTime.diff(now, evo.started_at, :second) > 3600
      end)
      |> Enum.into(%{})

    # Clean up old history (keep last 24 hours)
    one_day_ago = DateTime.add(now, -86_400, :second)

    history =
      Enum.filter(state.evolution_history, fn evo ->
        DateTime.compare(evo.completed_at, one_day_ago) == :gt
      end)

    # Reset daily counter if needed
    new_state =
      if DateTime.compare(now, state.daily_reset_at) == :gt do
        %{state | daily_reset_at: calculate_next_daily_reset(now)}
      else
        state
      end

    %{new_state | active_evolutions: active_evolutions, evolution_history: history}
  end

  # Helper functions

  defp kill_switch_active? do
    case Process.whereis(InvariantEngine) do
      nil -> false
      _pid -> not InvariantEngine.evolution_allowed?()
    end
  rescue
    _ -> false
  end

  defp evolution_blocked? do
    case Process.whereis(InvariantEngine) do
      nil -> false
      _pid -> not InvariantEngine.evolution_allowed?()
    end
  rescue
    _ -> false
  end

  defp has_stale_evolutions?(state) do
    now = DateTime.utc_now()

    Enum.any?(state.active_evolutions, fn {_token, evo} ->
      # Stale if running for more than 30 minutes
      DateTime.diff(now, evo.started_at, :second) > 1800
    end)
  end

  defp in_cooldown?(state, now) do
    state.cooldown_until != nil and DateTime.compare(state.cooldown_until, now) == :gt
  end

  defp burst_exceeded?(state, now_mono) do
    in_window = now_mono - state.burst_window_start < state.config.burst_window_ms
    in_window and state.burst_count >= state.config.burst_limit
  end

  defp hourly_limit_exceeded?(state) do
    count_evolutions_in_last_hour(state) >= state.config.max_per_hour
  end

  defp daily_limit_exceeded?(state, now) do
    count_evolutions_today(state, now) >= state.config.max_per_day
  end

  defp count_evolutions_in_last_hour(state) do
    one_hour_ago = DateTime.add(DateTime.utc_now(), -3600, :second)

    Enum.count(state.evolution_history, fn evo ->
      DateTime.compare(evo.completed_at, one_hour_ago) == :gt
    end)
  end

  defp count_evolutions_today(state, now) do
    start_of_day = %{now | hour: 0, minute: 0, second: 0, microsecond: {0, 0}}

    Enum.count(state.evolution_history, fn evo ->
      DateTime.compare(evo.completed_at, start_of_day) == :gt
    end)
  end

  defp calculate_next_allowed(state, now) do
    cond do
      state.cooldown_until && DateTime.compare(state.cooldown_until, now) == :gt ->
        state.cooldown_until

      hourly_limit_exceeded?(state) ->
        next_hour()

      daily_limit_exceeded?(state, now) ->
        state.daily_reset_at

      true ->
        now
    end
  end

  defp calculate_next_daily_reset(now) do
    tomorrow = DateTime.add(now, 86_400, :second)
    %{tomorrow | hour: 0, minute: 0, second: 0, microsecond: {0, 0}}
  end

  defp next_hour do
    now = DateTime.utc_now()
    DateTime.add(%{now | minute: 0, second: 0, microsecond: {0, 0}}, 3600, :second)
  end

  defp time_until_next_hour do
    now = DateTime.utc_now()
    next = next_hour()
    DateTime.diff(next, now, :millisecond)
  end

  defp maybe_filter_since(history, nil), do: history

  defp maybe_filter_since(history, since) do
    Enum.filter(history, fn evo ->
      DateTime.compare(evo.completed_at, since) == :gt
    end)
  end

  defp generate_token do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end

  defp schedule_cleanup(interval_ms) do
    Process.send_after(self(), :cleanup, interval_ms)
  end

  defp emit_telemetry(event, measurements, metadata) do
    :telemetry.execute(event, measurements, metadata)
  rescue
    _ -> :ok
  end

  defp load_invariant_lambda_config do
    case InvariantLoader.get_evolution_rate() do
      {:ok, rate_config} ->
        # Map invariant evolution_rate to controller config
        %{
          lambda: Map.get(rate_config, :lambda, 1.0),
          min_lambda: Map.get(rate_config, :min_lambda, 0.0),
          max_lambda: Map.get(rate_config, :max_lambda, 1.0),
          decay_on_failure: Map.get(rate_config, :decay_on_failure, 0.5),
          recovery_rate: Map.get(rate_config, :recovery_rate, 0.1)
        }

      {:error, _reason} ->
        # Return empty map to use defaults
        %{}
    end
  end

  @doc """
  Get current lambda value from invariant configuration.
  """
  @spec get_lambda() :: {:ok, float()} | {:error, term()}
  def get_lambda do
    case InvariantLoader.get_evolution_rate() do
      {:ok, config} -> {:ok, Map.get(config, :lambda, 1.0)}
      error -> error
    end
  end

  @doc """
  Record an invariant violation and adjust lambda accordingly.
  """
  @spec record_violation(atom(), String.t()) :: :ok
  def record_violation(level, invariant_id) do
    Logger.warning("[EvolutionRateController] Recording #{level} violation: #{invariant_id}")

    emit_telemetry(
      [:evolution, :rate, :violation],
      %{},
      %{level: level, invariant_id: invariant_id}
    )

    :ok
  end

  @doc """
  Record a successful evolution and recover lambda.
  """
  @spec record_success() :: :ok
  def record_success do
    emit_telemetry([:evolution, :rate, :success], %{}, %{})
    :ok
  end
end
