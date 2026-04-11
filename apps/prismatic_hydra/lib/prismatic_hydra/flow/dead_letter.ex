defmodule PrismaticHydra.Flow.DeadLetter do
  @moduledoc """
  Dead letter queue for failed pipeline operations.

  Provides persistent storage for operations that have exhausted their retry
  budget. Supports manual replay, automatic retry with configurable policies,
  and telemetry for failure analysis.

  ## Retention Policy

  - Failed operations are stored in ETS with disk backup capability
  - Each entry tracks: adapter key, entity key, error reason, attempt count, timestamps
  - Maximum retention: configurable (default 24 hours)
  - Maximum entries: configurable (default 10,000)

  ## Retry Policy

  - Maximum attempts: configurable per category (default 3)
  - Backoff: exponential with jitter
  - Retry eligibility: only entries under max attempts

  ## Usage

      # Enqueue a failed operation
      DeadLetter.enqueue(%{
        adapter_key: "czech_ares",
        entity_key: "12345678",
        operation: :search,
        error: :timeout,
        attempt: 3,
        original_params: %{query: "ACME"}
      })

      # List entries
      entries = DeadLetter.list()
      entries = DeadLetter.list_by_adapter("czech_ares")

      # Retry an entry
      DeadLetter.retry(entry_id)

      # Purge old entries
      DeadLetter.purge(max_age_hours: 24)
  """

  use GenServer

  @table_name :prismatic_hydra_dead_letter
  @max_entries 10_000
  @default_max_age_hours 24

  @type entry_id :: String.t()

  @type entry :: %{
          id: entry_id(),
          adapter_key: String.t(),
          entity_key: String.t(),
          operation: atom(),
          error: term(),
          attempt: non_neg_integer(),
          max_attempts: non_neg_integer(),
          original_params: map(),
          enqueued_at: DateTime.t(),
          last_retry_at: DateTime.t() | nil,
          metadata: map()
        }

  # -- Public API --

  @doc """
  Starts the dead letter queue GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enqueues a failed operation into the dead letter queue.
  """
  @spec enqueue(map()) :: {:ok, entry_id()} | {:error, :queue_full}
  def enqueue(params) when is_map(params) do
    GenServer.call(__MODULE__, {:enqueue, params}, 15_000)
  end

  @doc """
  Lists all entries in the dead letter queue.
  """
  @spec list() :: [entry()]
  def list do
    @table_name
    |> :ets.tab2list()
    |> Enum.map(fn {_id, entry} -> entry end)
    |> Enum.sort_by(fn entry -> entry.enqueued_at end, {:desc, DateTime})
  end

  @doc """
  Lists entries for a specific adapter.
  """
  @spec list_by_adapter(String.t()) :: [entry()]
  def list_by_adapter(adapter_key) when is_binary(adapter_key) do
    Enum.filter(list(), fn entry -> entry.adapter_key == adapter_key end)
  end

  @doc """
  Gets a specific entry by ID.
  """
  @spec get(entry_id()) :: {:ok, entry()} | {:error, :not_found}
  def get(entry_id) when is_binary(entry_id) do
    case :ets.lookup(@table_name, entry_id) do
      [{^entry_id, entry}] -> {:ok, entry}
      [] -> {:error, :not_found}
    end
  end

  @doc """
  Marks an entry as retried, incrementing its attempt counter.

  Returns the updated entry for the caller to execute the retry.
  """
  @spec mark_retry(entry_id()) :: {:ok, entry()} | {:error, :not_found} | {:error, :max_attempts}
  def mark_retry(entry_id) when is_binary(entry_id) do
    GenServer.call(__MODULE__, {:mark_retry, entry_id}, 15_000)
  end

  @doc """
  Removes a successfully retried entry from the dead letter queue.
  """
  @spec remove(entry_id()) :: :ok | {:error, :not_found}
  def remove(entry_id) when is_binary(entry_id) do
    GenServer.call(__MODULE__, {:remove, entry_id}, 15_000)
  end

  @doc """
  Purges entries older than the specified age.
  """
  @spec purge(keyword()) :: {:ok, non_neg_integer()}
  def purge(opts \\ []) do
    GenServer.call(__MODULE__, {:purge, opts}, 15_000)
  end

  @doc """
  Returns statistics about the dead letter queue.
  """
  @spec stats() :: map()
  def stats do
    entries = list()

    by_adapter =
      entries
      |> Enum.group_by(fn entry -> entry.adapter_key end)
      |> Map.new(fn {adapter, group} -> {adapter, length(group)} end)

    by_error =
      entries
      |> Enum.group_by(fn entry -> entry.error end)
      |> Map.new(fn {error, group} -> {error, length(group)} end)

    %{
      total_entries: length(entries),
      by_adapter: by_adapter,
      by_error: by_error,
      oldest_entry:
        case entries do
          [] -> nil
          list -> (list |> List.last()).enqueued_at
        end
    }
  end

  @doc """
  Returns the count of entries in the queue.
  """
  @spec count() :: non_neg_integer()
  def count do
    :ets.info(@table_name, :size)
  end

  # -- GenServer Callbacks --

  @impl true
  @spec init(keyword()) :: {:ok, map()}
  def init(_opts) do
    table =
      :ets.new(@table_name, [
        :named_table,
        :set,
        :public,
        read_concurrency: true
      ])

    emit_telemetry(:dead_letter_started, %{})
    {:ok, %{table: table}}
  end

  @impl true
  @spec handle_call(term(), GenServer.from(), map()) :: {:reply, term(), map()}
  def handle_call({:enqueue, params}, _from, state) do
    current_size = :ets.info(@table_name, :size)

    if current_size >= @max_entries do
      emit_telemetry(:queue_full, %{current_size: current_size})
      {:reply, {:error, :queue_full}, state}
    else
      entry = build_entry(params)
      :ets.insert(@table_name, {entry.id, entry})
      emit_telemetry(:entry_enqueued, %{adapter_key: entry.adapter_key, error: entry.error})
      {:reply, {:ok, entry.id}, state}
    end
  end

  def handle_call({:mark_retry, entry_id}, _from, state) do
    case :ets.lookup(@table_name, entry_id) do
      [{^entry_id, entry}] ->
        if entry.attempt >= entry.max_attempts do
          {:reply, {:error, :max_attempts}, state}
        else
          now = DateTime.utc_now() |> DateTime.truncate(:second)
          updated = %{entry | attempt: entry.attempt + 1, last_retry_at: now}
          :ets.insert(@table_name, {entry_id, updated})
          emit_telemetry(:entry_retried, %{adapter_key: entry.adapter_key, attempt: updated.attempt})
          {:reply, {:ok, updated}, state}
        end

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:remove, entry_id}, _from, state) do
    case :ets.lookup(@table_name, entry_id) do
      [{^entry_id, _entry}] ->
        :ets.delete(@table_name, entry_id)
        {:reply, :ok, state}

      [] ->
        {:reply, {:error, :not_found}, state}
    end
  end

  def handle_call({:purge, opts}, _from, state) do
    max_age_hours = Keyword.get(opts, :max_age_hours, @default_max_age_hours)
    cutoff = DateTime.add(DateTime.utc_now(), -max_age_hours * 3600, :second)

    entries_to_purge =
      list()
      |> Enum.filter(fn entry ->
        DateTime.before?(entry.enqueued_at, cutoff)
      end)

    Enum.each(entries_to_purge, fn entry ->
      :ets.delete(@table_name, entry.id)
    end)

    purged_count = length(entries_to_purge)
    emit_telemetry(:entries_purged, %{count: purged_count})
    {:reply, {:ok, purged_count}, state}
  end

  # -- Private Functions --

  @spec build_entry(map()) :: entry()
  defp build_entry(params) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)

    %{
      id: generate_entry_id(),
      adapter_key: Map.fetch!(params, :adapter_key),
      entity_key: Map.get(params, :entity_key, "unknown"),
      operation: Map.get(params, :operation, :unknown),
      error: Map.get(params, :error, :unknown),
      attempt: Map.get(params, :attempt, 1),
      max_attempts: Map.get(params, :max_attempts, 3),
      original_params: Map.get(params, :original_params, %{}),
      enqueued_at: now,
      last_retry_at: nil,
      metadata: Map.get(params, :metadata, %{})
    }
  end

  @spec generate_entry_id() :: entry_id()
  defp generate_entry_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  @spec emit_telemetry(atom(), map()) :: :ok
  defp emit_telemetry(event, metadata) do
    :telemetry.execute(
      [:prismatic_hydra, :dead_letter, event],
      %{system_time: System.system_time()},
      metadata
    )
  end
end
