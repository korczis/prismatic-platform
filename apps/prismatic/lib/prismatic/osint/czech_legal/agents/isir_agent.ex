defmodule Prismatic.OSINT.CzechLegal.Agents.ISIRAgent do
  @moduledoc """
  Agent for insolvency proceeding searches (ISIR - isir.justice.cz).

  Capabilities:
  - Insolvency proceeding searches (bankruptcy, restructuring, debt relief)
  - Debtor information retrieval
  - Court and administrator/trustee details
  - Creditor claims and amounts
  - Proceeding status tracking

  Integrates with PrismaticAgents for distributed task execution.

  ## Architecture

  This agent wraps the ISIR client and provides GenServer-based
  concurrent task execution with rate limiting and telemetry.

  ## Task Structure

      %{
        investigation_id: String.t(),
        entity_id: String.t(),  # ICO or name
        entity_type: :individual | :company
      }

  ## Returns

      {:ok, %{
        source: :isir,
        data: %{
          proceedings: [%ISIRProceeding{}],
          active_count: integer(),
          total_debt: Decimal.t(),
          retrieved_at: DateTime.t()
        }
      }}
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechLegal.Clients.ISIR
  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  # 45 seconds (longer for ISIR)
  @timeout 45_000
  # Rate limit: 10 requests per minute
  @rate_limit 10

  # Client API

  @doc """
  Start the ISIRAgent GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Search for insolvency proceedings by entity ID.

  This is a simplified interface used by parallel coordinator.
  Wraps execute_task/1 with a simpler API.

  ## Parameters

  - `entity_id` - Entity identifier (IČO or name)

  ## Returns

  - `{:ok, result}` - Search successful with data
  - `{:error, reason}` - Search failed

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.ISIRAgent
      ISIRAgent.search("12345678")
      # => {:ok, %{source: :isir, data: %{proceedings: [...], ...}}}
  """
  @spec search(String.t()) :: {:ok, map()} | {:error, term()}
  def search(entity_id) when is_binary(entity_id) do
    execute_task(%{
      investigation_id: "parallel_#{System.unique_integer([:positive])}",
      entity_id: entity_id,
      # Default to company, can be enhanced later
      entity_type: :company
    })
  end

  @doc """
  Execute an insolvency proceeding search task.

  ## Parameters

  - `task_params` - Map with investigation_id, entity_id, entity_type

  ## Returns

  - `{:ok, result}` - Search successful
  - `{:error, reason}` - Search failed

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.ISIRAgent
      ISIRAgent.execute_task(%{
        investigation_id: "inv-123",
        entity_id: "12345678",
        entity_type: :company
      })
      # => {:ok, %{source: :isir, data: %{proceedings: [...], ...}}}
  """
  @spec execute_task(map()) :: {:ok, map()} | {:error, term()}
  def execute_task(task_params) do
    GenServer.call(__MODULE__, {:execute_task, task_params}, @timeout)
  end

  @doc """
  Health check for the agent.

  Returns `:healthy` if the agent and underlying client are operational.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.ISIRAgent
      ISIRAgent.health_check()
      # => {:ok, %{status: :healthy, client_status: :healthy}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  @doc """
  Register this agent with PrismaticAgents system.

  ## Examples

      iex> {:ok, agent_id} = Prismatic.OSINT.CzechLegal.Agents.ISIRAgent.register_with_system()
      iex> is_binary(agent_id)
      true
  """
  @spec register_with_system() :: {:ok, String.t()} | {:error, term()}
  def register_with_system do
    agent_id = "isir_agent_#{:erlang.unique_integer([:positive])}"

    agent_spec = %{
      id: agent_id,
      type: "osint_insolvency",
      capabilities: ["insolvency_search", "bankruptcy_analysis"],
      metadata: %{
        source: "isir_justice_cz",
        rate_limit: @rate_limit,
        description: "Czech insolvency register (ISIR) search agent"
      }
    }

    :ok = PrismaticAgents.Registry.register_agent(self(), agent_spec)

    {:ok, agent_id}
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("ISIRAgent started")

    # Register with PrismaticAgents.Registry
    agent_spec = %{
      id: "isir_agent",
      type: "osint_insolvency",
      capabilities: ["insolvency_search", "bankruptcy_analysis"],
      metadata: %{
        source: "isir_justice_cz",
        rate_limit: @rate_limit,
        description: "Czech insolvency register (ISIR) search agent"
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

    Logger.info("ISIRAgent executing task for investigation: #{investigation_id}")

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
            %{duration: duration, result_count: length(data.proceedings)},
            %{agent: __MODULE__, investigation_id: investigation_id}
          )

          # Publish result to MCP Blackboard for cross-agent coordination
          if investigation_id do
            BlackboardPublisher.publish_agent_result(
              investigation_id,
              "isir_agent",
              data,
              confidence: calculate_confidence(data)
            )
          end

          {:ok,
           %{
             source: :isir,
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
      case ISIR.health_check() do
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

  defp execute_search(%{entity_id: entity_id, entity_type: entity_type} = _params) do
    Logger.info("ISIRAgent searching for entity: #{entity_id} (#{entity_type})")

    # Determine search method based on entity_id format
    search_result =
      cond do
        # If entity_id looks like IČO (8 digits), search by IČO
        String.match?(entity_id, ~r/^\d{8}$/) ->
          ISIR.search_by_ico(entity_id)

        # Otherwise search by name
        true ->
          ISIR.search_by_name(entity_id)
      end

    case search_result do
      {:ok, proceedings_data} ->
        proceedings = parse_proceedings(proceedings_data)
        active_count = count_active_proceedings(proceedings)
        total_debt = calculate_total_debt(proceedings)

        {:ok,
         %{
           proceedings: proceedings,
           active_count: active_count,
           total_debt: total_debt,
           retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        Logger.error("ISIRAgent search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  defp parse_proceedings(proceedings_data) when is_list(proceedings_data) do
    proceedings_data
    |> Enum.map(&parse_proceeding/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_proceeding(proceeding_map) when is_map(proceeding_map) do
    # Transform raw API data into structured format
    %{
      case_number: Map.get(proceeding_map, :case_number),
      proceeding_type: Map.get(proceeding_map, :proceeding_type),
      court_name: Map.get(proceeding_map, :court_name),
      debtor_name: Map.get(proceeding_map, :debtor_name),
      debtor_ico: Map.get(proceeding_map, :debtor_ico),
      administrator_name: Map.get(proceeding_map, :administrator_name),
      total_claims: Map.get(proceeding_map, :total_claims),
      status: Map.get(proceeding_map, :status, "unknown"),
      date_started: Map.get(proceeding_map, :start_date),
      date_ended: Map.get(proceeding_map, :end_date),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_proceeding(_), do: nil

  defp count_active_proceedings(proceedings) do
    proceedings
    |> Enum.filter(fn p ->
      # Active proceedings typically don't have an end date or status is "active"
      is_nil(p.date_ended) or p.status in ["active", "ongoing", "probíhající"]
    end)
    |> length()
  end

  defp calculate_total_debt(proceedings) do
    proceedings
    |> Enum.map(fn p -> Map.get(p, :total_claims, 0) end)
    |> Enum.reduce(0, fn amount, acc ->
      case amount do
        %{__struct__: Decimal} = decimal -> Decimal.add(acc, decimal)
        number when is_number(number) -> acc + number
        _ -> acc
      end
    end)
  end

  # Calculate confidence score based on data quality
  defp calculate_confidence(data) do
    base_confidence = 0.7

    # Increase confidence based on data completeness
    proceedings_bonus = if length(data.proceedings) > 0, do: 0.15, else: 0.0
    debt_bonus = if data.total_debt > 0, do: 0.1, else: 0.0
    # Data is always fresh from API
    freshness_bonus = 0.05

    min(1.0, base_confidence + proceedings_bonus + debt_bonus + freshness_bonus)
  end
end
