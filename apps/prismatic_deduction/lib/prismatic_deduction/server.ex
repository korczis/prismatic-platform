defmodule PrismaticDeduction.Server do
  @moduledoc """
  GenServer for stateful graph management in Prismatic Deduction.

  Provides a persistent, supervised deduction server with:
  - Stateful graph management
  - Subscription-based rule notifications
  - Automatic persistence
  - Multi-graph support

  ## Features

  - **Stateful Graphs**: Maintain multiple named graphs
  - **Subscriptions**: Subscribe to rule firing notifications
  - **Auto-Persistence**: Automatic graph persistence
  - **Concurrent Access**: Thread-safe graph operations

  ## Usage

      # Start the server
      {:ok, pid} = Server.start_link(name: :my_deduction_server)

      # Create a named graph
      :ok = Server.create_graph(:my_deduction_server, "investigation_1")

      # Add claims
      :ok = Server.add_claim(:my_deduction_server, "investigation_1", claim)

      # Run deduction
      {:ok, findings} = Server.run(:my_deduction_server, "investigation_1")

      # Subscribe to notifications
      :ok = Server.subscribe(:my_deduction_server, "investigation_1")

  """

  use GenServer

  require Logger

  alias PrismaticDeduction.{Claim, Findings, Graph, Relation, Rules, Storage}

  @type graph_id :: String.t()
  @type graph_entry :: %{
          graph: Graph.t(),
          findings: Findings.t(),
          subscribers: [pid()],
          created_at: DateTime.t(),
          updated_at: DateTime.t(),
          metadata: map()
        }

  @type state :: %{
          graphs: %{graph_id() => graph_entry()},
          default_rule_opts: keyword(),
          auto_persist: boolean(),
          persist_interval: non_neg_integer(),
          stats: map()
        }

  @type server_opts :: [
          name: atom(),
          default_rule_opts: keyword(),
          auto_persist: boolean(),
          persist_interval: non_neg_integer()
        ]

  @default_persist_interval 60_000

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts the deduction server.

  ## Options

  - `:name` - Server name for registration
  - `:default_rule_opts` - Default options for rule evaluation
  - `:auto_persist` - Enable automatic persistence (default: false)
  - `:persist_interval` - Persistence interval in ms (default: 60000)

  ## Returns

  - `{:ok, pid}` on success
  - `{:error, reason}` on failure

  """
  @spec start_link(server_opts()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Creates a new named graph in the server.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Unique identifier for the graph
  - `opts` - Graph creation options

  ## Returns

  - `:ok` on success
  - `{:error, :already_exists}` if graph ID is taken

  ## Examples

      :ok = Server.create_graph(:my_server, "graph_1")

  """
  @spec create_graph(GenServer.server(), graph_id(), keyword()) :: :ok | {:error, term()}
  def create_graph(server, graph_id, opts \\ []) do
    GenServer.call(server, {:create_graph, graph_id, opts}, 15_000)
  end

  @doc """
  Deletes a graph from the server.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Graph to delete

  ## Returns

  - `:ok` on success
  - `{:error, :not_found}` if graph doesn't exist

  """
  @spec delete_graph(GenServer.server(), graph_id()) :: :ok | {:error, term()}
  def delete_graph(server, graph_id) do
    GenServer.call(server, {:delete_graph, graph_id}, 15_000)
  end

  @doc """
  Lists all graph IDs managed by the server.

  ## Parameters

  - `server` - Server name or PID

  ## Returns

  - `{:ok, [graph_id]}` list of graph IDs

  """
  @spec list_graphs(GenServer.server()) :: {:ok, [graph_id()]}
  def list_graphs(server) do
    GenServer.call(server, :list_graphs, 15_000)
  end

  @doc """
  Gets a graph from the server.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Graph to retrieve

  ## Returns

  - `{:ok, graph}` on success
  - `{:error, :not_found}` if graph doesn't exist

  """
  @spec get_graph(GenServer.server(), graph_id()) :: {:ok, Graph.t()} | {:error, term()}
  def get_graph(server, graph_id) do
    GenServer.call(server, {:get_graph, graph_id}, 15_000)
  end

  @doc """
  Adds a claim to a graph.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Target graph
  - `claim` - Claim to add

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  ## Examples

      {:ok, claim} = Claim.new(%{id: "c1", subject: :test, predicate: :is, object: :valid})
      :ok = Server.add_claim(:my_server, "graph_1", claim)

  """
  @spec add_claim(GenServer.server(), graph_id(), Claim.t()) :: :ok | {:error, term()}
  def add_claim(server, graph_id, %Claim{} = claim) do
    GenServer.call(server, {:add_claim, graph_id, claim}, 15_000)
  end

  @doc """
  Adds a relation to a graph.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Target graph
  - `relation` - Relation to add

  ## Returns

  - `:ok` on success
  - `{:error, reason}` if claims don't exist

  """
  @spec add_relation(GenServer.server(), graph_id(), Relation.t()) :: :ok | {:error, term()}
  def add_relation(server, graph_id, %Relation{} = relation) do
    GenServer.call(server, {:add_relation, graph_id, relation}, 15_000)
  end

  @doc """
  Runs deduction rules on a graph.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Target graph
  - `opts` - Rule evaluation options

  ## Returns

  - `{:ok, findings}` with deduction results
  - `{:error, :not_found}` if graph doesn't exist

  ## Examples

      {:ok, findings} = Server.run(:my_server, "graph_1")

  """
  @spec run(GenServer.server(), graph_id(), keyword()) ::
          {:ok, Findings.t()} | {:error, term()}
  def run(server, graph_id, opts \\ []) do
    GenServer.call(server, {:run, graph_id, opts}, 15_000)
  end

  @doc """
  Gets the latest findings for a graph.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Target graph

  ## Returns

  - `{:ok, findings}` latest findings
  - `{:error, :not_found}` if graph doesn't exist

  """
  @spec get_findings(GenServer.server(), graph_id()) :: {:ok, Findings.t()} | {:error, term()}
  def get_findings(server, graph_id) do
    GenServer.call(server, {:get_findings, graph_id}, 15_000)
  end

  @doc """
  Subscribes to rule firing notifications for a graph.

  Subscriber will receive messages:
  - `{:deduction_finding, graph_id, finding}` - New finding detected
  - `{:deduction_complete, graph_id, summary}` - Rule run completed

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Graph to subscribe to

  ## Returns

  - `:ok` on success

  """
  @spec subscribe(GenServer.server(), graph_id()) :: :ok | {:error, term()}
  def subscribe(server, graph_id) do
    GenServer.call(server, {:subscribe, graph_id, self()}, 15_000)
  end

  @doc """
  Unsubscribes from notifications for a graph.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Graph to unsubscribe from

  ## Returns

  - `:ok` on success

  """
  @spec unsubscribe(GenServer.server(), graph_id()) :: :ok
  def unsubscribe(server, graph_id) do
    GenServer.call(server, {:unsubscribe, graph_id, self()}, 15_000)
  end

  @doc """
  Gets server statistics.

  ## Parameters

  - `server` - Server name or PID

  ## Returns

  - Statistics map

  """
  @spec stats(GenServer.server()) :: map()
  def stats(server) do
    GenServer.call(server, :stats, 15_000)
  end

  @doc """
  Persists a graph to storage.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Graph to persist

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  """
  @spec persist_graph(GenServer.server(), graph_id()) :: :ok | {:error, term()}
  def persist_graph(server, graph_id) do
    GenServer.call(server, {:persist_graph, graph_id}, 15_000)
  end

  @doc """
  Loads a graph from storage.

  ## Parameters

  - `server` - Server name or PID
  - `graph_id` - Graph to load

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure

  """
  @spec load_graph(GenServer.server(), graph_id()) :: :ok | {:error, term()}
  def load_graph(server, graph_id) do
    GenServer.call(server, {:load_graph, graph_id}, 15_000)
  end

  # ===========================================================================
  # GenServer Implementation
  # ===========================================================================

  @impl true
  def init(opts) do
    default_rule_opts = Keyword.get(opts, :default_rule_opts, [])
    auto_persist = Keyword.get(opts, :auto_persist, false)
    persist_interval = Keyword.get(opts, :persist_interval, @default_persist_interval)

    state = %{
      graphs: %{},
      default_rule_opts: default_rule_opts,
      auto_persist: auto_persist,
      persist_interval: persist_interval,
      stats: %{
        graphs_created: 0,
        claims_added: 0,
        relations_added: 0,
        rules_run: 0,
        findings_generated: 0,
        started_at: DateTime.utc_now()
      }
    }

    # Schedule periodic persistence if enabled
    if auto_persist do
      schedule_persist(persist_interval)
    end

    Logger.info("[DeductionServer] Started with auto_persist=#{auto_persist}")

    {:ok, state}
  end

  @impl true
  def handle_call({:create_graph, graph_id, opts}, _from, state) do
    if Map.has_key?(state.graphs, graph_id) do
      {:reply, {:error, :already_exists}, state}
    else
      initial_graph = Keyword.get(opts, :initial_graph, Graph.new())
      metadata = Keyword.get(opts, :metadata, %{})

      entry = %{
        graph: initial_graph,
        findings: Findings.empty(),
        subscribers: [],
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now(),
        metadata: metadata
      }

      new_graphs = Map.put(state.graphs, graph_id, entry)

      new_state = %{
        state
        | graphs: new_graphs,
          stats: %{state.stats | graphs_created: state.stats.graphs_created + 1}
      }

      Logger.debug("[DeductionServer] Created graph: #{graph_id}")

      {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:delete_graph, graph_id}, _from, state) do
    if Map.has_key?(state.graphs, graph_id) do
      new_graphs = Map.delete(state.graphs, graph_id)
      {:reply, :ok, %{state | graphs: new_graphs}}
    else
      {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call(:list_graphs, _from, state) do
    graph_ids = Map.keys(state.graphs)
    {:reply, {:ok, graph_ids}, state}
  end

  @impl true
  def handle_call({:get_graph, graph_id}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil -> {:reply, {:error, :not_found}, state}
      entry -> {:reply, {:ok, entry.graph}, state}
    end
  end

  @impl true
  def handle_call({:add_claim, graph_id, claim}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      entry ->
        updated_graph = Graph.put_claim(entry.graph, claim)

        updated_entry = %{
          entry
          | graph: updated_graph,
            updated_at: DateTime.utc_now()
        }

        new_graphs = Map.put(state.graphs, graph_id, updated_entry)

        new_state = %{
          state
          | graphs: new_graphs,
            stats: %{state.stats | claims_added: state.stats.claims_added + 1}
        }

        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call({:add_relation, graph_id, relation}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      entry ->
        case Graph.put_relation(entry.graph, relation) do
          {:ok, updated_graph} ->
            updated_entry = %{
              entry
              | graph: updated_graph,
                updated_at: DateTime.utc_now()
            }

            new_graphs = Map.put(state.graphs, graph_id, updated_entry)

            new_state = %{
              state
              | graphs: new_graphs,
                stats: %{state.stats | relations_added: state.stats.relations_added + 1}
            }

            {:reply, :ok, new_state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:run, graph_id, opts}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      entry ->
        rule_opts = Keyword.merge(state.default_rule_opts, opts)
        findings = Rules.run(entry.graph, rule_opts)

        # Notify subscribers
        notify_findings(graph_id, entry.subscribers, findings)

        updated_entry = %{
          entry
          | findings: findings,
            updated_at: DateTime.utc_now()
        }

        new_graphs = Map.put(state.graphs, graph_id, updated_entry)

        new_state = %{
          state
          | graphs: new_graphs,
            stats: %{
              state.stats
              | rules_run: state.stats.rules_run + 1,
                findings_generated:
                  state.stats.findings_generated + Findings.total_count(findings)
            }
        }

        {:reply, {:ok, findings}, new_state}
    end
  end

  @impl true
  def handle_call({:get_findings, graph_id}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil -> {:reply, {:error, :not_found}, state}
      entry -> {:reply, {:ok, entry.findings}, state}
    end
  end

  @impl true
  def handle_call({:subscribe, graph_id, pid}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      entry ->
        if pid in entry.subscribers do
          {:reply, :ok, state}
        else
          updated_entry = %{entry | subscribers: [pid | entry.subscribers]}
          new_graphs = Map.put(state.graphs, graph_id, updated_entry)
          {:reply, :ok, %{state | graphs: new_graphs}}
        end
    end
  end

  @impl true
  def handle_call({:unsubscribe, graph_id, pid}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil ->
        {:reply, :ok, state}

      entry ->
        updated_entry = %{entry | subscribers: List.delete(entry.subscribers, pid)}
        new_graphs = Map.put(state.graphs, graph_id, updated_entry)
        {:reply, :ok, %{state | graphs: new_graphs}}
    end
  end

  @impl true
  def handle_call(:stats, _from, state) do
    full_stats =
      Map.merge(state.stats, %{
        active_graphs: map_size(state.graphs),
        total_claims: count_total_claims(state.graphs),
        total_relations: count_total_relations(state.graphs),
        total_subscribers: count_total_subscribers(state.graphs)
      })

    {:reply, full_stats, state}
  end

  @impl true
  def handle_call({:persist_graph, graph_id}, _from, state) do
    case Map.get(state.graphs, graph_id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      entry ->
        case Storage.save_graph(graph_id, entry.graph) do
          :ok ->
            Logger.debug("[DeductionServer] Persisted graph: #{graph_id}")
            {:reply, :ok, state}

          {:error, reason} ->
            {:reply, {:error, reason}, state}
        end
    end
  end

  @impl true
  def handle_call({:load_graph, graph_id}, _from, state) do
    case Storage.load_graph(graph_id) do
      {:ok, graph} ->
        entry = %{
          graph: graph,
          findings: Findings.empty(),
          subscribers: [],
          created_at: DateTime.utc_now(),
          updated_at: DateTime.utc_now(),
          metadata: %{loaded_from_storage: true}
        }

        new_graphs = Map.put(state.graphs, graph_id, entry)
        Logger.debug("[DeductionServer] Loaded graph: #{graph_id}")
        {:reply, :ok, %{state | graphs: new_graphs}}

      {:error, reason} ->
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_info(:persist_all, state) do
    if state.auto_persist do
      persist_all_graphs(state.graphs)
      schedule_persist(state.persist_interval)
    end

    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  # ===========================================================================
  # Private Helpers
  # ===========================================================================

  @spec notify_findings(graph_id(), [pid()], Findings.t()) :: :ok
  defp notify_findings(graph_id, subscribers, findings) do
    for pid <- subscribers, Process.alive?(pid) do
      # Notify for each finding
      for contradiction <- findings.contradictions do
        send(pid, {:deduction_finding, graph_id, contradiction})
      end

      for missing <- findings.missing_requirements do
        send(pid, {:deduction_finding, graph_id, missing})
      end

      for implied <- findings.implied_missing do
        send(pid, {:deduction_finding, graph_id, implied})
      end

      # Send completion notification
      send(
        pid,
        {:deduction_complete, graph_id,
         %{
           total_findings: Findings.total_count(findings),
           max_severity: Findings.max_severity(findings)
         }}
      )
    end

    :ok
  end

  @spec schedule_persist(non_neg_integer()) :: reference()
  defp schedule_persist(interval) do
    Process.send_after(self(), :persist_all, interval)
  end

  @spec persist_all_graphs(%{graph_id() => graph_entry()}) :: :ok
  defp persist_all_graphs(graphs) do
    for {graph_id, entry} <- graphs do
      case Storage.save_graph(graph_id, entry.graph) do
        :ok ->
          :ok

        {:error, reason} ->
          Logger.warning("[DeductionServer] Failed to persist #{graph_id}: #{inspect(reason)}")
      end
    end

    :ok
  end

  @spec count_total_claims(%{graph_id() => graph_entry()}) :: non_neg_integer()
  defp count_total_claims(graphs) do
    graphs
    |> Map.values()
    |> Enum.map(fn entry -> Graph.claim_count(entry.graph) end)
    |> Enum.sum()
  end

  @spec count_total_relations(%{graph_id() => graph_entry()}) :: non_neg_integer()
  defp count_total_relations(graphs) do
    graphs
    |> Map.values()
    |> Enum.map(fn entry -> Graph.relation_count(entry.graph) end)
    |> Enum.sum()
  end

  @spec count_total_subscribers(%{graph_id() => graph_entry()}) :: non_neg_integer()
  defp count_total_subscribers(graphs) do
    graphs
    |> Map.values()
    |> Enum.map(fn entry -> length(entry.subscribers) end)
    |> Enum.sum()
  end
end
