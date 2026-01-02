defmodule PrismaticCompliance.IRContext.InMemoryImplementation do
  @moduledoc """
  In-memory implementation of IRContext for testing.

  This module provides a fully functional test implementation that stores
  data in ETS tables, allowing comprehensive testing of compliance modules
  without requiring actual IR/PVM system integration.
  """

  @behaviour PrismaticCompliance.IRContext

  use GenServer
  require Logger

  defstruct [
    :investigations_table,
    :artifacts_table,
    :pvm_executions_table,
    :events_table
  ]

  # Client API

  @spec start_link(list()) :: {:ok, pid()} | {:error, term()}
  @doc """
  Starts link.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.start_link(arg_1)
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.start_link(arg_2)
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.start_link(arg_3)
    result
  """
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @spec seed_test_data(term(), list() | map()) :: term()
  @doc """
  Executes seed test data.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.seed_test_data(arg_1, arg_1)
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.seed_test_data(arg_2, arg_2)
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.seed_test_data(arg_3, arg_3)
    result
  """
  def seed_test_data(server \\ __MODULE__, data) do
    GenServer.call(server, {:seed_test_data, data})
  end

  @spec reset(term()) :: term()
  @doc """
  Executes reset.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.reset(arg_1)
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.reset(arg_2)
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.reset(arg_3)
    result
  """
  def reset(server \\ __MODULE__) do
    GenServer.call(server, :reset)
  end

  # IRContext implementation

  @impl true
  @spec get_investigation(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets investigation given investigation id.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_investigation("id_1")
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_investigation("id_2")
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_investigation("id_3")
    {:ok, result}
  """
  def get_investigation(investigation_id) do
    get_investigation(__MODULE__, investigation_id)
  end

  def get_investigation(server, investigation_id) do
    GenServer.call(server, {:get_investigation, investigation_id})
  end

  @impl true
  @spec list_investigations(term()) :: list()
  @doc """
  Lists investigations given criteria.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.list_investigations(arg_1)
    [...]

iex> PrismaticCompliance.IRContext.InMemoryImplementation.list_investigations(arg_2)
    [...]

iex> PrismaticCompliance.IRContext.InMemoryImplementation.list_investigations(arg_3)
    [...]
  """
  def list_investigations(criteria) do
    list_investigations(__MODULE__, criteria)
  end

  def list_investigations(server, criteria) do
    GenServer.call(server, {:list_investigations, criteria})
  end

  @impl true
  @spec get_investigation_artifacts(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets investigation artifacts given investigation id.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_investigation_artifacts("id_1")
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_investigation_artifacts("id_2")
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_investigation_artifacts("id_3")
    {:ok, result}
  """
  def get_investigation_artifacts(investigation_id) do
    get_investigation_artifacts(__MODULE__, investigation_id)
  end

  def get_investigation_artifacts(server, investigation_id) do
    GenServer.call(server, {:get_investigation_artifacts, investigation_id})
  end

  @impl true
  @spec get_pvm_execution_data(String.t() | integer()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets pvm execution data given investigation id.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_pvm_execution_data("id_1")
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_pvm_execution_data("id_2")
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_pvm_execution_data("id_3")
    {:ok, result}
  """
  def get_pvm_execution_data(investigation_id) do
    get_pvm_execution_data(__MODULE__, investigation_id)
  end

  def get_pvm_execution_data(server, investigation_id) do
    GenServer.call(server, {:get_pvm_execution_data, investigation_id})
  end

  @impl true
  @spec get_system_health() :: {:ok, term()} | {:error, term()}
  @doc """
  Gets system health.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_system_health()
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_system_health()
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_system_health()
    {:ok, result}
  """
  def get_system_health() do
    get_system_health(__MODULE__)
  end

  def get_system_health(server) do
    GenServer.call(server, :get_system_health)
  end

  @impl true
  @spec get_compliance_events(term(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets compliance events given since and given filters.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_compliance_events(arg_1, arg_1)
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_compliance_events(arg_2, arg_2)
    {:ok, result}

iex> PrismaticCompliance.IRContext.InMemoryImplementation.get_compliance_events(arg_3, arg_3)
    {:ok, result}
  """
  def get_compliance_events(since, filters) do
    get_compliance_events(__MODULE__, since, filters)
  end

  def get_compliance_events(server, since, filters) do
    GenServer.call(server, {:get_compliance_events, since, filters})
  end

  @impl true
  @spec search_investigations(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search investigations.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.search_investigations(arg_1, [])
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.search_investigations(arg_2, [])
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.search_investigations(arg_3, [])
    result
  """
  def search_investigations(query, opts) do
    search_investigations(__MODULE__, query, opts)
  end

  def search_investigations(server, query, opts) do
    GenServer.call(server, {:search_investigations, query, opts})
  end

  # GenServer implementation

  @impl true
  @spec init(list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Initializes  given  opts.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.init([])
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.init([])
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.init([])
    result
  """
  def init(_opts) do
    # Use unique table names to avoid conflicts in concurrent tests
    unique_id = :erlang.unique_integer([:positive])

    state = %__MODULE__{
      investigations_table: :ets.new(:"investigations_#{unique_id}", [:set, :protected]),
      artifacts_table: :ets.new(:"artifacts_#{unique_id}", [:set, :protected]),
      pvm_executions_table: :ets.new(:"pvm_executions_#{unique_id}", [:set, :protected]),
      events_table: :ets.new(:"events_#{unique_id}", [:set, :protected])
    }

    seed_default_test_data(state)

    {:ok, state}
  end

  @impl true
  def handle_call({:get_investigation, investigation_id}, _from, state) do
    case :ets.lookup(state.investigations_table, investigation_id) do
      [{^investigation_id, investigation}] -> {:reply, {:ok, investigation}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:list_investigations, criteria}, _from, state) do
    investigations = :ets.tab2list(state.investigations_table)

    filtered_investigations =
      investigations
      |> Enum.map(&elem(&1, 1))  # Extract investigation data
      |> Enum.filter(&matches_criteria?(&1, criteria))

    {:reply, {:ok, filtered_investigations}, state}
  end

  @impl true
  def handle_call({:get_investigation_artifacts, investigation_id}, _from, state) do
    artifacts =
      :ets.tab2list(state.artifacts_table)
      |> Enum.filter(fn {_key, artifact} ->
        artifact.investigation_id == investigation_id
      end)
      |> Enum.map(&elem(&1, 1))

    {:reply, {:ok, artifacts}, state}
  end

  @impl true
  def handle_call({:get_pvm_execution_data, investigation_id}, _from, state) do
    case :ets.lookup(state.pvm_executions_table, investigation_id) do
      [{^investigation_id, execution_data}] -> {:reply, {:ok, execution_data}, state}
      [] -> {:reply, {:error, :not_found}, state}
    end
  end

  @impl true
  def handle_call({:seed_test_data, data}, _from, state) do
    seed_data(data, state)
    {:reply, :ok, state}
  end

  @impl true
  @spec handle_call(term(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  @doc """
  Handles call given  from and given state.

iex> PrismaticCompliance.IRContext.InMemoryImplementation.handle_call(arg_1, arg_1, %{})
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.handle_call(arg_2, arg_2, %{})
    result

iex> PrismaticCompliance.IRContext.InMemoryImplementation.handle_call(arg_3, arg_3, %{})
    result
  """
  def handle_call(:get_system_health, _from, state) do
    # Simulate realistic system health
    health_data = %{
      timestamp: DateTime.utc_now(),
      overall_status: :healthy,
      components: %{
        ir_system: %{
          status: :healthy,
          response_time_ms: 25,
          investigations_active: count_investigations_by_status(:in_progress, state),
          investigations_queued: count_investigations_by_status(:queued, state)
        },
        pvm_system: %{
          status: :healthy,
          response_time_ms: 8,
          workflows_running: count_pvm_executions_by_status(:running, state),
          workflows_queued: count_pvm_executions_by_status(:queued, state)
        },
        database: %{
          status: :healthy,
          connection_pool_available: 20,
          connection_pool_total: 20,
          query_avg_time_ms: 3
        }
      },
      metrics: %{
        investigations_completed_24h: count_investigations_completed_since(hours_ago(24), state),
        investigations_failed_24h: count_investigations_failed_since(hours_ago(24), state),
        system_uptime_hours: 72,
        disk_usage_percent: 23
      }
    }

    {:reply, {:ok, health_data}, state}
  end

  @impl true
  def handle_call({:get_compliance_events, since, filters}, _from, state) do
    events =
      :ets.tab2list(state.events_table)
      |> Enum.map(&elem(&1, 1))
      |> Enum.filter(&(DateTime.compare(&1.timestamp, since) == :gt))
      |> Enum.filter(&matches_event_filters?(&1, filters))
      |> Enum.sort_by(& &1.timestamp, {:desc, DateTime})

    {:reply, {:ok, events}, state}
  end

  @impl true
  def handle_call({:search_investigations, query, _opts}, _from, state) do
    investigations = :ets.tab2list(state.investigations_table)

    search_results =
      investigations
      |> Enum.map(&elem(&1, 1))
      |> Enum.map(&create_search_result(&1, query))
      |> Enum.filter(&(&1.relevance_score > 0))
      |> Enum.sort_by(& &1.relevance_score, :desc)

    {:reply, {:ok, search_results}, state}
  end

  @impl true
  def handle_call(:reset, _from, state) do
    :ets.delete_all_objects(state.investigations_table)
    :ets.delete_all_objects(state.artifacts_table)
    :ets.delete_all_objects(state.pvm_executions_table)
    :ets.delete_all_objects(state.events_table)

    seed_default_test_data(state)

    {:reply, :ok, state}
  end

  # Private functions

  defp matches_criteria?(investigation, criteria) do
    Enum.all?(criteria, fn {key, value} ->
      case key do
        :status -> investigation.status == value
        :type -> investigation.type == value
        :target_type -> get_in(investigation, [:metadata, :target_type]) == value
        :since -> DateTime.compare(investigation.created_at, value) == :gt
        :before -> DateTime.compare(investigation.created_at, value) == :lt
        _ -> true
      end
    end)
  end

  defp matches_event_filters?(event, filters) do
    Enum.all?(filters, fn {key, value} ->
      case key do
        :type -> event.type == value
        :investigation_id -> event.investigation_id == value
        :severity -> get_in(event, [:metadata, :severity]) == value
        _ -> true
      end
    end)
  end

  defp create_search_result(investigation, query) do
    relevance_score = calculate_relevance_score(investigation, query)

    %{
      id: "search-result-#{investigation.id}",
      relevance_score: relevance_score,
      investigation: investigation
    }
  end

  defp calculate_relevance_score(investigation, query) when is_binary(query) do
    query_lower = String.downcase(query)
    target_match = if String.contains?(String.downcase(investigation.target), query_lower), do: 0.8, else: 0.0
    type_match = if String.contains?(Atom.to_string(investigation.type), query_lower), do: 0.3, else: 0.0

    target_match + type_match
  end

  defp calculate_relevance_score(investigation, %{} = query_map) do
    # Structured query matching
    matches =
      Enum.count(query_map, fn {key, value} ->
        case key do
          :status -> investigation.status == value
          :type -> investigation.type == value
          :target -> String.contains?(String.downcase(investigation.target), String.downcase(value))
          _ -> false
        end
      end)

    matches / map_size(query_map)
  end

  defp calculate_relevance_score(_, _), do: 0.0

  defp count_investigations_by_status(status, state) do
    :ets.tab2list(state.investigations_table)
    |> Enum.count(fn {_id, investigation} -> investigation.status == status end)
  end

  defp count_pvm_executions_by_status(status, state) do
    :ets.tab2list(state.pvm_executions_table)
    |> Enum.count(fn {_id, execution} -> execution.status == status end)
  end

  defp count_investigations_completed_since(since_datetime, state) do
    :ets.tab2list(state.investigations_table)
    |> Enum.count(fn {_id, investigation} ->
      investigation.status == :completed and
      DateTime.compare(investigation.updated_at, since_datetime) == :gt
    end)
  end

  defp count_investigations_failed_since(since_datetime, state) do
    :ets.tab2list(state.investigations_table)
    |> Enum.count(fn {_id, investigation} ->
      investigation.status == :failed and
      DateTime.compare(investigation.updated_at, since_datetime) == :gt
    end)
  end

  defp hours_ago(hours) do
    DateTime.utc_now() |> DateTime.add(-hours, :hour)
  end

  defp seed_default_test_data(state) do
    now = DateTime.utc_now()

    # Seed investigations
    investigations = [
      %{
        id: "inv-001",
        status: :completed,
        type: :person_investigation,
        target: "john-doe",
        created_at: DateTime.add(now, -48, :hour),
        updated_at: DateTime.add(now, -6, :hour),
        metadata: %{priority: :high, compliance_relevant: true, target_type: :person}
      },
      %{
        id: "inv-002",
        status: :in_progress,
        type: :company_investigation,
        target: "acme-corp",
        created_at: DateTime.add(now, -24, :hour),
        updated_at: DateTime.add(now, -2, :hour),
        metadata: %{priority: :medium, compliance_relevant: true, target_type: :company}
      },
      %{
        id: "inv-003",
        status: :queued,
        type: :domain_investigation,
        target: "suspicious-domain.com",
        created_at: DateTime.add(now, -2, :hour),
        updated_at: DateTime.add(now, -2, :hour),
        metadata: %{priority: :low, compliance_relevant: false, target_type: :domain}
      }
    ]

    Enum.each(investigations, fn inv ->
      :ets.insert(state.investigations_table, {inv.id, inv})
    end)

    # Seed artifacts
    artifacts = [
      %{
        id: "artifact-001",
        investigation_id: "inv-001",
        type: :document,
        source: :public_records,
        relevance_score: 0.95,
        extracted_at: DateTime.add(now, -12, :hour)
      },
      %{
        id: "artifact-002",
        investigation_id: "inv-001",
        type: :analysis_result,
        source: :llm_analysis,
        confidence: 0.87,
        extracted_at: DateTime.add(now, -8, :hour)
      }
    ]

    Enum.each(artifacts, fn artifact ->
      :ets.insert(state.artifacts_table, {artifact.id, artifact})
    end)

    # Seed PVM executions
    pvm_executions = [
      %{
        investigation_id: "inv-001",
        workflow_id: "person-investigation-v2",
        execution_id: "exec-inv-001",
        status: :completed,
        started_at: DateTime.add(now, -36, :hour),
        completed_at: DateTime.add(now, -6, :hour),
        steps_completed: 12,
        steps_total: 12,
        performance_metrics: %{
          total_execution_time_ms: 108_000_000,  # 30 hours
          steps_avg_time_ms: 9_000_000,          # 2.5 hours per step
          memory_peak_mb: 1024,
          cpu_utilization_avg: 0.45
        }
      },
      %{
        investigation_id: "inv-002",
        workflow_id: "company-investigation-v3",
        execution_id: "exec-inv-002",
        status: :running,
        started_at: DateTime.add(now, -18, :hour),
        completed_at: nil,
        steps_completed: 8,
        steps_total: 15,
        performance_metrics: %{
          total_execution_time_ms: 64_800_000,   # 18 hours
          steps_avg_time_ms: 8_100_000,          # 2.25 hours per step
          memory_peak_mb: 756,
          cpu_utilization_avg: 0.52
        }
      }
    ]

    Enum.each(pvm_executions, fn execution ->
      :ets.insert(state.pvm_executions_table, {execution.investigation_id, execution})
    end)

    # Seed events
    events = [
      %{
        id: "event-001",
        type: :investigation_completed,
        investigation_id: "inv-001",
        timestamp: DateTime.add(now, -6, :hour),
        metadata: %{
          investigation_type: :person_investigation,
          compliance_impact: :medium,
          requires_review: false
        }
      },
      %{
        id: "event-002",
        type: :critical_finding,
        investigation_id: "inv-002",
        timestamp: DateTime.add(now, -3, :hour),
        metadata: %{
          severity: :high,
          requires_immediate_action: true,
          finding_type: :sanctions_match
        }
      },
      %{
        id: "event-003",
        type: :system_alert,
        investigation_id: nil,
        timestamp: DateTime.add(now, -1, :hour),
        metadata: %{
          alert_type: :performance_degradation,
          component: :pvm_system,
          severity: :medium
        }
      }
    ]

    Enum.each(events, fn event ->
      :ets.insert(state.events_table, {event.id, event})
    end)
  end

  defp seed_data(data, state) do
    case data do
      %{investigations: investigations} when is_list(investigations) ->
        Enum.each(investigations, fn inv ->
          :ets.insert(state.investigations_table, {inv.id, inv})
        end)

      %{artifacts: artifacts} when is_list(artifacts) ->
        Enum.each(artifacts, fn artifact ->
          :ets.insert(state.artifacts_table, {artifact.id, artifact})
        end)

      %{pvm_executions: executions} when is_list(executions) ->
        Enum.each(executions, fn execution ->
          :ets.insert(state.pvm_executions_table, {execution.investigation_id, execution})
        end)

      %{events: events} when is_list(events) ->
        Enum.each(events, fn event ->
          :ets.insert(state.events_table, {event.id, event})
        end)

      _ -> :ok
    end
  end
end