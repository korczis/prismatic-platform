defmodule Prismatic.Prompts.PromptQueue do
  @moduledoc """
  In-memory FIFO queue for prompt execution requests.

  This GenServer manages a queue of prompt runs using ETS for development.
  The queue is FIFO ordered by insertion timestamp.
  """

  use GenServer
  require Logger

  @table :prompt_queue
  @max_retries 3

  defstruct [
    :table_ref,
    :node_name,
    queue_size: 0,
    processed_count: 0,
    error_count: 0
  ]

  @type queue_item :: %{
          run_id: String.t(),
          priority: :low | :normal | :high | :critical,
          inserted_at: integer(),
          retry_count: integer(),
          metadata: map()
        }

  @type t :: %__MODULE__{
          table_ref: atom(),
          node_name: atom(),
          queue_size: non_neg_integer(),
          processed_count: non_neg_integer(),
          error_count: non_neg_integer()
        }

  ## Client API

  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Enqueue a prompt run for execution.
  """
  @spec enqueue(String.t(), keyword()) :: :ok | {:error, term()}
  def enqueue(run_id, opts \\ []) do
    priority = Keyword.get(opts, :priority, :normal)
    metadata = Keyword.get(opts, :metadata, %{})

    GenServer.call(__MODULE__, {:enqueue, run_id, priority, metadata})
  end

  @doc """
  Take the next item from the queue.
  """
  @spec take() :: {:ok, String.t()} | :empty
  def take() do
    GenServer.call(__MODULE__, :take)
  end

  @doc """
  Mark a run as completed and remove from queue.
  """
  @spec complete(String.t()) :: :ok
  def complete(run_id) do
    GenServer.call(__MODULE__, {:complete, run_id})
  end

  @doc """
  Mark a run as failed and handle retry logic.
  """
  @spec fail(String.t(), String.t()) :: :ok | {:retry, integer()}
  def fail(run_id, reason) do
    GenServer.call(__MODULE__, {:fail, run_id, reason})
  end

  @doc """
  Get queue statistics.
  """
  @spec stats() :: map()
  def stats() do
    GenServer.call(__MODULE__, :stats)
  end

  @doc """
  Get all queued items (for debugging).
  """
  @spec list() :: [queue_item()]
  def list() do
    GenServer.call(__MODULE__, :list)
  end

  ## Server Callbacks

  @impl GenServer
  def init(_opts) do
    node_name = Node.self()

    # Use ETS for in-memory queue (development-friendly)
    ets_table = :ets.new(@table, [:ordered_set, :public])

    state = %__MODULE__{
      table_ref: ets_table,
      node_name: node_name,
      queue_size: 0
    }

    Logger.info("PromptQueue started with ETS backend")
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:enqueue, run_id, priority, metadata}, _from, state) do
    timestamp = System.unique_integer([:monotonic])

    item = %{
      run_id: run_id,
      priority: priority,
      inserted_at: timestamp,
      retry_count: 0,
      metadata: metadata
    }

    # ETS backend
    :ets.insert(state.table_ref, {timestamp, item})

    new_state = %{state | queue_size: state.queue_size + 1}
    Logger.debug("Enqueued run #{run_id} with priority #{priority}")
    {:reply, :ok, new_state}
  end

  @impl GenServer
  def handle_call(:take, _from, state) do
    case take_next_item(state) do
      {:ok, run_id} ->
        new_state = %{
          state
          | queue_size: max(0, state.queue_size - 1),
            processed_count: state.processed_count + 1
        }

        {:reply, {:ok, run_id}, new_state}

      :empty ->
        {:reply, :empty, state}
    end
  end

  @impl GenServer
  def handle_call({:complete, run_id}, _from, state) do
    # Remove any remaining entries for this run_id (ETS backend)
    deleted_count =
      :ets.select_delete(state.table_ref, [
        {{:_, %{run_id: run_id}}, [], [true]}
      ])

    Logger.debug("Completed and removed #{deleted_count} entries for run #{run_id}")
    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_call({:fail, run_id, reason}, _from, state) do
    case handle_failure(run_id, reason, state) do
      {:retry, retry_count} ->
        Logger.warning("Run #{run_id} failed, retry #{retry_count}: #{reason}")
        {:reply, {:retry, retry_count}, state}

      :max_retries ->
        Logger.error("Run #{run_id} failed permanently after #{@max_retries} retries: #{reason}")
        new_state = %{state | error_count: state.error_count + 1}
        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call(:stats, _from, state) do
    stats = %{
      queue_size: state.queue_size,
      processed_count: state.processed_count,
      error_count: state.error_count,
      node_name: state.node_name,
      table_info: get_table_info(state)
    }

    {:reply, stats, state}
  end

  @impl GenServer
  def handle_call(:list, _from, state) do
    try do
      items =
        :ets.foldl(
          fn {_key, item}, acc ->
            [item | acc]
          end,
          [],
          state.table_ref
        )

      # Sort by insertion time (FIFO order)
      sorted_items = Enum.sort_by(items, & &1.inserted_at)
      {:reply, sorted_items, state}
    rescue
      error ->
        Logger.error("Failed to list queue items: #{inspect(error)}")
        {:reply, [], state}
    end
  end

  ## Private Functions

  defp take_next_item(state) do
    # ETS backend
    case :ets.first(state.table_ref) do
      :"$end_of_table" ->
        :empty

      first_key ->
        case :ets.lookup(state.table_ref, first_key) do
          [{^first_key, item}] ->
            :ets.delete(state.table_ref, first_key)
            {:ok, item.run_id}

          [] ->
            :empty
        end
    end
  end

  defp handle_failure(run_id, _reason, state) do
    # Find the item by run_id in ETS
    match_spec = [{{:_, %{run_id: run_id}}, [], [:"$_"]}]
    items = :ets.select(state.table_ref, match_spec)

    case items do
      [{key, item}] ->
        retry_count = item.retry_count + 1

        if retry_count <= @max_retries do
          # Re-enqueue with incremented retry count
          updated_item = %{item | retry_count: retry_count}
          new_timestamp = System.unique_integer([:monotonic])
          :ets.delete(state.table_ref, key)
          :ets.insert(state.table_ref, {new_timestamp, updated_item})
          {:retry, retry_count}
        else
          # Max retries reached, remove from queue
          :ets.delete(state.table_ref, key)
          :max_retries
        end

      [] ->
        # Item not found, maybe already processed
        :max_retries

      multiple ->
        # Multiple items found, clean them up
        Enum.each(multiple, fn {key, _item} ->
          :ets.delete(state.table_ref, key)
        end)

        :max_retries
    end
  end

  defp get_table_info(state) do
    try do
      size = :ets.info(state.table_ref, :size) || 0
      memory = :ets.info(state.table_ref, :memory) || 0

      %{
        size: size,
        memory: memory,
        type: :ets
      }
    rescue
      _ -> %{size: 0, memory: 0, type: :error}
    end
  end
end
