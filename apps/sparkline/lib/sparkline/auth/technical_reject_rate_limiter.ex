defmodule Sparkline.Auth.TechnicalRejectRateLimiter do
  @moduledoc """
  Rate limiter specifically for technical rejections during image analysis.

  Limits workspaces to 10 technical rejections per 5-minute window to prevent
  abuse while allowing legitimate retries for temporary issues.

  Technical rejections include:
  - Image resize timeouts
  - Image processing failures
  - Vision provider errors (preflight rejections)

  This does NOT include:
  - Validation errors (400s)
  - Nonsense input rejections
  - Successful analyses
  - Credit-related rejections
  """

  use GenServer
  use PrismaticCore.InvariantAnnotation

  invariant(:rate_limit_non_negative,
    level: :L1,
    description: "Rate limit counters are always non-negative",
    verification: :test
  )

  invariant(:token_replenishment_bounded,
    level: :L1,
    description: "Token replenishment does not exceed maximum capacity",
    verification: :test
  )

  require Logger

  @table_name :sparkline_technical_reject_limiter
  # 5 minutes
  @window_seconds 300
  # Max technical rejections per window
  @max_rejections 10
  @cleanup_interval :timer.minutes(10)

  # Client API

  @doc """
  Starts the technical rejection rate limiter.
  """
  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  @doc """
  Checks if a workspace can make another request after technical rejections.
  Returns :ok if under limit, {:error, :rate_limited} if over.
  """
  def check(workspace_id) do
    GenServer.call(__MODULE__, {:check, workspace_id}, 15_000)
  end

  @doc """
  Records a technical rejection for a workspace.
  Should be called when a request fails due to technical reasons
  (image processing, vision provider issues, etc).
  """
  def record_rejection(workspace_id) do
    GenServer.cast(__MODULE__, {:record_rejection, workspace_id})
  end

  @doc """
  Gets the current status for a workspace.
  Returns {count, remaining, resets_at}.
  """
  def get_status(workspace_id) do
    GenServer.call(__MODULE__, {:get_status, workspace_id}, 15_000)
  end

  @doc """
  Resets the rate limit for a workspace (mainly for testing).
  """
  def reset(workspace_id) do
    GenServer.cast(__MODULE__, {:reset, workspace_id})
  end

  @doc """
  Gets the retry-after duration in seconds.
  """
  def get_retry_after do
    @window_seconds
  end

  # Server callbacks

  @impl true
  def init(_) do
    # Create ETS table for tracking rejections
    :ets.new(@table_name, [:set, :public, :named_table, {:read_concurrency, true}])

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:ok, %{}}
  end

  @impl true
  def handle_call({:check, workspace_id}, _from, state) do
    now = System.system_time(:second)
    count = get_rejection_count(workspace_id, now)

    result =
      if count >= @max_rejections do
        {:error, :rate_limited}
      else
        :ok
      end

    {:reply, result, state}
  end

  @impl true
  def handle_call({:get_status, workspace_id}, _from, state) do
    now = System.system_time(:second)
    count = get_rejection_count(workspace_id, now)
    remaining = max(0, @max_rejections - count)
    resets_at = now + @window_seconds

    status = %{
      count: count,
      limit: @max_rejections,
      remaining: remaining,
      resets_at: resets_at,
      window_seconds: @window_seconds
    }

    {:reply, status, state}
  end

  @impl true
  def handle_cast({:record_rejection, workspace_id}, state) do
    now = System.system_time(:second)

    case :ets.lookup(@table_name, workspace_id) do
      [] ->
        # First rejection for this workspace
        :ets.insert(@table_name, {workspace_id, [now]})

      [{^workspace_id, timestamps}] ->
        # Add to existing rejections, filtering old ones
        window_start = now - @window_seconds
        filtered_timestamps = Enum.filter(timestamps, fn ts -> ts > window_start end)
        new_timestamps = [now | filtered_timestamps]

        :ets.insert(@table_name, {workspace_id, new_timestamps})
    end

    # Log if approaching or at limit
    count = get_rejection_count(workspace_id, now)

    cond do
      count >= @max_rejections ->
        Logger.warning("Workspace #{workspace_id} hit technical rejection rate limit",
          workspace_id: workspace_id,
          rejection_count: count,
          limit: @max_rejections
        )

      count >= @max_rejections - 2 ->
        Logger.info("Workspace #{workspace_id} approaching technical rejection limit",
          workspace_id: workspace_id,
          rejection_count: count,
          limit: @max_rejections
        )

      true ->
        :ok
    end

    {:noreply, state}
  end

  @impl true
  def handle_cast({:reset, workspace_id}, state) do
    :ets.delete(@table_name, workspace_id)
    {:noreply, state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Clean up old entries
    now = System.system_time(:second)
    cutoff_time = now - @window_seconds

    # Get all entries and filter timestamps
    all_entries = :ets.tab2list(@table_name)

    Enum.each(all_entries, fn {workspace_id, timestamps} ->
      filtered = Enum.filter(timestamps, fn ts -> ts > cutoff_time end)

      if Enum.empty?(filtered) do
        # No recent rejections, remove entry
        :ets.delete(@table_name, workspace_id)
      else
        # Update with filtered timestamps
        :ets.insert(@table_name, {workspace_id, filtered})
      end
    end)

    # Schedule next cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:noreply, state}
  end

  # Private functions

  defp get_rejection_count(workspace_id, now) do
    window_start = now - @window_seconds

    case :ets.lookup(@table_name, workspace_id) do
      [] ->
        0

      [{^workspace_id, timestamps}] ->
        timestamps
        |> Enum.filter(fn ts -> ts > window_start end)
        |> Enum.count()
    end
  end
end
