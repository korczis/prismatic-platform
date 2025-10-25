defmodule Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent do
  @moduledoc """
  Agent responsible for collecting and normalizing results from all sources.

  Capabilities:
  - Result collection from distributed agents
  - Data normalization across sources
  - Risk score calculation
  - Summary generation for LiveView display

  ## Risk Scoring Algorithm

  Risk factors (weighted):
  - Active insolvency proceedings: +40 points
  - Active enforcements: +30 points
  - Court cases: +10 points per case (max 20)
  - Total debt > 500k CZK: +10 points

  Score ranges:
  - 0-30 = Low risk
  - 31-60 = Medium risk
  - 61-100 = High risk

  ## Input Format

      [
        {:commercial_register, %{companies: [...], ...}},
        {:isir, %{proceedings: [...], ...}},
        {:executors, %{proceedings: [...], debt: 1500000}},
        {:court_cases, %{civil: [...], criminal: [...], ...}}
      ]

  ## Output Format

      %{
        investigation_id: String.t(),
        entity_profile: %{...},
        risk_assessment: %{
          overall_score: 0..100,
          insolvency_risk: :low | :medium | :high,
          litigation_exposure: integer(),
          enforcement_debt: Decimal.t()
        },
        sources_checked: [atom()],
        summary: %{...},
        aggregated_at: DateTime.t()
      }
  """

  use GenServer
  require Logger

  # 30 seconds
  @timeout 30_000

  # Client API

  @doc """
  Start the AggregatorAgent GenServer.

  ## Options

  - `:name` - Process name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  @doc """
  Aggregate results from multiple OSINT sources.

  ## Parameters

  - `investigation_id` - Unique investigation identifier
  - `source_results` - List of {source, data} tuples

  ## Returns

  - `{:ok, aggregated_data}` - Aggregation successful
  - `{:error, reason}` - Aggregation failed

  ## Examples

      iex> AggregatorAgent.aggregate_results("inv-123", [
      ...>   {:executors, %{proceedings: [...], total_debt: 1500000}},
      ...>   {:court_cases, %{civil: [...], total_cases: 5}}
      ...> ])
      {:ok, %{investigation_id: "inv-123", risk_assessment: %{...}, ...}}
  """
  @spec aggregate_results(String.t(), list({atom(), map()})) :: {:ok, map()} | {:error, term()}
  def aggregate_results(investigation_id, source_results) do
    GenServer.call(__MODULE__, {:aggregate_results, investigation_id, source_results}, @timeout)
  end

  @doc """
  Calculate risk score from aggregated data.

  ## Parameters

  - `aggregated_data` - Aggregated data structure

  ## Returns

  - `{:ok, risk_assessment}` - Risk calculation successful
  - `{:error, reason}` - Calculation failed

  ## Examples

      iex> AggregatorAgent.calculate_risk_score(%{
      ...>   executors: %{active_count: 2, total_debt: 1500000},
      ...>   court_cases: %{total_cases: 5}
      ...> })
      {:ok, %{overall_score: 65, insolvency_risk: :high, ...}}
  """
  @spec calculate_risk_score(map()) :: {:ok, map()} | {:error, term()}
  def calculate_risk_score(aggregated_data) do
    GenServer.call(__MODULE__, {:calculate_risk_score, aggregated_data}, @timeout)
  end

  @doc """
  Health check for the agent.

  ## Examples

      iex> AggregatorAgent.health_check()
      {:ok, %{status: :healthy}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  @doc """
  Register this agent with PrismaticAgents system.

  ## Examples

      iex> AggregatorAgent.register_with_system()
      {:ok, agent_id}
  """
  @spec register_with_system() :: {:ok, String.t()} | {:error, term()}
  def register_with_system do
    agent_id = "aggregator_agent_#{:erlang.unique_integer([:positive])}"

    agent_spec = %{
      id: agent_id,
      type: "osint_aggregator",
      capabilities: ["data_aggregation", "risk_scoring", "normalization"],
      metadata: %{
        sources: ["commercial_register", "isir", "executors", "court_cases"],
        description:
          "OSINT aggregator agent for collecting and normalizing results from multiple sources"
      }
    }

    :ok = PrismaticAgents.Registry.register_agent(self(), agent_spec)

    {:ok, agent_id}
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    Logger.info("AggregatorAgent started")

    # Register with PrismaticAgents.Registry
    agent_spec = %{
      id: "aggregator_agent",
      type: "osint_aggregator",
      capabilities: ["data_aggregation", "risk_scoring", "normalization"],
      metadata: %{
        sources: ["commercial_register", "isir", "executors", "court_cases"],
        description:
          "OSINT aggregator agent for collecting and normalizing results from multiple sources"
      }
    }

    :ok = PrismaticAgents.Registry.register_agent(self(), agent_spec)

    :telemetry.execute(
      [:prismatic_osint, :agent, :started],
      %{system_time: System.system_time()},
      %{agent: __MODULE__}
    )

    {:ok, %{aggregations_processed: 0, last_aggregation_at: nil}}
  end

  @impl true
  def handle_call({:aggregate_results, investigation_id, source_results}, _from, state) do
    start_time = System.monotonic_time(:microsecond)

    Logger.info("AggregatorAgent aggregating results for investigation: #{investigation_id}")

    :telemetry.execute(
      [:prismatic_osint, :agent, :aggregation_started],
      %{system_time: System.system_time()},
      %{
        agent: __MODULE__,
        investigation_id: investigation_id,
        source_count: length(source_results)
      }
    )

    # perform_aggregation always returns {:ok, ...} - no error handling needed
    {:ok, aggregated_data} = perform_aggregation(investigation_id, source_results)
    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic_osint, :agent, :completed],
      %{duration: duration, sources_processed: length(source_results)},
      %{agent: __MODULE__, investigation_id: investigation_id}
    )

    result = {:ok, aggregated_data}

    new_state = %{
      state
      | aggregations_processed: state.aggregations_processed + 1,
        last_aggregation_at: DateTime.utc_now()
    }

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:calculate_risk_score, aggregated_data}, _from, state) do
    result = compute_risk_score(aggregated_data)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call(:health_check, _from, state) do
    agent_health = if Process.alive?(self()), do: :healthy, else: :unhealthy

    health_data = %{
      status: agent_health,
      aggregations_processed: state.aggregations_processed,
      last_aggregation_at: state.last_aggregation_at
    }

    {:reply, {:ok, health_data}, state}
  end

  # Private Functions

  defp perform_aggregation(investigation_id, source_results) do
    # Normalize data from all sources
    normalized_data =
      source_results
      |> Enum.into(%{}, fn {source, data} -> {source, data} end)

    # Extract key metrics
    entity_profile = build_entity_profile(normalized_data)
    risk_assessment = compute_risk_score(normalized_data)
    summary = build_summary(normalized_data, risk_assessment)
    sources_checked = Enum.map(source_results, fn {source, _} -> source end)

    {:ok,
     %{
       investigation_id: investigation_id,
       entity_profile: entity_profile,
       risk_assessment: risk_assessment,
       sources_checked: sources_checked,
       summary: summary,
       raw_data: normalized_data,
       aggregated_at: DateTime.utc_now()
     }}
  end

  defp build_entity_profile(data) do
    # Extract entity information from various sources
    commercial = get_in(data, [:commercial_register]) || %{}

    %{
      name: extract_entity_name(data),
      ico: extract_ico(data),
      registration_info: commercial,
      last_updated: DateTime.utc_now()
    }
  end

  defp extract_entity_name(data) do
    # Try to get entity name from various sources
    cond do
      commercial = get_in(data, [:commercial_register, :company_name]) ->
        commercial

      executors = get_in(data, [:executors, :proceedings]) |> List.first() ->
        get_in(executors, [:debtor_name])

      true ->
        "Unknown Entity"
    end
  end

  defp extract_ico(data) do
    get_in(data, [:commercial_register, :ico]) ||
      get_in(data, [:executors, :proceedings]) |> List.first() |> get_in([:debtor_ico])
  end

  defp compute_risk_score(data) do
    score = 0

    # Active insolvency proceedings: +40 points
    isir_data = get_in(data, [:isir]) || %{}
    insolvency_score = if Map.get(isir_data, :active_count, 0) > 0, do: 40, else: 0
    score = score + insolvency_score

    # Active enforcements: +30 points
    executors_data = get_in(data, [:executors]) || %{}
    enforcement_score = if Map.get(executors_data, :active_count, 0) > 0, do: 30, else: 0
    score = score + enforcement_score

    # Court cases: +10 points per case (max 20)
    court_data = get_in(data, [:court_cases]) || %{}
    case_count = Map.get(court_data, :total_cases, 0)
    litigation_score = min(case_count * 10, 20)
    score = score + litigation_score

    # Total debt > 500k CZK: +10 points
    total_debt = get_in(executors_data, [:total_debt]) || 0
    debt_score = if compare_debt(total_debt, 500_000) == :gt, do: 10, else: 0
    score = score + debt_score

    # Determine risk level
    risk_level =
      cond do
        score >= 61 -> :high
        score >= 31 -> :medium
        true -> :low
      end

    %{
      overall_score: score,
      insolvency_risk: risk_level,
      litigation_exposure: case_count,
      enforcement_debt: total_debt,
      breakdown: %{
        insolvency_score: insolvency_score,
        enforcement_score: enforcement_score,
        litigation_score: litigation_score,
        debt_score: debt_score
      }
    }
  end

  defp build_summary(data, risk_assessment) do
    executors_data = get_in(data, [:executors]) || %{}
    court_data = get_in(data, [:court_cases]) || %{}
    isir_data = get_in(data, [:isir]) || %{}

    %{
      risk_level: risk_assessment.overall_score,
      risk_category: risk_assessment.insolvency_risk,
      active_enforcements: Map.get(executors_data, :active_count, 0),
      total_debt: Map.get(executors_data, :total_debt, 0),
      court_cases: Map.get(court_data, :total_cases, 0),
      insolvency_proceedings: Map.get(isir_data, :active_count, 0),
      flags: generate_flags(data, risk_assessment)
    }
  end

  defp generate_flags(data, risk_assessment) do
    flags = []

    # High risk flags
    flags =
      if risk_assessment.insolvency_risk == :high do
        ["HIGH_RISK" | flags]
      else
        flags
      end

    # Active insolvency
    isir_data = get_in(data, [:isir]) || %{}

    flags =
      if Map.get(isir_data, :active_count, 0) > 0 do
        ["ACTIVE_INSOLVENCY" | flags]
      else
        flags
      end

    # Active enforcements
    executors_data = get_in(data, [:executors]) || %{}

    flags =
      if Map.get(executors_data, :active_count, 0) > 0 do
        ["ACTIVE_ENFORCEMENT" | flags]
      else
        flags
      end

    # High debt
    total_debt = get_in(executors_data, [:total_debt]) || 0

    flags =
      if compare_debt(total_debt, 1_000_000) == :gt do
        ["HIGH_DEBT" | flags]
      else
        flags
      end

    # Multiple court cases
    court_data = get_in(data, [:court_cases]) || %{}

    flags =
      if Map.get(court_data, :total_cases, 0) > 5 do
        ["FREQUENT_LITIGATION" | flags]
      else
        flags
      end

    flags
  end

  defp compare_debt(debt, threshold) when is_number(debt) and is_number(threshold) do
    cond do
      debt > threshold -> :gt
      debt < threshold -> :lt
      true -> :eq
    end
  end

  defp compare_debt(%{__struct__: Decimal} = debt, threshold) do
    Decimal.compare(debt, Decimal.new(threshold))
  end

  defp compare_debt(_, _), do: :lt
end
