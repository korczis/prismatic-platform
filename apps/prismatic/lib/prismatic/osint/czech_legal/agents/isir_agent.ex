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
          proceedings: [map()],
          stated_count: non_neg_integer(),
          truncated: boolean(),
          active_count: non_neg_integer() | nil,
          unknown_state_count: non_neg_integer(),
          total_debt: Decimal.t() | nil,
          retrieved_at: DateTime.t()
        }
      }}

  The ISIR result list shows each case's status wording and the register's
  closed-case marking, nothing about claims, type, dates or administrator.
  So each proceeding has `:state` (`:active`, `:closed` or `:unknown`, from
  `Clients.ISIR`), `active_count` counts the `:active` ones and is `nil` when
  any state is `:unknown` (a count that skipped them would understate), and
  `total_debt` is `nil` whenever a proceeding is listed: the claims are on
  the case detail, and summing absent amounts as zero would report "no debt".
  With no proceedings both are zero. `proceeding_type`, `administrator_name`,
  `total_claims`, `date_started` and `date_ended` are `nil` for the same reason.

  `stated_count` is the number of debtors ISIR states it found; `truncated` is
  `true` when that exceeds the 50 one request returns, and `proceedings` then
  holds only the first 50. A search the client could not read (HTTP failure,
  `{:parse_error, _}`, `:query_too_broad`) is returned as `{:error, reason}`,
  never as an empty `proceedings` list.

  An `:individual` is searched by first name and surname in ISIR's separate
  fields (`ISIR.search_by_person_name/1`); a `:company` name goes whole into
  the "Příjmení/název" field; an eight-digit `entity_id` is an IČO.
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.OSINT.CzechLegal.Clients.ISIR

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
    # entity_id is a person's name for :individual: only the type is logged.
    Logger.debug("ISIRAgent search", entity_type: entity_type)

    # Determine search method based on entity_id format
    search_result =
      cond do
        # If entity_id looks like IČO (8 digits), search by IČO
        String.match?(entity_id, ~r/^\d{8}$/) ->
          ISIR.search_by_ico(entity_id)

        # A person's full name in the surname field matches nobody.
        entity_type == :individual ->
          ISIR.search_by_person_name(entity_id)

        true ->
          ISIR.search_by_name(entity_id)
      end

    case search_result do
      {:ok, %{proceedings: proceedings_data, stated_count: stated, truncated: truncated}} ->
        proceedings = parse_proceedings(proceedings_data)
        visible_active = count_active_proceedings(proceedings)
        # Cases known to be active are a lower bound even when other states
        # are unknown or ISIR cut the list off.
        known_active = Enum.count(proceedings, &(&1.state == :active))
        unknown_state_count = Enum.count(proceedings, &(&1.state == :unknown))

        # A list ISIR cut off shows only the first debtors: the cases it left
        # out may be active, so the count and the debt are unknown (#2094).
        # What the visible part shows is still a lower bound.
        active_count = if truncated, do: nil, else: visible_active
        total_debt = if truncated, do: nil, else: calculate_total_debt(proceedings)

        {:ok,
         %{
           proceedings: proceedings,
           stated_count: stated,
           truncated: truncated,
           active_count: active_count,
           active_count_at_least: known_active,
           unknown_state_count: unknown_state_count,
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
      # The client names it :court; :court_name was never set, so every
      # proceeding reached the blackboard without its court.
      court_name: Map.get(proceeding_map, :court) || Map.get(proceeding_map, :court_name),
      debtor_name: Map.get(proceeding_map, :debtor_name),
      debtor_ico: Map.get(proceeding_map, :debtor_ico),
      administrator_name: Map.get(proceeding_map, :administrator_name),
      total_claims: Map.get(proceeding_map, :total_claims),
      status: Map.get(proceeding_map, :status) || "unknown",
      state: Map.get(proceeding_map, :state, :unknown),
      detail_url: Map.get(proceeding_map, :detail_url),
      date_started: Map.get(proceeding_map, :start_date),
      date_ended: Map.get(proceeding_map, :end_date),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_proceeding(_), do: nil

  # Readers of this nil (audit, #2094, 2026-10-18). The result goes to the
  # blackboard as "isir_agent" and through ParallelCoordinator unchanged as
  # `isir:`; the one reader of its numbers is AggregatorAgent, which now maps
  # nil to unknown (isir_active_count/1) instead of `> 0` / 0. Found with
  #   git grep -n -E "active_count|total_debt" -- apps | grep /lib/
  #   git grep -n '"isir_agent"' -- apps | grep /lib/
  #   git grep -n -w ISIRAgent -- apps | grep /lib/
  # The other hits are unrelated counters, and AggregatorAgent's total_debt
  # reads the executors' data, not this agent's.
  #
  # Counted from each proceeding's :state. The old count also treated every
  # proceeding without an end date as active; the list never has an end date,
  # so closed cases were counted too. Unknown states make the count unknown.
  defp count_active_proceedings(proceedings) do
    if Enum.any?(proceedings, &(&1.state == :unknown)) do
      nil
    else
      Enum.count(proceedings, &(&1.state == :active))
    end
  end

  # The sum of the proceedings' claims, or nil when any amount is not known.
  # A missing amount used to count as 0, so a debtor in bankruptcy showed no
  # debt; the ISIR result list carries no amounts at all.
  defp calculate_total_debt(proceedings) do
    Enum.reduce_while(proceedings, Decimal.new(0), fn proceeding, total ->
      case proceeding.total_claims do
        %Decimal{} = amount -> {:cont, Decimal.add(total, amount)}
        amount when is_number(amount) -> {:cont, Decimal.add(total, Decimal.new("#{amount}"))}
        _unknown -> {:halt, nil}
      end
    end)
  end

  # Calculate confidence score based on data quality
  defp calculate_confidence(data) do
    base_confidence = 0.7

    # Increase confidence based on data completeness
    proceedings_bonus = if data.proceedings != [], do: 0.15, else: 0.0
    # `data.total_debt > 0` was true for every Decimal and for nil (term order
    # puts both above numbers), so the bonus was given without a known debt.
    debt_bonus =
      if match?(%Decimal{}, data.total_debt) and Decimal.gt?(data.total_debt, 0),
        do: 0.1,
        else: 0.0

    # Data is always fresh from API
    freshness_bonus = 0.05

    min(1.0, base_confidence + proceedings_bonus + debt_bonus + freshness_bonus)
  end
end
