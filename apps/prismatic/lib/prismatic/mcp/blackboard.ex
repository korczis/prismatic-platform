defmodule Prismatic.MCP.Blackboard do
  @moduledoc """
  MCP Blackboard - Shared memory pattern for Claude instance coordination.

  Implements the Blackboard architectural pattern enabling multiple Claude Code instances
  to coordinate through shared data structures without direct coupling.

  ## Architecture

  - **ETS Storage**: In-memory data storage with concurrent read/write
  - **Frame-Based Organization**: Messages organized into logical frames (agents, tasks, coordination)
  - **TTL Support**: Automatic message expiration
  - **Priority Levels**: Critical, high, normal, low priorities
  - **Tag-Based Filtering**: Rich query capabilities with metadata tags

  ## Frames

  - `agents` - Agent coordination and status updates
  - `tasks` - Task delegation and work distribution
  - `coordination` - Inter-instance coordination messages
  - `shared_knowledge` - Shared data and insights
  - `artifacts` - Code artifacts and outputs
  - `chat` - Chat messages for UI visibility

  ## Examples

      # Put message on blackboard
      {:ok, _} = Blackboard.put("agents", "agent-123", %{
        status: "executing",
        progress: 0.45
      }, priority: :high, ttl: 60)

      # Get message
      {:ok, message} = Blackboard.get("agents", "agent-123")

      # Query with filters
      {:ok, messages} = Blackboard.query("agents",
        priority: :high,
        tags: ["critical"],
        limit: 10
      )
  """

  use GenServer
  require Logger

  @ets_table :mcp_blackboard
  @frames ["agents", "tasks", "coordination", "shared_knowledge", "artifacts", "chat"]
  @priorities [:critical, :high, :normal, :low]

  # Client API

  @doc """
  Start the Blackboard GenServer.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Put a message on the blackboard.

  ## Options

  - `:priority` - Message priority (default: `:normal`)
  - `:ttl` - Time-to-live in seconds (default: no expiration)
  - `:tags` - List of tags for filtering
  - `:metadata` - Additional metadata map

  ## Examples

      {:ok, message} = Blackboard.put("agents", "agent-123", %{status: "running"})
      {:ok, message} = Blackboard.put("tasks", "task-456", %{result: "success"},
        priority: :high,
        ttl: 300,
        tags: ["completed", "critical"]
      )
  """
  @spec put(frame :: String.t(), key :: String.t(), value :: map(), opts :: keyword()) ::
          {:ok, map()} | {:error, term()}
  def put(frame, key, value, opts \\ []) do
    GenServer.call(__MODULE__, {:put, frame, key, value, opts})
  end

  @doc """
  Get a message from the blackboard.

  Returns `{:error, :not_found}` if message doesn't exist or has expired.

  ## Examples

      {:ok, message} = Blackboard.get("agents", "agent-123")
      {:error, :not_found} = Blackboard.get("agents", "nonexistent")
  """
  @spec get(frame :: String.t(), key :: String.t()) :: {:ok, map()} | {:error, :not_found}
  def get(frame, key) do
    GenServer.call(__MODULE__, {:get, frame, key})
  end

  @doc """
  Query blackboard with filters.

  ## Options

  - `:priority` - Filter by priority level
  - `:tags` - Filter by tags (matches any)
  - `:since` - Filter by timestamp (ISO8601 string or DateTime)
  - `:limit` - Maximum results (default: 100)
  - `:order_by` - `:timestamp` (default) or `:priority`

  ## Examples

      # Get all high-priority messages in agents frame
      {:ok, messages} = Blackboard.query("agents", priority: :high)

      # Get recent critical messages
      {:ok, messages} = Blackboard.query("tasks",
        priority: :critical,
        since: "2025-10-10T00:00:00Z",
        limit: 50
      )

      # Get messages with specific tags
      {:ok, messages} = Blackboard.query("coordination",
        tags: ["leader-election", "urgent"]
      )
  """
  @spec query(frame :: String.t(), opts :: keyword()) :: {:ok, [map()]}
  def query(frame, opts \\ []) do
    GenServer.call(__MODULE__, {:query, frame, opts})
  end

  @doc """
  Delete a message from the blackboard.
  """
  @spec delete(frame :: String.t(), key :: String.t()) :: :ok
  def delete(frame, key) do
    GenServer.call(__MODULE__, {:delete, frame, key})
  end

  @doc """
  Clear all messages in a frame.
  """
  @spec clear_frame(frame :: String.t()) :: :ok
  def clear_frame(frame) do
    GenServer.call(__MODULE__, {:clear_frame, frame})
  end

  @doc """
  Get list of available frames.
  """
  @spec list_frames() :: [String.t()]
  def list_frames, do: @frames

  @doc """
  Get statistics for a frame.

  Returns:
  - Total message count
  - Message count by priority
  - Oldest/newest message timestamps
  """
  @spec frame_stats(frame :: String.t()) :: {:ok, map()}
  def frame_stats(frame) do
    GenServer.call(__MODULE__, {:frame_stats, frame})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    # ETS table should already exist (created in Application)
    # If not, create it here
    case :ets.whereis(@ets_table) do
      :undefined ->
        :ets.new(@ets_table, [
          :set,
          :named_table,
          :public,
          {:read_concurrency, true},
          {:write_concurrency, true}
        ])

      _ref ->
        Logger.info("MCP Blackboard using existing ETS table: #{@ets_table}")
    end

    # Start TTL cleanup process
    schedule_ttl_cleanup()

    Logger.info("MCP Blackboard started with frames: #{inspect(@frames)}")

    {:ok, %{started_at: DateTime.utc_now()}}
  end

  @impl true
  def handle_call({:put, frame, key, value, opts}, _from, state) do
    with :ok <- validate_frame(frame),
         :ok <- validate_value(value) do
      priority = Keyword.get(opts, :priority, :normal)
      ttl = Keyword.get(opts, :ttl)
      tags = Keyword.get(opts, :tags, [])
      metadata = Keyword.get(opts, :metadata, %{})

      message = %{
        frame: frame,
        key: key,
        value: value,
        priority: priority,
        tags: tags,
        metadata: metadata,
        timestamp: DateTime.utc_now(),
        expires_at: calculate_expiry(ttl)
      }

      full_key = {frame, key}
      :ets.insert(@ets_table, {full_key, message})

      # Broadcast event
      broadcast_event(:message_put, message)

      Logger.debug("Blackboard PUT: #{frame}/#{key} priority=#{priority}")

      {:reply, {:ok, message}, state}
    else
      {:error, reason} = error ->
        Logger.warning("Blackboard PUT failed: #{inspect(reason)}")
        {:reply, error, state}
    end
  end

  @impl true
  def handle_call({:get, frame, key}, _from, state) do
    full_key = {frame, key}

    case :ets.lookup(@ets_table, full_key) do
      [{^full_key, message}] ->
        if message_expired?(message) do
          :ets.delete(@ets_table, full_key)
          {:reply, {:error, :not_found}, state}
        else
          {:reply, {:ok, message}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:query, frame, opts}, _from, state) do
    messages =
      @ets_table
      |> :ets.match_object({{frame, :_}, :_})
      |> Enum.map(fn {{_frame, _key}, message} -> message end)
      |> Enum.reject(&message_expired?/1)
      |> apply_filters(opts)
      |> apply_sorting(opts)
      |> apply_limit(opts)

    {:reply, {:ok, messages}, state}
  end

  @impl true
  def handle_call({:delete, frame, key}, _from, state) do
    full_key = {frame, key}
    :ets.delete(@ets_table, full_key)

    Logger.debug("Blackboard DELETE: #{frame}/#{key}")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:clear_frame, frame}, _from, state) do
    count =
      @ets_table
      |> :ets.match_object({{frame, :_}, :_})
      |> Enum.each(fn {{f, k}, _msg} -> :ets.delete(@ets_table, {f, k}) end)
      |> length()

    Logger.info("Blackboard CLEAR: #{frame} (#{count} messages)")

    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:frame_stats, frame}, _from, state) do
    messages =
      @ets_table
      |> :ets.match_object({{frame, :_}, :_})
      |> Enum.map(fn {{_frame, _key}, message} -> message end)
      |> Enum.reject(&message_expired?/1)

    stats = %{
      total: length(messages),
      by_priority: count_by_priority(messages),
      oldest: get_oldest_timestamp(messages),
      newest: get_newest_timestamp(messages)
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_info(:ttl_cleanup, state) do
    # Clean up expired messages
    expired_entries =
      @ets_table
      |> :ets.match_object({:_, :_})
      |> Enum.filter(fn {{_frame, _key}, message} -> message_expired?(message) end)

    expired_count = length(expired_entries)

    # Delete expired entries
    Enum.each(expired_entries, fn {{frame, key}, _message} ->
      :ets.delete(@ets_table, {frame, key})
    end)

    if expired_count > 0 do
      Logger.debug("Blackboard TTL cleanup: removed #{expired_count} expired messages")
    end

    # Schedule next cleanup
    schedule_ttl_cleanup()

    {:noreply, state}
  end

  # Private Helpers

  defp validate_frame(frame) when frame in @frames, do: :ok
  defp validate_frame(_frame), do: {:error, :invalid_frame}

  defp validate_value(value) when is_map(value), do: :ok
  defp validate_value(_value), do: {:error, :value_must_be_map}

  defp calculate_expiry(nil), do: nil

  defp calculate_expiry(ttl_seconds) when is_integer(ttl_seconds) do
    DateTime.utc_now() |> DateTime.add(ttl_seconds, :second)
  end

  defp message_expired?(%{expires_at: nil}), do: false

  defp message_expired?(%{expires_at: expires_at}) do
    DateTime.compare(DateTime.utc_now(), expires_at) == :gt
  end

  defp apply_filters(messages, opts) do
    messages
    |> filter_by_priority(opts[:priority])
    |> filter_by_tags(opts[:tags])
    |> filter_by_since(opts[:since])
  end

  defp filter_by_priority(messages, nil), do: messages

  defp filter_by_priority(messages, priority) do
    Enum.filter(messages, fn msg -> msg.priority == priority end)
  end

  defp filter_by_tags(messages, nil), do: messages
  defp filter_by_tags(messages, []), do: messages

  defp filter_by_tags(messages, query_tags) do
    Enum.filter(messages, fn msg ->
      Enum.any?(query_tags, fn tag -> tag in msg.tags end)
    end)
  end

  defp filter_by_since(messages, nil), do: messages

  defp filter_by_since(messages, since) when is_binary(since) do
    case DateTime.from_iso8601(since) do
      {:ok, since_dt, _offset} -> filter_by_since(messages, since_dt)
      _ -> messages
    end
  end

  defp filter_by_since(messages, %DateTime{} = since_dt) do
    Enum.filter(messages, fn msg ->
      DateTime.compare(msg.timestamp, since_dt) != :lt
    end)
  end

  defp apply_sorting(messages, opts) do
    case opts[:order_by] do
      :priority -> sort_by_priority(messages)
      _ -> Enum.sort_by(messages, & &1.timestamp, {:desc, DateTime})
    end
  end

  defp sort_by_priority(messages) do
    priority_order = Enum.with_index(@priorities) |> Map.new()

    Enum.sort_by(messages, fn msg ->
      {Map.get(priority_order, msg.priority, 999), msg.timestamp}
    end)
  end

  defp apply_limit(messages, opts) do
    limit = opts[:limit] || 100
    Enum.take(messages, limit)
  end

  defp count_by_priority(messages) do
    Enum.frequencies_by(messages, & &1.priority)
  end

  defp get_oldest_timestamp([]), do: nil

  defp get_oldest_timestamp(messages) do
    messages |> Enum.min_by(& &1.timestamp, DateTime) |> Map.get(:timestamp)
  end

  defp get_newest_timestamp([]), do: nil

  defp get_newest_timestamp(messages) do
    messages |> Enum.max_by(& &1.timestamp, DateTime) |> Map.get(:timestamp)
  end

  defp schedule_ttl_cleanup do
    # Run cleanup every 60 seconds
    Process.send_after(self(), :ttl_cleanup, :timer.seconds(60))
  end

  defp broadcast_event(event_type, data) do
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "mcp:blackboard",
      {:blackboard_event, event_type, data}
    )

    # Publish to vector memory for indexing
    if event_type == :message_put do
      Prismatic.Search.Events.publish_mcp_blackboard_update(data)
    end
  end
end
