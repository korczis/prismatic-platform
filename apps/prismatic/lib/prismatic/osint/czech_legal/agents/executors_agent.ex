defmodule Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent do
  @moduledoc """
  Agent for enforcement proceeding searches.

  **The client behind it is not implemented.** `Clients.Executors` answers every lookup with
  `{:error, :not_implemented}` (no public enforcement register is wired; see that module), so
  every task fails with that reason and publishes nothing to the blackboard. A failed task
  means "enforcement proceedings not checked", never "no enforcement proceedings".

  ## Configuration

  The client module is read at run time, on every task, from

      config :prismatic, Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent, client: MyClient

  The default is `Clients.Executors`. `MyClient` must export the same functions; tests use
  this to drive the result path with a client that answers.

  Integrates with PrismaticAgents for distributed task execution.

  ## Architecture

  This agent wraps the Executors client and provides GenServer-based
  concurrent task execution with rate limiting and telemetry.

  ## Task Structure

      %{
        investigation_id: String.t(),
        entity_id: String.t(),  # ICO or name
        entity_type: :individual | :company
      }

  ## Returns

      {:ok, %{
        source: :executors,
        data: %{
          proceedings: [%EnforcementProceeding{}],
          active_count: integer(),
          total_debt: Decimal.t(),
          retrieved_at: DateTime.t()
        }
      }}
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
  alias Prismatic.OSINT.CzechLegal.Clients.Executors

  # 30 seconds
  @timeout 30_000
  # Rate limit: 10 requests per minute
  @rate_limit 10

  # Client API

  @doc """
  Start the ExecutorsAgent GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Search for enforcement proceedings by entity ID.

  This is a simplified interface used by parallel coordinator.
  Wraps execute_task/1 with a simpler API.

  ## Parameters

  - `entity_id` - Entity identifier (IČO or name)

  ## Returns

  - `{:ok, result}` - Search successful with data
  - `{:error, reason}` - Search failed

  ## Examples

      # Requires running GenServer - example for documentation only
      # alias Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent
      # {:ok, result} = ExecutorsAgent.search("12345678")
      # result.source == :executors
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
  Execute an enforcement proceeding search task.

  ## Parameters

  - `task_params` - Map with investigation_id, entity_id, entity_type

  ## Returns

  - `{:ok, result}` - Search successful
  - `{:error, reason}` - Search failed

  ## Examples

      # Requires running GenServer - example for documentation only
      # alias Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent
      # task = %{investigation_id: "inv-123", entity_id: "12345678", entity_type: :company}
      # {:ok, result} = ExecutorsAgent.execute_task(task)
      # result.source == :executors
  """
  @spec execute_task(map()) :: {:ok, map()} | {:error, term()}
  def execute_task(task_params) do
    GenServer.call(__MODULE__, {:execute_task, task_params}, @timeout)
  end

  @doc """
  Health check for the agent.

  Returns `:healthy` if the agent and underlying client are operational.

  ## Examples

      # Requires running GenServer - example for documentation only
      # alias Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent
      # {:ok, health} = ExecutorsAgent.health_check()
      # health.status in [:healthy, :unhealthy]
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  @doc """
  Register this agent with PrismaticAgents system.

  ## Examples

      iex> {:ok, agent_id} = Prismatic.OSINT.CzechLegal.Agents.ExecutorsAgent.register_with_system()
      iex> is_binary(agent_id)
      true
  """
  @spec register_with_system() :: {:ok, String.t()} | {:error, term()}
  def register_with_system do
    agent_id = "executors_agent_#{:erlang.unique_integer([:positive])}"

    agent_spec = %{
      id: agent_id,
      type: "osint_executor",
      capabilities: ["executor_search", "debt_analysis"],
      metadata: %{
        source: "exekuce_cz",
        rate_limit: @rate_limit,
        description: "Czech executor and enforcement proceedings search agent"
      }
    }

    :ok = PrismaticAgents.Registry.register_agent(self(), agent_spec)

    {:ok, agent_id}
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("ExecutorsAgent started")

    # Register with PrismaticAgents.Registry
    agent_spec = %{
      id: "executors_agent",
      type: "osint_executor",
      capabilities: ["executor_search", "debt_analysis"],
      metadata: %{
        source: "exekuce_cz",
        rate_limit: @rate_limit,
        description: "Czech executor and enforcement proceedings search agent"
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

    Logger.info("ExecutorsAgent executing task for investigation: #{investigation_id}")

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
              "executors_agent",
              data,
              confidence: calculate_confidence(data)
            )
          end

          {:ok,
           %{
             source: :executors,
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
    :prismatic |> Application.get_env(__MODULE__, []) |> Keyword.get(:client, Executors)
  end

  defp execute_search(%{entity_id: entity_id, entity_type: _entity_type} = _params)
       when is_binary(entity_id) and entity_id != "" do
    # For now, use entity_id as debtor name
    # In production, this would need to differentiate between ICO and name searches
    debtor_identifier = entity_id

    case client().search_debtor(debtor_identifier) do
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
        Logger.error("ExecutorsAgent search failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  # Without an entity name (missing, nil, empty or not a string) there is nothing to
  # search, and the client's is_binary guard would raise and crash the agent.
  defp execute_search(_params), do: {:error, :invalid_task}

  defp parse_proceedings(proceedings_data) when is_list(proceedings_data) do
    proceedings_data
    |> Enum.map(&parse_proceeding/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_proceeding(proceeding_map) when is_map(proceeding_map) do
    # Transform raw API data into structured format
    %{
      proceeding_number: Map.get(proceeding_map, :case_number),
      executor_name: Map.get(proceeding_map, :executor_name),
      executor_office: Map.get(proceeding_map, :executor_office),
      debtor_name: Map.get(proceeding_map, :debtor_name),
      total_amount: Map.get(proceeding_map, :amount_owed),
      status: Map.get(proceeding_map, :status, "unknown"),
      date_started: Map.get(proceeding_map, :start_date),
      retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp parse_proceeding(_), do: nil

  defp count_active_proceedings(proceedings) do
    proceedings
    |> Enum.filter(fn p -> p.status in ["active", "ongoing"] end)
    |> length()
  end

  # Always a Decimal (as documented). Summing into an integer accumulator made the
  # type depend on the input and raised ArithmeticError for a Decimal followed by
  # an integer. Amounts that are not numbers are not counted.
  defp calculate_total_debt(proceedings) do
    proceedings
    |> Enum.map(fn p -> Map.get(p, :total_amount) end)
    |> Enum.reduce(Decimal.new(0), fn
      %Decimal{} = amount, acc -> Decimal.add(acc, amount)
      amount, acc when is_integer(amount) -> Decimal.add(acc, amount)
      amount, acc when is_float(amount) -> Decimal.add(acc, Decimal.from_float(amount))
      _amount, acc -> acc
    end)
  end

  # Calculate confidence score based on data quality
  defp calculate_confidence(data) do
    base_confidence = 0.7

    # Increase confidence based on data completeness
    proceedings_bonus = if data.proceedings != [], do: 0.15, else: 0.0
    active_bonus = if data.active_count > 0, do: 0.1, else: 0.0
    # `>` on a Decimal compares the struct by term order and is always true.
    debt_bonus = if Decimal.compare(data.total_debt, 0) == :gt, do: 0.05, else: 0.0

    min(1.0, base_confidence + proceedings_bonus + active_bonus + debt_bonus)
  end
end
