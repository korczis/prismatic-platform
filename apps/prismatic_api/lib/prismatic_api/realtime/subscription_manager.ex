defmodule PrismaticApi.Realtime.SubscriptionManager do
  @moduledoc """
  Manages WebSocket client subscriptions to topics and patterns.

  Provides:
  - Pattern-based subscription matching
  - Subscription lifecycle management
  - Subscription analytics

  ## Subscription Patterns

  Supports glob-style patterns:
  - `api:*` - Subscribe to all API events
  - `api:storage:*` - Subscribe to all storage events
  - `api:storage:get` - Subscribe to specific action
  - `system:*` - Subscribe to all system events

  ## Usage

      # Subscribe a process to a pattern
      SubscriptionManager.subscribe(self(), "api:storage:*")

      # Unsubscribe
      SubscriptionManager.unsubscribe(self(), "api:storage:*")

      # Get all subscribers for a topic
      SubscriptionManager.subscribers_for("api:storage:get")

      # Check if a pattern matches a topic
      SubscriptionManager.pattern_matches?("api:*", "api:storage:get")
  """

  use GenServer

  require Logger

  @type subscription :: %{
          pid: pid(),
          pattern: String.t(),
          subscribed_at: DateTime.t(),
          metadata: map()
        }

  # ETS table for subscription storage
  @ets_table :prismatic_api_subscriptions
  @pattern_ets_table :prismatic_api_subscription_patterns

  # Client API

  @doc """
  Starts the SubscriptionManager GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Subscribes a process to a topic pattern.

  ## Examples

      iex> subscribe(self(), "api:storage:*")
      :ok
  """
  @spec subscribe(pid(), String.t(), map()) :: :ok | {:error, term()}
  def subscribe(pid, pattern, metadata \\ %{}) do
    GenServer.call(__MODULE__, {:subscribe, pid, pattern, metadata}, 15_000)
  end

  @doc """
  Unsubscribes a process from a topic pattern.
  """
  @spec unsubscribe(pid(), String.t()) :: :ok
  def unsubscribe(pid, pattern) do
    GenServer.call(__MODULE__, {:unsubscribe, pid, pattern}, 15_000)
  end

  @doc """
  Unsubscribes a process from all patterns.
  """
  @spec unsubscribe_all(pid()) :: :ok
  def unsubscribe_all(pid) do
    GenServer.call(__MODULE__, {:unsubscribe_all, pid}, 15_000)
  end

  @doc """
  Returns all subscribers whose patterns match the given topic.

  ## Examples

      iex> subscribers_for("api:storage:get")
      [%{pid: #PID<0.123.0>, pattern: "api:*"}, ...]
  """
  @spec subscribers_for(String.t()) :: [subscription()]
  def subscribers_for(topic) do
    GenServer.call(__MODULE__, {:subscribers_for, topic}, 15_000)
  end

  @doc """
  Returns all subscriptions for a specific process.
  """
  @spec subscriptions_for(pid()) :: [subscription()]
  def subscriptions_for(pid) do
    GenServer.call(__MODULE__, {:subscriptions_for, pid}, 15_000)
  end

  @doc """
  Returns the total count of active subscriptions.
  """
  @spec subscription_count() :: non_neg_integer()
  def subscription_count do
    GenServer.call(__MODULE__, :subscription_count, 15_000)
  end

  @doc """
  Returns subscription analytics.
  """
  @spec analytics() :: map()
  def analytics do
    GenServer.call(__MODULE__, :analytics, 15_000)
  end

  @doc """
  Checks if a pattern matches a topic.

  ## Pattern Matching Rules

  - `*` matches any single segment
  - `**` matches any number of segments (not implemented yet)
  - Exact matches required for non-wildcard segments

  ## Examples

      iex> pattern_matches?("api:*", "api:storage")
      true

      iex> pattern_matches?("api:storage:*", "api:storage:get")
      true

      iex> pattern_matches?("api:storage", "api:auth")
      false
  """
  @spec pattern_matches?(String.t(), String.t()) :: boolean()
  def pattern_matches?(pattern, topic) do
    pattern_parts = String.split(pattern, ":")
    topic_parts = String.split(topic, ":")

    do_pattern_match(pattern_parts, topic_parts)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    # Create ETS tables for subscriptions
    :ets.new(@ets_table, [:bag, :named_table, :public, read_concurrency: true])
    :ets.new(@pattern_ets_table, [:bag, :named_table, :public, read_concurrency: true])

    # Track monitored processes
    state = %{
      monitors: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:subscribe, pid, pattern, metadata}, _from, state) do
    subscription = %{
      pid: pid,
      pattern: pattern,
      subscribed_at: DateTime.utc_now(),
      metadata: metadata
    }

    # Insert into ETS
    :ets.insert(@ets_table, {pid, subscription})
    :ets.insert(@pattern_ets_table, {pattern, pid})

    # Monitor the process if not already monitored
    state =
      if Map.has_key?(state.monitors, pid) do
        state
      else
        ref = Process.monitor(pid)
        put_in(state.monitors[pid], ref)
      end

    emit_subscription_telemetry(:subscribe, pattern, pid)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:unsubscribe, pid, pattern}, _from, state) do
    # Remove specific subscription
    subscriptions = :ets.lookup(@ets_table, pid)

    # Find and delete the exact matching subscription
    subscriptions
    |> Enum.filter(fn {_pid, sub} -> sub.pattern == pattern end)
    |> Enum.each(fn {pid, sub} ->
      # Delete the exact object (not partial match)
      :ets.delete_object(@ets_table, {pid, sub})
    end)

    :ets.delete_object(@pattern_ets_table, {pattern, pid})

    # Check if process still has subscriptions
    state =
      case :ets.lookup(@ets_table, pid) do
        [] ->
          # No more subscriptions, demonitor
          if ref = Map.get(state.monitors, pid) do
            Process.demonitor(ref, [:flush])
          end

          %{state | monitors: Map.delete(state.monitors, pid)}

        _ ->
          state
      end

    emit_subscription_telemetry(:unsubscribe, pattern, pid)

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:unsubscribe_all, pid}, _from, state) do
    # Get all subscriptions for this pid
    subscriptions = :ets.lookup(@ets_table, pid)

    # Remove from pattern table
    Enum.each(subscriptions, fn {_pid, sub} ->
      :ets.delete_object(@pattern_ets_table, {sub.pattern, pid})
    end)

    # Remove all subscriptions for this pid
    :ets.delete(@ets_table, pid)

    # Demonitor
    state =
      if ref = Map.get(state.monitors, pid) do
        Process.demonitor(ref, [:flush])
        %{state | monitors: Map.delete(state.monitors, pid)}
      else
        state
      end

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:subscribers_for, topic}, _from, state) do
    # Find all patterns that match this topic
    all_patterns =
      :ets.foldl(
        fn {pattern, _pid}, acc -> MapSet.put(acc, pattern) end,
        MapSet.new(),
        @pattern_ets_table
      )

    matching_patterns =
      all_patterns
      |> Enum.filter(fn pattern -> pattern_matches?(pattern, topic) end)

    # Get all subscribers for matching patterns
    subscribers =
      matching_patterns
      |> Enum.flat_map(fn pattern ->
        :ets.lookup(@pattern_ets_table, pattern)
        |> Enum.map(fn {_pattern, pid} ->
          case :ets.lookup(@ets_table, pid) do
            [{_pid, sub}] -> sub
            _ -> nil
          end
        end)
        |> Enum.reject(&is_nil/1)
      end)
      |> Enum.uniq_by(& &1.pid)

    {:reply, subscribers, state}
  end

  @impl true
  def handle_call({:subscriptions_for, pid}, _from, state) do
    subscriptions =
      :ets.lookup(@ets_table, pid)
      |> Enum.map(fn {_pid, sub} -> sub end)

    {:reply, subscriptions, state}
  end

  @impl true
  def handle_call(:subscription_count, _from, state) do
    count = :ets.info(@ets_table, :size)
    {:reply, count, state}
  end

  @impl true
  def handle_call(:analytics, _from, state) do
    # Gather analytics
    all_subs =
      :ets.foldl(
        fn {_pid, sub}, acc -> [sub | acc] end,
        [],
        @ets_table
      )

    by_pattern =
      all_subs
      |> Enum.group_by(& &1.pattern)
      |> Enum.map(fn {pattern, subs} -> {pattern, length(subs)} end)
      |> Map.new()

    analytics = %{
      total_subscriptions: length(all_subs),
      unique_subscribers: map_size(state.monitors),
      by_pattern: by_pattern,
      top_patterns:
        by_pattern
        |> Enum.sort_by(fn {_p, c} -> -c end)
        |> Enum.take(10)
    }

    {:reply, analytics, state}
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    # Process died, clean up its subscriptions
    GenServer.cast(self(), {:cleanup_pid, pid})

    {:noreply, %{state | monitors: Map.delete(state.monitors, pid)}}
  end

  @impl true
  def handle_cast({:cleanup_pid, pid}, state) do
    # Get all subscriptions for this pid
    subscriptions = :ets.lookup(@ets_table, pid)

    # Remove from pattern table
    Enum.each(subscriptions, fn {_pid, sub} ->
      :ets.delete_object(@pattern_ets_table, {sub.pattern, pid})
    end)

    # Remove all subscriptions for this pid
    :ets.delete(@ets_table, pid)

    Logger.debug("Cleaned up subscriptions for dead process: #{inspect(pid)}")

    {:noreply, state}
  end

  # Private functions

  defp do_pattern_match([], []), do: true
  defp do_pattern_match(["*"], _topic_rest), do: true

  defp do_pattern_match(["*" | pattern_rest], [_topic_head | topic_rest]),
    do: do_pattern_match(pattern_rest, topic_rest)

  defp do_pattern_match([head | pattern_rest], [head | topic_rest]),
    do: do_pattern_match(pattern_rest, topic_rest)

  defp do_pattern_match(_, _), do: false

  defp emit_subscription_telemetry(action, pattern, pid) do
    :telemetry.execute(
      [:prismatic_api, :realtime, :subscription],
      %{count: 1},
      %{action: action, pattern: pattern, pid: inspect(pid)}
    )
  end
end
