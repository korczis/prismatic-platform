defmodule Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent do
  @moduledoc """
  Agent for court case searches (Infosoud).

  **The client behind it is not implemented.** `Clients.CourtCases` answers every lookup
  with `{:error, :not_implemented}` (Infosoud has no party-name search; see that module), so
  every task fails with that reason and publishes nothing to the blackboard. A failed task
  means "court proceedings not checked", never "no court proceedings".

  ## Configuration

  The client module is read at run time, on every task, from

      config :prismatic, Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent, client: MyClient

  The default is `Clients.CourtCases`. `MyClient` must export the same functions; tests use
  this to drive the result path with a client that answers.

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

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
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

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent
      CourtCasesAgent.search("12345678", "ACME Corporation")
      # => {:ok, %{source: :court_cases, data: %{civil: [...], criminal: [...], ...}}}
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

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent
      CourtCasesAgent.execute_task(%{
        investigation_id: "inv-123",
        entity_id: "ACME Corporation",
        entity_type: :company
      })
      # => {:ok, %{source: :court_cases, data: %{civil: [...], ...}}}
  """
  @spec execute_task(map()) :: {:ok, map()} | {:error, term()}
  def execute_task(task_params) do
    GenServer.call(__MODULE__, {:execute_task, task_params}, @timeout)
  end

  @doc """
  Health check for the agent.

  Returns `:healthy` if the agent and underlying client are operational.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent
      CourtCasesAgent.health_check()
      # => {:ok, %{status: :healthy, client_status: :healthy}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  @doc """
  Register this agent with PrismaticAgents system.

  ## Examples

      iex> {:ok, agent_id} = Prismatic.OSINT.CzechLegal.Agents.CourtCasesAgent.register_with_system()
      iex> is_binary(agent_id)
      true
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

          # Publish result to MCP Blackboard for cross-agent coordination
          if investigation_id do
            BlackboardPublisher.publish_agent_result(
              investigation_id,
              "court_cases_agent",
              data,
              confidence: calculate_confidence(data)
            )
          end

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
        last_task_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, result, new_state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    client_health =
      case client().health_check() do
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

  defp client do
    :prismatic |> Application.get_env(__MODULE__, []) |> Keyword.get(:client, CourtCases)
  end

  defp execute_search(%{entity_id: entity_id, entity_type: _entity_type} = _params)
       when is_binary(entity_id) and entity_id != "" do
    # All three case types; any failure fails the task (no partial "clean" result).
    Logger.info("CourtCasesAgent searching for entity: #{entity_id}")

    client = client()

    with {:ok, civil_cases} <- client.search_civil(entity_id),
         {:ok, criminal_cases} <- client.search_criminal(entity_id),
         {:ok, admin_cases} <- client.search_administrative(entity_id) do
      total_cases = length(civil_cases) + length(criminal_cases) + length(admin_cases)

      Logger.info("CourtCasesAgent found #{total_cases} cases for #{entity_id}")

      {:ok,
       %{
         civil: parse_cases(civil_cases, :civil),
         criminal: parse_cases(criminal_cases, :criminal),
         administrative: parse_cases(admin_cases, :administrative),
         total_cases: total_cases,
         retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
       }}
    else
      {:error, reason} ->
        Logger.error("CourtCasesAgent search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Without an entity name (missing, nil, empty or not a string) there is nothing to
  # search, and the client's is_binary guard would raise and crash the agent.
  defp execute_search(_params), do: {:error, :invalid_task}

  defp parse_cases(cases_data, case_type) when is_list(cases_data) do
    cases_data
    |> Enum.map(&parse_case(&1, case_type))
    |> Enum.reject(&is_nil/1)
  end

  defp parse_case(case_map, case_type) when is_map(case_map) do
    # Production parsing - transform client data into structured format
    # Client already performs HTML parsing with Floki, we just normalize the structure
    %{
      case_number: Map.get(case_map, :case_number),
      case_type: case_type,
      court_name: Map.get(case_map, :court_name) || Map.get(case_map, :court),
      filing_date: normalize_date(Map.get(case_map, :filing_date)),
      status: normalize_case_status(Map.get(case_map, :status, "unknown")),
      participants: normalize_participants(Map.get(case_map, :participants, [])),
      subject: Map.get(case_map, :subject) || Map.get(case_map, :description),
      judge: Map.get(case_map, :judge),
      last_update: normalize_date(Map.get(case_map, :last_update)),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_case(_, _), do: nil

  defp normalize_date(nil), do: nil
  defp normalize_date(%Date{} = date), do: date

  defp normalize_date(date_string) when is_binary(date_string) do
    # Parse Czech date format: "DD.MM.YYYY"
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_string) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        case Date.from_iso8601(date_string) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  defp normalize_case_status(status) when is_binary(status) do
    # Normalize Czech court case status terms
    status_lower = String.downcase(status)

    cond do
      String.contains?(status_lower, ["aktivní", "probíhá", "pending", "active"]) ->
        "active"

      String.contains?(status_lower, ["ukončeno", "concluded", "finished", "closed"]) ->
        "concluded"

      String.contains?(status_lower, ["pozastaveno", "suspended"]) ->
        "suspended"

      String.contains?(status_lower, ["odloženo", "postponed"]) ->
        "postponed"

      String.contains?(status_lower, ["zamítnuto", "rejected", "dismissed"]) ->
        "rejected"

      true ->
        status
    end
  end

  defp normalize_case_status(status), do: to_string(status)

  defp normalize_participants(participants) when is_list(participants) do
    Enum.map(participants, &normalize_participant/1)
  end

  defp normalize_participants(_), do: []

  defp normalize_participant(participant) when is_map(participant) do
    %{
      name: Map.get(participant, :name) || Map.get(participant, "name"),
      role:
        normalize_participant_role(Map.get(participant, :role) || Map.get(participant, "role")),
      type: Map.get(participant, :type) || Map.get(participant, "type"),
      ico: Map.get(participant, :ico) || Map.get(participant, "ico")
    }
  end

  defp normalize_participant(participant) when is_binary(participant),
    do: %{name: participant, role: "unknown"}

  defp normalize_participant(_), do: %{name: "Unknown", role: "unknown"}

  defp normalize_participant_role(nil), do: "unknown"

  defp normalize_participant_role(role) when is_binary(role) do
    role_lower = String.downcase(role)

    cond do
      String.contains?(role_lower, ["žalobce", "plaintiff", "истец"]) -> "plaintiff"
      String.contains?(role_lower, ["žalovaný", "defendant", "ответчик"]) -> "defendant"
      String.contains?(role_lower, ["účastník", "participant"]) -> "participant"
      String.contains?(role_lower, ["svědek", "witness"]) -> "witness"
      String.contains?(role_lower, ["znalec", "expert"]) -> "expert"
      true -> role
    end
  end

  defp normalize_participant_role(role), do: to_string(role)

  # Calculate confidence score based on data quality
  defp calculate_confidence(data) do
    base_confidence = 0.7

    # Increase confidence based on data completeness
    cases_bonus = if data.total_cases > 0, do: 0.15, else: 0.0
    civil_bonus = if data.civil != [], do: 0.05, else: 0.0
    criminal_bonus = if data.criminal != [], do: 0.05, else: 0.0
    admin_bonus = if data.administrative != [], do: 0.05, else: 0.0

    min(1.0, base_confidence + cases_bonus + civil_bonus + criminal_bonus + admin_bonus)
  end
end
