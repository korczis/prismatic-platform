defmodule Prismatic.VisitorIntelligence.Broadway.DeadLetterQueue do
  @moduledoc """
  Dead letter queue for failed Broadway messages.

  Stores failed messages for later inspection and potential retry.
  """

  use GenServer
  require Logger

  @table_name :hawkeye_dlq
  @max_entries 1_000
  @cleanup_interval :timer.hours(1)

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Pushes a failed message to the dead letter queue.
  """
  def push(message, error) do
    GenServer.cast(__MODULE__, {:push, message, error})
  end

  @doc """
  Lists recent failed messages.
  """
  def list(limit \\ 10) do
    GenServer.call(__MODULE__, {:list, limit})
  end

  @doc """
  Gets statistics about the dead letter queue.
  """
  def stats do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Clears all messages from the dead letter queue.
  """
  def clear do
    GenServer.call(__MODULE__, :clear)
  end

  @doc """
  Starts the dead letter queue process.
  """
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(_opts) do
    # Create ETS table for storing failed messages
    table = :ets.new(@table_name, [
      :set,
      :private,
      :named_table,
      {:read_concurrency, false},
      {:write_concurrency, false}
    ])

    # Schedule periodic cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    state = %{
      table: table,
      total_count: 0,
      error_counts: %{}
    }

    Logger.info("Dead letter queue initialized")

    {:ok, state}
  end

  @impl true
  def handle_cast({:push, message, error}, state) do
    # Create entry
    entry = %{
      id: generate_id(),
      message: message,
      error: format_error(error),
      timestamp: DateTime.utc_now(),
      event_id: message[:event_id],
      session_id: message[:session_id]
    }

    # Store in ETS
    :ets.insert(state.table, {entry.id, entry})

    # Update statistics
    error_type = classify_error(error)
    new_state = %{state |
      total_count: state.total_count + 1,
      error_counts: Map.update(state.error_counts, error_type, 1, &(&1 + 1))
    }

    # Emit telemetry
    :telemetry.execute(
      [:hawkeye, :dlq, :message, :pushed],
      %{count: 1},
      %{error_type: error_type}
    )

    # Log warning for investigation
    Logger.warning("Message sent to DLQ",
      event_id: entry.event_id,
      error: inspect(error)
    )

    # Enforce max size
    if :ets.info(state.table, :size) > @max_entries do
      cleanup_oldest(state.table)
    end

    {:noreply, new_state}
  end

  @impl true
  def handle_call({:list, limit}, _from, state) do
    entries =
      state.table
      |> :ets.tab2list()
      |> Enum.map(fn {_id, entry} -> entry end)
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})
      |> Enum.take(limit)

    {:reply, entries, state}
  end

  @impl true
  def handle_call(:stats, _from, state) do
    stats = %{
      total_count: state.total_count,
      current_size: :ets.info(state.table, :size),
      error_breakdown: state.error_counts,
      oldest_entry: get_oldest_timestamp(state.table),
      newest_entry: get_newest_timestamp(state.table)
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call(:clear, _from, state) do
    :ets.delete_all_objects(state.table)

    new_state = %{state |
      total_count: 0,
      error_counts: %{}
    }

    Logger.info("Dead letter queue cleared")

    {:reply, :ok, new_state}
  end

  @impl true
  def handle_info(:cleanup, state) do
    # Remove entries older than 24 hours
    cutoff = DateTime.add(DateTime.utc_now(), -24 * 3600, :second)

    deleted =
      :ets.foldl(fn {id, entry}, acc ->
        if DateTime.compare(entry.timestamp, cutoff) == :lt do
          :ets.delete(state.table, id)
          acc + 1
        else
          acc
        end
      end, 0, state.table)

    if deleted > 0 do
      Logger.info("Cleaned up #{deleted} old DLQ entries")
    end

    # Schedule next cleanup
    Process.send_after(self(), :cleanup, @cleanup_interval)

    {:noreply, state}
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp generate_id do
    "dlq_" <> Base.encode32(:crypto.strong_rand_bytes(12), padding: false, case: :lower)
  end

  defp format_error({:error, reason}), do: inspect(reason)
  defp format_error({:exception, exception}) do
    Exception.format(:error, exception)
  end
  defp format_error(error), do: inspect(error)

  defp classify_error({:error, :validation_failed}), do: :validation
  defp classify_error({:error, :enrichment_failed}), do: :enrichment
  defp classify_error({:error, :circuit_open}), do: :circuit_breaker
  defp classify_error({:exception, _}), do: :exception
  defp classify_error(_), do: :unknown

  defp cleanup_oldest(table) do
    # Remove 10% oldest entries
    entries =
      table
      |> :ets.tab2list()
      |> Enum.sort_by(fn {_id, entry} -> entry.timestamp end)

    to_delete = div(length(entries), 10)

    entries
    |> Enum.take(to_delete)
    |> Enum.each(fn {id, _entry} ->
      :ets.delete(table, id)
    end)
  end

  defp get_oldest_timestamp(table) do
    case :ets.first(table) do
      :"$end_of_table" -> nil
      id ->
        case :ets.lookup(table, id) do
          [{_id, entry}] -> entry.timestamp
          _ -> nil
        end
    end
  end

  defp get_newest_timestamp(table) do
    table
    |> :ets.tab2list()
    |> Enum.map(fn {_id, entry} -> entry.timestamp end)
    |> Enum.max(DateTime, fn -> nil end)
  end
end