defmodule PrismaticTrinityNexus.OSINTEngine do
  @moduledoc """
  Real-time OSINT aggregation engine for simultaneous querying of 27K+ sources.

  Provides:
  - Concurrent source querying with intelligent rate limiting
  - Real-time result streaming via WebSocket
  - Automatic source failover and retry logic
  - Investigation-specific source selection
  - Performance optimization for sub-second responses
  """

  use GenServer
  alias PrismaticTrinityNexus.{Investigation, OSINTEngine}

  @doc """
  Starts OSINT aggregation for an investigation.

  This function:
  1. Selects appropriate sources based on investigation type
  2. Initializes concurrent query processes
  3. Sets up real-time streaming to subscribers
  4. Begins data collection with intelligent rate limiting
  """
  @spec start_aggregation(Investigation.t()) :: :ok | {:error, term()}
  def start_aggregation(%Investigation{} = investigation) do
    GenServer.call(__MODULE__, {:start_aggregation, investigation})
  end

  @doc """
  Stops OSINT aggregation for an investigation.
  """
  @spec stop_aggregation(Investigation.t()) :: :ok
  def stop_aggregation(%Investigation{} = investigation) do
    GenServer.call(__MODULE__, {:stop_aggregation, investigation})
  end

  @doc """
  Gets current status of all sources for an investigation.
  """
  @spec get_source_status(String.t()) :: [OSINTEngine.SourceStatus.t()]
  def get_source_status(investigation_id) do
    GenServer.call(__MODULE__, {:get_source_status, investigation_id})
  end

  @doc """
  Subscribes to real-time OSINT results for an investigation.
  """
  @spec subscribe_results(String.t()) :: :ok
  def subscribe_results(investigation_id) do
    Phoenix.PubSub.subscribe(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}"
    )
  end

  # GenServer Implementation

  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @impl true
  def init(_opts) do
    # Trap exits so linked source worker processes don't kill the GenServer
    # when they are stopped via Process.exit(pid, :shutdown)
    Process.flag(:trap_exit, true)

    state = %{
      active_investigations: %{},
      source_processes: %{},
      rate_limiters: %{}
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:start_aggregation, investigation}, _from, state) do
    case start_investigation_aggregation(investigation, state) do
      {:ok, new_state} -> {:reply, :ok, new_state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:stop_aggregation, investigation}, _from, state) do
    new_state = stop_investigation_aggregation(investigation, state)
    {:reply, :ok, new_state}
  end

  @impl true
  def handle_call({:get_source_status, investigation_id}, _from, state) do
    status = get_investigation_source_status(investigation_id, state)
    {:reply, status, state}
  end

  @impl true
  def handle_info({:source_result, investigation_id, source_name, result}, state) do
    broadcast_result(investigation_id, source_name, result)
    {:noreply, state}
  end

  @impl true
  def handle_info({:source_completed, investigation_id, source_name}, state) do
    broadcast_source_completed(investigation_id, source_name)
    new_state = mark_source_completed(investigation_id, source_name, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:source_failed, investigation_id, source_name, reason}, state) do
    broadcast_source_failed(investigation_id, source_name, reason)
    new_state = mark_source_failed(investigation_id, source_name, reason, state)
    {:noreply, new_state}
  end

  @impl true
  def handle_info({:EXIT, _pid, _reason}, state) do
    # Source worker processes are linked; trap and ignore their exits
    # since we manage their lifecycle explicitly in stop_investigation_aggregation
    {:noreply, state}
  end

  # Private implementation functions

  @spec start_investigation_aggregation(Investigation.t(), map()) ::
          {:ok, map()} | {:error, term()}
  defp start_investigation_aggregation(investigation, state) do
    investigation_id = investigation.id

    if Map.has_key?(state.active_investigations, investigation_id) do
      {:error, :already_active}
    else
      sources = investigation.config.sources

      # Initialize source tracking for this investigation
      source_statuses = initialize_source_statuses(sources)

      # Start concurrent processes for each source
      source_processes =
        sources
        |> Enum.map(&start_source_process(investigation_id, &1))
        |> Map.new()

      new_state = %{
        state
        | active_investigations:
            Map.put(state.active_investigations, investigation_id, %{
              investigation: investigation,
              source_statuses: source_statuses,
              started_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }),
          source_processes:
            Map.merge(state.source_processes, source_processes)
      }

      {:ok, new_state}
    end
  end

  defp stop_investigation_aggregation(investigation, state) do
    investigation_id = investigation.id

    # Stop all source processes for this investigation
    case Map.get(state.active_investigations, investigation_id) do
      nil ->
        state

      _investigation_data ->
        # Find and stop all processes for this investigation
        processes_to_stop =
          state.source_processes
          |> Enum.filter(fn {{inv_id, _source}, _pid} -> inv_id == investigation_id end)
          |> Enum.map(fn {key, pid} -> {key, pid} end)

        # Stop the processes
        Enum.each(processes_to_stop, fn {_key, pid} ->
          if Process.alive?(pid) do
            Process.exit(pid, :shutdown)
          end
        end)

        # Remove from state
        remaining_processes =
          Enum.reduce(processes_to_stop, state.source_processes, fn {key, _pid}, acc ->
            Map.delete(acc, key)
          end)

        %{
          state |
          active_investigations: Map.delete(state.active_investigations, investigation_id),
          source_processes: remaining_processes
        }
    end
  end

  defp get_investigation_source_status(investigation_id, state) do
    case Map.get(state.active_investigations, investigation_id) do
      nil -> []
      investigation_data -> Map.values(investigation_data.source_statuses)
    end
  end

  defp initialize_source_statuses(sources) do
    sources
    |> Enum.map(fn source ->
      {source, %OSINTEngine.SourceStatus{
        name: source,
        category: detect_source_category(source),
        status: :pending,
        results_count: 0,
        query_time_ms: nil,
        last_query: nil,
        next_allowed: nil
      }}
    end)
    |> Map.new()
  end

  defp start_source_process(investigation_id, source_name) do
    pid = spawn_link(fn ->
      OSINTEngine.SourceWorker.start(investigation_id, source_name)
    end)

    {{investigation_id, source_name}, pid}
  end

  defp mark_source_completed(investigation_id, source_name, state) do
    update_source_status(investigation_id, source_name, :completed, state)
  end

  defp mark_source_failed(investigation_id, source_name, _reason, state) do
    update_source_status(investigation_id, source_name, :failed, state)
  end

  defp update_source_status(investigation_id, source_name, new_status, state) do
    case get_in(state, [:active_investigations, investigation_id]) do
      nil ->
        state

      investigation_data ->
        updated_statuses =
          put_in(
            investigation_data.source_statuses,
            [source_name, :status],
            new_status
          )

        updated_investigation_data = %{investigation_data | source_statuses: updated_statuses}

        put_in(
          state,
          [:active_investigations, investigation_id],
          updated_investigation_data
        )
    end
  end

  defp detect_source_category(source_name) do
    cond do
      source_name in ["whois", "dns_records", "certificate_transparency"] -> "technical"
      source_name in ["haveibeenpwned", "dehashed", "hunter_io"] -> "email"
      source_name in ["ares_cz", "justice_cz", "isir_cz"] -> "legal"
      source_name in ["linkedin", "facebook_graph", "twitter"] -> "social"
      true -> "general"
    end
  end

  defp broadcast_result(investigation_id, source_name, result) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}",
      {:osint_result, source_name, result}
    )

    # Also broadcast to investigation subscribers
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "investigation:#{investigation_id}",
      {:investigation_update, investigation_id, :osint_data, %{source: source_name, result: result}}
    )
  end

  defp broadcast_source_completed(investigation_id, source_name) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}",
      {:source_completed, source_name}
    )
  end

  defp broadcast_source_failed(investigation_id, source_name, reason) do
    Phoenix.PubSub.broadcast(
      PrismaticTrinityNexus.PubSub,
      "osint_results:#{investigation_id}",
      {:source_failed, source_name, reason}
    )
  end
end
