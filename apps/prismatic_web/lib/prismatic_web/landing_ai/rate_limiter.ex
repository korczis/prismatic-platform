defmodule PrismaticWeb.LandingAI.RateLimiter do
  @moduledoc """
  Rate limiting for Landing AI assistant to prevent abuse and manage costs.

  Implements token bucket algorithm for fair rate limiting with automatic cleanup.

  ## Alpine-Mycelial Integration
  - **Telemetry**: Rate limit events for monitoring
  - **Cleanup**: Auto-cleanup of expired buckets (memory hygiene)
  """

  use GenServer

  alias Phoenix.LiveView.Socket

  require Logger

  @max_requests_per_minute 10
  @max_requests_per_hour 50
  @cleanup_interval to_timeout(minute: 5)

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Starts the rate limiter GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Checks if the session has exceeded rate limits.

  Returns `{:ok, socket}` if allowed, `{:error, :rate_limited, socket}` if blocked.

  ## Examples

      case RateLimiter.check_rate_limit(socket, session_id) do
        {:ok, socket} ->
          # Process request
        {:error, :rate_limited, socket} ->
          # Show rate limit error
      end
  """
  @spec check_rate_limit(Socket.t(), String.t()) ::
          {:ok, Socket.t()} | {:error, :rate_limited, Socket.t()}
  @spec check_rate_limit(term(), term()) :: term()
  def check_rate_limit(socket, session_id) do
    case GenServer.call(__MODULE__, {:check_limit, session_id}) do
      :allowed ->
        {:ok, socket}

      :rate_limited ->
        :telemetry.execute(
          [:prismatic_web, :landing_ai, :rate_limited],
          %{count: 1},
          %{session_id: session_id, timestamp: DateTime.truncate(DateTime.utc_now(), :second)}
        )

        socket_with_flash =
          Phoenix.LiveView.put_flash(
            socket,
            :error,
            "Příliš mnoho požadavků. Zkuste to prosím za chvíli."
          )

        {:error, :rate_limited, socket_with_flash}
    end
  end

  @doc """
  Resets rate limit counters for a session (admin use).
  """
  @spec reset_limit(String.t()) :: :ok
  def reset_limit(session_id) do
    GenServer.cast(__MODULE__, {:reset_limit, session_id})
  end

  @doc """
  Gets current rate limit status for a session (debugging).
  """
  @spec get_limit_status(String.t()) :: map()
  def get_limit_status(session_id) do
    GenServer.call(__MODULE__, {:get_status, session_id}, 30_000)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  @spec init(term()) :: {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(_opts) do
    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup_expired, @cleanup_interval)

    Logger.info("Landing AI Rate Limiter started",
      max_per_minute: @max_requests_per_minute,
      max_per_hour: @max_requests_per_hour
    )

    {:ok,
     %{
       # Map of session_id => %{minute: [...timestamps], hour: [...timestamps]}
       buckets: %{},
       started_at: DateTime.truncate(DateTime.utc_now(), :second)
     }}
  end

  @impl true
  @spec handle_call(term(), {pid(), term()}, term()) ::
          {:reply, term(), term()} | {:noreply, term()} | {:stop, term(), term(), term()}
  @impl true
  def handle_call({:check_limit, session_id}, _from, state) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    bucket = Map.get(state.buckets, session_id, %{minute: [], hour: []})

    # Filter timestamps within windows
    minute_timestamps = filter_recent(bucket.minute, now, 60)
    hour_timestamps = filter_recent(bucket.hour, now, 3600)

    cond do
      length(minute_timestamps) >= @max_requests_per_minute ->
        {:reply, :rate_limited, state}

      length(hour_timestamps) >= @max_requests_per_hour ->
        {:reply, :rate_limited, state}

      true ->
        # Record new request
        updated_bucket = %{
          minute: [now | minute_timestamps],
          hour: [now | hour_timestamps]
        }

        updated_state = put_in(state.buckets[session_id], updated_bucket)
        {:reply, :allowed, updated_state}
    end
  end

  @impl true
  def handle_call({:get_status, session_id}, _from, state) do
    bucket = Map.get(state.buckets, session_id, %{minute: [], hour: []})
    now = DateTime.truncate(DateTime.utc_now(), :second)

    status = %{
      session_id: session_id,
      requests_last_minute: length(filter_recent(bucket.minute, now, 60)),
      requests_last_hour: length(filter_recent(bucket.hour, now, 3600)),
      max_per_minute: @max_requests_per_minute,
      max_per_hour: @max_requests_per_hour,
      timestamp: now
    }

    {:reply, status, state}
  end

  @impl true
  @spec handle_cast(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_cast({:reset_limit, session_id}, state) do
    Logger.info("Rate limit reset for session", session_id: session_id)

    updated_state = %{state | buckets: Map.delete(state.buckets, session_id)}
    {:noreply, updated_state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:cleanup_expired, state) do
    # Schedule next cleanup
    Process.send_after(self(), :cleanup_expired, @cleanup_interval)

    now = DateTime.truncate(DateTime.utc_now(), :second)

    # Remove sessions with no recent activity (last hour)
    active_buckets =
      state.buckets
      |> Enum.filter(fn {_session_id, bucket} ->
        recent_hour = filter_recent(bucket.hour, now, 3600)
        length(recent_hour) > 0
      end)
      |> Map.new()

    removed_count = map_size(state.buckets) - map_size(active_buckets)

    if removed_count > 0 do
      Logger.debug("Rate limiter cleanup: removed #{removed_count} inactive sessions")
    end

    {:noreply, %{state | buckets: active_buckets}}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp filter_recent(timestamps, now, max_age_seconds) do
    cutoff = DateTime.add(now, -max_age_seconds, :second)

    Enum.filter(timestamps, fn ts ->
      DateTime.after?(ts, cutoff)
    end)
  end
end
