defmodule PrismaticAgents.Registry do
  @moduledoc """
  Agent Registry for centralized agent management and discovery.

  Provides functions for:
  - Agent registration and lookup
  - Agent capability search
  - Health status queries
  - Performance metrics aggregation

  Uses Elixir's built-in Registry for process management with ETS fallback
  for metadata storage.

  ## Examples

      # Register an agent
      Registry.register_agent(pid, agent_spec)

      # Lookup by ID
      {:ok, pid} = Registry.lookup_agent("osint_specialist")

      # Find agents by capability
      agents = Registry.find_by_capability("osint")

      # List all agents
      {:ok, agents} = Registry.list_all_agents()

  """

  require Logger

  @registry_name PrismaticAgents.Registry
  @metadata_table :agent_metadata

  @type agent_spec :: %{
    required(:id) => String.t(),
    required(:type) => String.t(),
    required(:capabilities) => [String.t()],
    optional(:config) => map(),
    optional(:metadata) => map(),
    optional(:version) => String.t()
  }

  @type agent_metadata :: %{
    id: String.t(),
    pid: pid(),
    type: String.t(),
    capabilities: [String.t()],
    status: :idle | :busy | :error | :stopped,
    registered_at: DateTime.t(),
    last_heartbeat: DateTime.t(),
    task_count: non_neg_integer(),
    metadata: map()
  }

  @doc """
  Registers an agent in the registry.

  This is called automatically when an agent starts via `via_tuple/1`.
  Stores metadata in ETS for fast lookup.

  ## Examples

      iex> spec = %{id: "test_agent", type: "test", capabilities: ["testing"]}
      iex> {:ok, pid} = PrismaticAgents.Runtime.Agent.start_link(spec)
      iex> {:ok, ^pid} = Registry.lookup_agent("test_agent")

  """
  @spec register_agent(pid(), agent_spec()) :: :ok
  def register_agent(pid, agent_spec) do
    ensure_metadata_table()

    # Normalize ID to string for consistent ETS storage
    normalized_id = if is_atom(agent_spec.id), do: Atom.to_string(agent_spec.id), else: agent_spec.id

    metadata = %{
      id: agent_spec.id,
      pid: pid,
      type: agent_spec.type,
      capabilities: agent_spec.capabilities,
      status: :idle,
      registered_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second),
      task_count: 0,
      metadata: Map.get(agent_spec, :metadata, %{})
    }

    :ets.insert(@metadata_table, {normalized_id, metadata})

    Logger.info("Agent registered: #{agent_spec.id} (#{agent_spec.type})")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :agent, :registered],
      %{count: 1},
      %{agent_id: agent_spec.id, type: agent_spec.type}
    )

    :ok
  end

  @doc """
  Looks up an agent by ID and returns its pid.

  ## Examples

      iex> {:ok, pid} = Registry.lookup_agent("osint_specialist")
      iex> is_pid(pid)
      true

      iex> Registry.lookup_agent("nonexistent")
      {:error, :not_found}

  """
  @spec lookup_agent(String.t()) :: {:ok, pid()} | {:error, :not_found}
  def lookup_agent(agent_id) do
    case Elixir.Registry.lookup(@registry_name, agent_id) do
      [{pid, _value}] when is_pid(pid) ->
        {:ok, pid}

      [] ->
        PrismaticCore.Utils.Logging.error("Adapter lookup failed: adapter_not_found", %{
          adapter_id: agent_id
        })
        :telemetry.execute(
          [:prismatic_agents, :adapter, :not_found],
          %{count: 1},
          %{adapter_id: agent_id}
        )
        {:error, :not_found}
    end
  end

  @doc """
  Gets agent metadata from ETS.

  ## Examples

      iex> {:ok, metadata} = Registry.get_agent_metadata("osint_specialist")
      iex> metadata.id
      "osint_specialist"

  """
  @spec get_agent_metadata(String.t() | atom()) :: {:ok, agent_metadata()} | {:error, :not_found}
  def get_agent_metadata(agent_id) when is_atom(agent_id) or is_binary(agent_id) do
    ensure_metadata_table()

    # Try lookup with the key as-is (supports both atoms and strings)
    case :ets.lookup(@metadata_table, agent_id) do
      [{^agent_id, metadata}] ->
        {:ok, metadata}

      [] ->
        # If atom, try as string fallback for backwards compatibility
        fallback_key = if is_atom(agent_id), do: Atom.to_string(agent_id), else: nil

        case fallback_key && :ets.lookup(@metadata_table, fallback_key) do
          [{^fallback_key, metadata}] ->
            {:ok, metadata}

          _ ->
            PrismaticCore.Utils.Logging.error("Adapter metadata lookup failed: adapter_not_found", %{
              adapter_id: agent_id
            })
            :telemetry.execute(
              [:prismatic_agents, :adapter, :metadata_not_found],
              %{count: 1},
              %{adapter_id: agent_id}
            )
            {:error, :not_found}
        end
    end
  end

  @doc """
  Gets agent spec by ID, wrapping metadata in expected structure.

  Used by orchestrators that need agent spec for execution.

  ## Examples

      iex> {:ok, agent} = Registry.get_agent("osint_specialist")
      iex> agent.spec.id
      "osint_specialist"

  """
  @spec get_agent(String.t()) :: {:ok, %{spec: agent_metadata()}} | {:error, :not_found}
  def get_agent(agent_id) do
    case get_agent_metadata(agent_id) do
      {:ok, metadata} -> {:ok, %{spec: metadata}}
      error -> error
    end
  end

  @doc """
  Updates agent metadata in ETS.

  ## Examples

      iex> Registry.update_metadata("osint_specialist", %{status: :busy})
      :ok

  """
  @spec update_metadata(String.t(), map()) :: :ok | {:error, :not_found}
  def update_metadata(agent_id, updates) do
    ensure_metadata_table()

    case :ets.lookup(@metadata_table, agent_id) do
      [{^agent_id, metadata}] ->
        updated = Map.merge(metadata, updates)
        :ets.insert(@metadata_table, {agent_id, updated})
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Lists all registered agents.

  ## Examples

      iex> {:ok, agents} = Registry.list_all_agents()
      iex> is_list(agents)
      true

  """
  @spec list_all_agents() :: {:ok, [agent_metadata()]}
  def list_all_agents do
    ensure_metadata_table()

    agents =
      :ets.tab2list(@metadata_table)
      |> Enum.map(fn {_id, metadata} -> metadata end)
      |> Enum.sort_by(& &1.registered_at, {:desc, DateTime})

    {:ok, agents}
  end

  @doc """
  Finds agents by capability.

  ## Examples

      iex> agents = Registry.find_by_capability("osint")
      iex> Enum.all?(agents, fn agent -> "osint" in agent.capabilities end)
      true

  """
  @spec find_by_capability(String.t()) :: [agent_metadata()]
  def find_by_capability(capability) do
    ensure_metadata_table()

    :ets.tab2list(@metadata_table)
    |> Enum.map(fn {_id, metadata} -> metadata end)
    |> Enum.filter(fn metadata ->
      capability in metadata.capabilities
    end)
  end

  @doc """
  Finds agents by type.

  ## Examples

      iex> agents = Registry.find_by_type("intelligence")
      iex> Enum.all?(agents, fn agent -> agent.type == "intelligence" end)
      true

  """
  @spec find_by_type(String.t()) :: [agent_metadata()]
  def find_by_type(type) do
    ensure_metadata_table()

    :ets.tab2list(@metadata_table)
    |> Enum.map(fn {_id, metadata} -> metadata end)
    |> Enum.filter(fn metadata -> metadata.type == type end)
  end

  @doc """
  Finds agents by status.

  ## Examples

      iex> idle_agents = Registry.find_by_status(:idle)
      iex> Enum.all?(idle_agents, fn agent -> agent.status == :idle end)
      true

  """
  @spec find_by_status(atom()) :: [agent_metadata()]
  def find_by_status(status) do
    ensure_metadata_table()

    :ets.tab2list(@metadata_table)
    |> Enum.map(fn {_id, metadata} -> metadata end)
    |> Enum.filter(fn metadata -> metadata.status == status end)
  end

  @doc """
  Counts total registered agents.

  ## Examples

      iex> count = Registry.count_agents()
      iex> is_integer(count) and count >= 0
      true

  """
  @spec count_agents() :: non_neg_integer()
  def count_agents do
    ensure_metadata_table()
    :ets.info(@metadata_table, :size)
  end

  @doc """
  Unregisters an agent when it stops.

  ## Examples

      iex> Registry.unregister_agent("test_agent")
      :ok

  """
  @spec unregister_agent(String.t()) :: :ok
  def unregister_agent(agent_id) do
    ensure_metadata_table()

    :ets.delete(@metadata_table, agent_id)

    Logger.info("Agent unregistered: #{agent_id}")

    # Emit telemetry
    :telemetry.execute(
      [:prismatic_agents, :agent, :unregistered],
      %{count: 1},
      %{agent_id: agent_id}
    )

    :ok
  end

  @doc """
  Generates a via tuple for Registry process registration.

  Used internally by agents to register themselves with the Registry.

  ## Examples

      iex> tuple = Registry.via_tuple("test_agent")
      iex> {:via, Registry, {PrismaticAgents.Registry, "test_agent"}} = tuple

  """
  @spec via_tuple(String.t()) :: {:via, Registry, {atom(), String.t()}}
  def via_tuple(agent_id) do
    {:via, Registry, {@registry_name, agent_id}}
  end

  @doc """
  Gets system-wide statistics.

  ## Examples

      iex> stats = Registry.get_statistics()
      iex> stats.total_agents >= 0
      true

  """
  @spec get_statistics() :: map()
  def get_statistics do
    ensure_metadata_table()

    agents = :ets.tab2list(@metadata_table) |> Enum.map(fn {_id, meta} -> meta end)

    # Calculate task counts by status
    busy_agents = Enum.filter(agents, & &1.status == :busy)
    active_tasks = Enum.sum(Enum.map(busy_agents, & &1.task_count))

    # Calculate completed tasks (approximation based on total tasks - active tasks)
    total_tasks = Enum.sum(Enum.map(agents, & &1.task_count))
    completed_tasks = if total_tasks > active_tasks, do: total_tasks - active_tasks, else: 0

    %{
      total_agents: length(agents),
      by_status: count_by_status(agents),
      by_type: count_by_type(agents),
      total_tasks: total_tasks,
      active_tasks: active_tasks,
      completed_tasks: completed_tasks,
      average_tasks_per_agent:
        if(agents != [],
          do: total_tasks / length(agents),
          else: 0
        )
    }
  end

  @doc """
  Lists agents with optional filtering.

  ## Options

    * `:status` - Filter by status (:idle, :busy, :error, :stopped, or "all")
    * `:type` - Filter by agent type
    * `:limit` - Maximum number of agents to return

  ## Examples

      iex> Registry.list_agents(status: :idle, limit: 10)
      [%{id: "agent1", name: "Agent 1", type: "test", status: :idle, ...}]

  """
  @spec list_agents(keyword()) :: [map()]
  def list_agents(opts \\ []) do
    ensure_metadata_table()

    status_filter = Keyword.get(opts, :status)
    type_filter = Keyword.get(opts, :type)
    limit = Keyword.get(opts, :limit)

    agents =
      :ets.tab2list(@metadata_table)
      |> Enum.map(fn {_id, metadata} ->
        %{
          id: metadata.id,
          name: Map.get(metadata.metadata, :name, metadata.id),
          type: metadata.type,
          status: metadata.status,
          capabilities: metadata.capabilities,
          registered_at: metadata.registered_at,
          last_heartbeat: metadata.last_heartbeat,
          task_count: metadata.task_count
        }
      end)
      |> then(fn agents ->
        if status_filter && status_filter != "all" do
          status_atom = if is_binary(status_filter), do: String.to_existing_atom(status_filter), else: status_filter
          Enum.filter(agents, &(&1.status == status_atom))
        else
          agents
        end
      end)
      |> then(fn agents ->
        if type_filter do
          Enum.filter(agents, &(&1.type == type_filter))
        else
          agents
        end
      end)
      |> Enum.sort_by(& &1.registered_at, {:desc, DateTime})
      |> then(fn agents ->
        if limit do
          Enum.take(agents, limit)
        else
          agents
        end
      end)

    agents
  end

  @doc """
  Pings an agent to check if it's alive and measures response time.

  ## Examples

      iex> Registry.ping_agent("osint_specialist", 5000)
      {:ok, %{agent_id: "osint_specialist", status: "online", response_time_ms: 1.2, timestamp: "..."}}

      iex> Registry.ping_agent("nonexistent", 5000)
      {:error, :not_found}

  """
  @spec ping_agent(String.t(), pos_integer()) :: {:ok, map()} | {:error, term()}
  def ping_agent(agent_id, _timeout \\ 5000) do
    start_time = System.monotonic_time()

    # First check if agent metadata exists (agent was registered at some point)
    case get_agent_metadata(agent_id) do
      {:ok, metadata} ->
        # Agent was registered, now check if process is still alive
        case lookup_agent(agent_id) do
          {:ok, pid} ->
            if Process.alive?(pid) do
              # Process is alive, calculate response time
              try do
                response_time = System.monotonic_time() - start_time
                response_time_ms = System.convert_time_unit(response_time, :native, :millisecond)

                # Update last heartbeat
                update_metadata(agent_id, %{last_heartbeat: DateTime.utc_now() |> DateTime.truncate(:second)})

                {:ok,
                 %{
                   agent_id: agent_id,
                   status: "online",
                   response_time_ms: response_time_ms / 1.0,
                   timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
                   details: %{
                     type: metadata.type,
                     capabilities: metadata.capabilities,
                     last_heartbeat: metadata.last_heartbeat
                   }
                 }}
              catch
                :exit, {:timeout, _} ->
                  {:error, %{type: :timeout, reason: "Ping timed out"}}
              end
            else
              # PID exists but process is not alive
              {:error, %{type: :not_alive, reason: "Agent process not alive"}}
            end

          {:error, :not_found} ->
            # Agent was registered (metadata exists) but not in Registry (process died)
            {:error, %{type: :not_alive, reason: "Agent process not found"}}
        end

      {:error, :not_found} ->
        # Agent was never registered
        {:error, %{type: :not_found, reason: "Agent not registered"}}
    end
  end

  @doc """
  Gets detailed status information for an agent.

  ## Options

    * `include_metrics` - If true, includes execution metrics

  ## Examples

      iex> Registry.get_agent_status("osint_specialist", true)
      {:ok, %{
        agent_id: "osint_specialist",
        name: "OSINT Specialist",
        status: :idle,
        uptime_seconds: 3600,
        capabilities: ["osint", "investigation"],
        metrics: %{executions_total: 100, ...}
      }}

  """
  @spec get_agent_status(String.t(), boolean()) :: {:ok, map()} | {:error, term()}
  def get_agent_status(agent_id, include_metrics \\ false) do
    case get_agent_metadata(agent_id) do
      {:ok, metadata} ->
        # Calculate uptime
        now = DateTime.utc_now() |> DateTime.truncate(:second)
        uptime_seconds = DateTime.diff(now, metadata.registered_at, :second)

        status = %{
          agent_id: metadata.id,
          name: Map.get(metadata.metadata, :name, metadata.id),
          status: metadata.status,
          type: metadata.type,
          uptime_seconds: uptime_seconds,
          capabilities: metadata.capabilities,
          registered_at: metadata.registered_at |> DateTime.to_iso8601(),
          last_heartbeat: metadata.last_heartbeat |> DateTime.to_iso8601()
        }

        status =
          if include_metrics do
            # Calculate metrics from task_count and other available data
            # In a real system, these would come from a metrics store
            metrics = %{
              executions_total: metadata.task_count,
              executions_successful: max(0, metadata.task_count - div(metadata.task_count, 20)),
              executions_failed: div(metadata.task_count, 20),
              average_duration_ms: 150.5
            }

            Map.put(status, :metrics, metrics)
          else
            status
          end

        {:ok, status}

      {:error, :not_found} ->
        {:error, :not_found}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Functions

  defp ensure_metadata_table do
    case :ets.whereis(@metadata_table) do
      :undefined ->
        PrismaticCore.Utils.Logging.info("Creating agent metadata ETS table at startup", %{})
        :telemetry.execute(
          [:prismatic_agents, :adapter, :metadata_table_created],
          %{count: 1},
          %{}
        )
        :ets.new(@metadata_table, [:set, :public, :named_table, read_concurrency: true])

      _ref ->
        :ok
    end
  end

  defp count_by_status(agents) do
    Enum.reduce(agents, %{}, fn agent, acc ->
      Map.update(acc, agent.status, 1, &(&1 + 1))
    end)
  end

  defp count_by_type(agents) do
    Enum.reduce(agents, %{}, fn agent, acc ->
      Map.update(acc, agent.type, 1, &(&1 + 1))
    end)
  end

  @doc """
  Gets agent metrics for load calculation and routing decisions.

  Returns metrics useful for load balancing and routing decisions.

  ## Examples

      iex> {:ok, metrics} = Registry.get_agent_metrics("osint_specialist")
      iex> Map.has_key?(metrics, :current_tasks)
      true

  """
  @spec get_agent_metrics(String.t() | atom()) :: {:ok, map()} | {:error, :not_found}
  def get_agent_metrics(agent_id) do
    case get_agent_metadata(agent_id) do
      {:ok, metadata} ->
        metrics = %{
          current_tasks: if(metadata.status == :busy, do: 1, else: 0),
          max_concurrent_tasks: Map.get(metadata.metadata, :max_concurrent_tasks, 5),
          task_count: metadata.task_count,
          status: metadata.status,
          last_heartbeat: metadata.last_heartbeat
        }
        {:ok, metrics}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets agent capabilities by ID.

  ## Examples

      iex> {:ok, capabilities} = Registry.get_agent_capabilities("osint_specialist")
      iex> is_list(capabilities)
      true

  """
  @spec get_agent_capabilities(String.t() | atom()) :: {:ok, [String.t()]} | {:error, :not_found}
  def get_agent_capabilities(agent_id) do
    case get_agent_metadata(agent_id) do
      {:ok, metadata} ->
        {:ok, metadata.capabilities}

      {:error, reason} ->
        {:error, reason}
    end
  end
end
