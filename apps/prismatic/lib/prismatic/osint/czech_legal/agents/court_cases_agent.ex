defmodule Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent do
  @moduledoc """
  Agent for court case searches via justice.cz InfoSoud portal.

  Capabilities:
  - Civil case searches
  - Criminal case searches
  - Administrative case searches
  - Case detail retrieval with participant lists

  Note: HTML parsing required - justice.cz has NO published API.

  ## Task Structure

      %{
        investigation_id: String.t(),
        entity_id: String.t(),  # ICO or name
        entity_type: :individual | :company
      }

  ## Returns

      {:ok, %{
        source: :court_cases,
        data: %{
          civil: [%CourtCase{}],
          criminal: [%CourtCase{}],
          administrative: [%CourtCase{}],
          total_cases: integer(),
          retrieved_at: DateTime.t()
        }
      }}
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechLegal.Clients.CourtCases

  # Very conservative for scraping (reserved for future use)
  # 45 seconds (longer for HTML parsing)
  @timeout 45_000
  # Rate limit: 10 requests per minute
  @rate_limit 10

  # Client API

  @doc """
  Start the CourtCasesAgent GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Search for court cases by entity ID and optional entity name.

  This is a simplified interface used by parallel coordinator.
  Wraps execute_task/1 with a simpler API.

  ## Parameters

  - `entity_id` - Entity identifier (IČO or name)
  - `entity_name` - Optional entity name for enhanced search (can be nil)

  ## Returns

  - `{:ok, result}` - Search successful with data
  - `{:error, reason}` - Search failed

  ## Examples

      iex> CourtCasesAgent.search("12345678", "ACME Corporation")
      {:ok, %{source: :court_cases, data: %{civil: [...], ...}}}
  """
  @spec search(String.t(), String.t() | nil) :: {:ok, map()} | {:error, term()}
  def search(entity_id, entity_name \\ nil) when is_binary(entity_id) do
    # Use entity_name if provided, otherwise use entity_id
    search_identifier = entity_name || entity_id

    execute_task(%{
      investigation_id: "parallel_#{System.unique_integer([:positive])}",
      entity_id: search_identifier,
      # Default to company, can be enhanced later
      entity_type: :company
    })
  end

  @doc """
  Execute a court case search task.

  ## Parameters

  - `task_params` - Map with investigation_id, entity_id, entity_type

  ## Returns

  - `{:ok, result}` - Search successful
  - `{:error, reason}` - Search failed

  ## Examples

      iex> CourtCasesAgent.execute_task(%{
      ...>   investigation_id: "inv-123",
      ...>   entity_id: "ACME Corporation",
      ...>   entity_type: :company
      ...> })
      {:ok, %{source: :court_cases, data: %{civil: [...], ...}}}
  """
  @spec execute_task(map()) :: {:ok, map()} | {:error, term()}
  def execute_task(task_params) do
    GenServer.call(__MODULE__, {:execute_task, task_params}, @timeout)
  end

  @doc """
  Health check for the agent.

  Returns `:healthy` if the agent and underlying client are operational.

  ## Examples

      iex> CourtCasesAgent.health_check()
      {:ok, %{status: :healthy, client_status: :healthy}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  @doc """
  Register this agent with PrismaticAgents system.

  ## Examples

      iex> CourtCasesAgent.register_with_system()
      {:ok, agent_id}
  """
  @spec register_with_system() :: {:ok, String.t()} | {:error, term()}
  def register_with_system do
    agent_id = "court_cases_agent_#{:erlang.unique_integer([:positive])}"

    agent_spec = %{
      id: agent_id,
      type: "osint_court",
      capabilities: ["civil_search", "criminal_search", "administrative_search"],
      metadata: %{
        source: "justice_cz",
        rate_limit: @rate_limit,
        requires_html_parsing: true,
        description: "Czech court cases search agent via justice.cz"
      }
    }

    :ok = PrismaticAgents.Registry.register_agent(self(), agent_spec)

    {:ok, agent_id}
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("CourtCasesAgent started")

    # Register with PrismaticAgents.Registry
    agent_spec = %{
      id: "court_cases_agent",
      type: "osint_court",
      capabilities: ["civil_search", "criminal_search", "administrative_search"],
      metadata: %{
        source: "justice_cz",
        rate_limit: @rate_limit,
        requires_html_parsing: true,
        description: "Czech court cases search agent via justice.cz"
      }
    }

    :ok = PrismaticAgents.Registry.register_agent(self(), agent_spec)

    :telemetry.execute(
      [:prismatic_osint, :agent, :started],
      %{system_time: System.system_time()},
      %{agent: __MODULE__}
    )

    {:ok, %{tasks_processed: 0, last_task_at: nil}}
  end

  @impl true
  def handle_call({:execute_task, task_params}, _from, state) do
    start_time = System.monotonic_time(:microsecond)
    investigation_id = Map.get(task_params, :investigation_id)

    Logger.info("CourtCasesAgent executing task for investigation: #{investigation_id}")

    :telemetry.execute(
      [:prismatic_osint, :agent, :task_started],
      %{system_time: System.system_time()},
      %{agent: __MODULE__, investigation_id: investigation_id}
    )

    result =
      case execute_search(task_params) do
        {:ok, data} ->
          duration = System.monotonic_time(:microsecond) - start_time

          :telemetry.execute(
            [:prismatic_osint, :agent, :completed],
            %{duration: duration, result_count: data.total_cases},
            %{agent: __MODULE__, investigation_id: investigation_id}
          )

          {:ok,
           %{
             source: :court_cases,
             data: data
           }}

        {:error, reason} = error ->
          :telemetry.execute(
            [:prismatic_osint, :agent, :failed],
            %{system_time: System.system_time()},
            %{agent: __MODULE__, error: reason, investigation_id: investigation_id}
          )

          error
      end

    new_state = %{
      state
      | tasks_processed: state.tasks_processed + 1,
        last_task_at: DateTime.utc_now()
    }

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    client_health =
      case CourtCases.health_check() do
        {:ok, :healthy} -> :healthy
        {:error, _} -> :unhealthy
      end

    agent_health = if Process.alive?(self()), do: :healthy, else: :unhealthy

    overall_status =
      if agent_health == :healthy and client_health == :healthy do
        :healthy
      else
        :unhealthy
      end

    health_data = %{
      status: overall_status,
      agent_status: agent_health,
      client_status: client_health,
      tasks_processed: state.tasks_processed,
      last_task_at: state.last_task_at
    }

    {:reply, {:ok, health_data}, state}
  end

  # Private Functions

  defp execute_search(%{entity_id: entity_id, entity_type: _entity_type} = _params) do
    # Search across all case types
    # TODO(PLAT-1161): Phase 2.5 - Implement HTML parsing for justice.cz [priority:high, misc]
    # For now, return empty results as the client returns empty lists

    Logger.info("CourtCasesAgent searching for entity: #{entity_id}")
    Logger.warning("HTML parsing not yet implemented - returning empty results")

    with {:ok, civil_cases} <- CourtCases.search_civil(entity_id),
         {:ok, criminal_cases} <- CourtCases.search_criminal(entity_id),
         {:ok, admin_cases} <- CourtCases.search_administrative(entity_id) do
      total_cases = length(civil_cases) + length(criminal_cases) + length(admin_cases)

      {:ok,
       %{
         civil: parse_cases(civil_cases, :civil),
         criminal: parse_cases(criminal_cases, :criminal),
         administrative: parse_cases(admin_cases, :administrative),
         total_cases: total_cases,
         retrieved_at: DateTime.utc_now(),
         note: "HTML parsing not implemented - data may be incomplete"
       }}
    else
      {:error, reason} ->
        Logger.error("CourtCasesAgent search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp parse_cases(cases_data, case_type) when is_list(cases_data) do
    cases_data
    |> Enum.map(&parse_case(&1, case_type))
    |> Enum.reject(&is_nil/1)
  end

  defp parse_case(case_map, case_type) when is_map(case_map) do
    # TODO(PLAT-1162): Phase 2.5 - Implement proper HTML parsing [priority:high, misc]
    # Transform raw API/HTML data into structured format
    %{
      case_number: Map.get(case_map, :case_number),
      case_type: case_type,
      court_name: Map.get(case_map, :court_name),
      filing_date: Map.get(case_map, :filing_date),
      status: Map.get(case_map, :status, "unknown"),
      participants: Map.get(case_map, :participants, []),
      subject: Map.get(case_map, :subject),
      retrieved_at: DateTime.utc_now()
    }
  end

  defp parse_case(_, _), do: nil
end
