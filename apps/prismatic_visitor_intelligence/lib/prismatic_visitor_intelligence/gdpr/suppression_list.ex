defmodule PrismaticVisitorIntelligence.GDPR.SuppressionList do
  @moduledoc """
  Permanent suppression list for visitors who have exercised erasure rights.

  Once added, visitors CANNOT be removed (GDPR requires permanent suppression
  after erasure to prevent re-collection).

  Uses ETS for O(1) lookup performance with periodic persistence to disk.
  """

  use GenServer
  require Logger

  @table_name :gdpr_suppression_list
  @persistence_file "priv/gdpr/suppression_list.etf"

  @type visitor_id :: String.t()

  # Client API

  @doc "Check if visitor is on suppression list"
  @spec suppressed?(visitor_id()) :: boolean()
  def suppressed?(visitor_id) do
    case :ets.lookup(@table_name, visitor_id) do
      [{^visitor_id, _timestamp}] -> true
      [] -> false
    end
  end

  @doc "Add visitor to permanent suppression list"
  @spec add_permanent(visitor_id()) :: :ok
  def add_permanent(visitor_id) do
    GenServer.call(__MODULE__, {:add, visitor_id}, 5_000)
  end

  @doc "Get count of suppressed visitors"
  @spec count() :: non_neg_integer()
  def count do
    case :ets.info(@table_name, :size) do
      :undefined -> 0
      size -> size
    end
  end

  @doc "Get all suppressed visitor IDs (for admin/audit only)"
  @spec list_all() :: [visitor_id()]
  def list_all do
    :ets.tab2list(@table_name)
    |> Enum.map(fn {visitor_id, _timestamp} -> visitor_id end)
  end

  # Server Implementation

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl GenServer
  def init(_opts) do
    table = :ets.new(@table_name, [
      :set,
      :public,
      :named_table,
      read_concurrency: true
    ])

    load_persisted_list()
    schedule_persistence()

    {:ok, %{table: table, last_persist: DateTime.utc_now()}}
  end

  @impl GenServer
  def handle_call({:add, visitor_id}, _from, state) do
    timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
    :ets.insert(@table_name, {visitor_id, timestamp})

    Logger.info("Added #{visitor_id} to GDPR suppression list")

    {:reply, :ok, state}
  end

  @impl GenServer
  def handle_info(:persist, state) do
    persist_list()
    schedule_persistence()
    {:noreply, %{state | last_persist: DateTime.utc_now()}}
  end

  # Private Functions

  @spec load_persisted_list() :: :ok
  defp load_persisted_list do
    case File.read(@persistence_file) do
      {:ok, binary} ->
        entries = :erlang.binary_to_term(binary, [:safe])
        Enum.each(entries, fn entry -> :ets.insert(@table_name, entry) end)
        Logger.info("Loaded #{length(entries)} entries from suppression list")

      {:error, :enoent} ->
        Logger.info("No existing suppression list file, starting fresh")
        :ok

      {:error, reason} ->
        Logger.warning("Failed to load suppression list: #{inspect(reason)}")
        :ok
    end
  end

  @spec persist_list() :: :ok
  defp persist_list do
    entries = :ets.tab2list(@table_name)
    binary = :erlang.term_to_binary(entries)

    File.mkdir_p!(Path.dirname(@persistence_file))
    case File.write(@persistence_file, binary) do
      :ok ->
        Logger.debug("Persisted #{length(entries)} suppression entries")
      {:error, reason} ->
        Logger.error("Failed to persist suppression list: #{inspect(reason)}")
    end
  end

  @spec schedule_persistence() :: reference()
  defp schedule_persistence do
    # Persist every 5 minutes
    Process.send_after(self(), :persist, :timer.minutes(5))
  end
end
