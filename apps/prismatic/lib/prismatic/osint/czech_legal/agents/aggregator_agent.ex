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
          insolvency_risk: :low | :medium | :high | :unknown,
          unknown_factors: [atom()],
          litigation_exposure: integer(),
          enforcement_debt: Decimal.t()
        },
        sources_checked: [atom()],
        summary: %{...},
        aggregated_at: DateTime.t()
      }

  `insolvency_risk` is `:unknown`, and `summary.insolvency_proceedings` is
  `:unknown`, when the ISIR result is missing, truncated or has proceedings
  whose state could not be read: an unmeasured input is not a low risk (#2094).
  `unknown_factors` names the inputs that were not known, and
  `summary.insolvency_proceedings_at_least` is the number of proceedings known
  to be active (a lower bound; equal to the count when the count is known).
  Every value stays JSON-encodable (atoms and integers, no tuples).

  Consumers (audited 2026-10-18 with `git grep` across apps/ for
  `AggregatorAgent`, `aggregate_results`, `insolvency_risk` and
  `insolvency_proceedings`): none outside this module. Its result reaches the
  blackboard through `BlackboardPublisher.complete_investigation/3` and the
  text summary built here.
  """

  use GenServer
  require Logger

  alias Prismatic.OSINT.CzechLegal.BlackboardPublisher

  # 30 seconds
  @timeout 30_000
  # Check for ready investigations every 5 seconds
  @aggregation_check_interval 5_000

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

  ## Example

      AggregatorAgent.aggregate_results("inv-123", [
        {:executors, %{proceedings: [...], total_debt: 1500000}},
        {:court_cases, %{civil: [...], total_cases: 5}}
      ])
      # => {:ok, %{investigation_id: "inv-123", risk_assessment: %{...}, ...}}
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

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent
      AggregatorAgent.calculate_risk_score(%{
        executors: %{active_count: 2, total_debt: 1500000},
        court_cases: %{total_cases: 5}
      })
      # => {:ok, %{overall_score: 65, insolvency_risk: :high, ...}}
  """
  @spec calculate_risk_score(map()) :: {:ok, map()} | {:error, term()}
  def calculate_risk_score(aggregated_data) do
    GenServer.call(__MODULE__, {:calculate_risk_score, aggregated_data}, @timeout)
  end

  @doc """
  Aggregate results from the MCP Blackboard for an investigation.

  This function reads all agent results from the blackboard and performs
  aggregation automatically. Used for cross-agent coordination.

  ## Parameters

  - `investigation_id` - Investigation identifier

  ## Returns

  - `{:ok, aggregated_data}` - Aggregation successful
  - `{:error, :not_ready}` - Not all agents have completed
  - `{:error, reason}` - Other error

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent
      AggregatorAgent.aggregate_from_blackboard("inv-123")
      # => {:ok, %{investigation_id: "inv-123", risk_assessment: %{...}, ...}}
  """
  @spec aggregate_from_blackboard(String.t()) :: {:ok, map()} | {:error, term()}
  def aggregate_from_blackboard(investigation_id) do
    GenServer.call(__MODULE__, {:aggregate_from_blackboard, investigation_id}, @timeout)
  end

  @doc """
  Health check for the agent.

  ## Example

      alias Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent
      AggregatorAgent.health_check()
      # => {:ok, %{status: :healthy}}
  """
  @spec health_check() :: {:ok, map()} | {:error, term()}
  def health_check do
    GenServer.call(__MODULE__, :health_check, 5_000)
  end

  @doc """
  Register this agent with PrismaticAgents system.

  ## Examples

      iex> {:ok, agent_id} = Prismatic.OSINT.CzechLegal.Agents.AggregatorAgent.register_with_system()
      iex> is_binary(agent_id)
      true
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

    # Schedule periodic check for ready investigations
    schedule_aggregation_check()

    {:ok, %{aggregations_processed: 0, last_aggregation_at: nil, pending_investigations: %{}}}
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
        last_aggregation_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:calculate_risk_score, aggregated_data}, _from, state) do
    result = compute_risk_score(aggregated_data)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:aggregate_from_blackboard, investigation_id}, _from, state) do
    {result, new_state} = aggregate_investigation(investigation_id, state)
    {:reply, result, new_state}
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

  @impl true
  def handle_info(:check_ready_investigations, state) do
    # Check for investigations ready for aggregation. When the Blackboard cannot be
    # listed the check is skipped and retried on the next tick: crashing here would
    # restart the agent, and treating it as "nothing active" would hide the outage.
    new_state =
      case BlackboardPublisher.list_active_investigations() do
        {:ok, investigations} ->
          aggregate_ready_investigations(investigations, state)

        {:error, reason} ->
          Logger.warning(
            "AggregatorAgent: readiness check skipped, cannot list investigations: " <>
              inspect(reason)
          )

          state
      end

    # Reschedule the check
    schedule_aggregation_check()
    {:noreply, new_state}
  end

  # Private Functions

  # Aggregate in-process: going through the public aggregate_from_blackboard/1
  # here would be a GenServer.call to this very process and exit with
  # :calling_self, taking the agent down on every ready investigation.
  @spec aggregate_ready_investigations([map()], map()) :: map()
  defp aggregate_ready_investigations(investigations, state) do
    investigations
    |> Enum.filter(&(&1.status == :ready_for_aggregation))
    |> Enum.reduce(state, fn investigation, acc_state ->
      investigation_id = investigation.investigation_id
      Logger.info("AggregatorAgent: Auto-aggregating investigation #{investigation_id}")

      {result, next_state} = aggregate_investigation(investigation_id, acc_state)

      case result do
        {:ok, _} ->
          Logger.info("AggregatorAgent: Auto-aggregation complete for #{investigation_id}")

        {:error, reason} ->
          Logger.warning(
            "AggregatorAgent: Auto-aggregation failed for #{investigation_id}: #{inspect(reason)}"
          )
      end

      next_state
    end)
  end

  # Shared by the aggregate_from_blackboard/1 call and the periodic readiness
  # check, so neither path has to call back into this process.
  defp aggregate_investigation(investigation_id, state) do
    Logger.info("AggregatorAgent aggregating from blackboard for: #{investigation_id}")

    result =
      case BlackboardPublisher.investigation_complete?(investigation_id) do
        true ->
          case BlackboardPublisher.get_investigation_results(investigation_id) do
            {:ok, results} ->
              # Convert results map to source tuple list format
              source_results = convert_blackboard_results_to_source_list(results)
              {:ok, aggregated_data} = perform_aggregation(investigation_id, source_results)

              # Publish aggregated result back to blackboard
              BlackboardPublisher.complete_investigation(
                investigation_id,
                aggregated_data,
                risk_score: aggregated_data.risk_assessment.overall_score,
                summary: build_text_summary(aggregated_data)
              )

              {:ok, aggregated_data}

            {:error, reason} ->
              {:error, reason}
          end

        false ->
          {:error, :not_ready}
      end

    new_state = %{
      state
      | aggregations_processed: state.aggregations_processed + 1,
        last_aggregation_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {result, new_state}
  end

  defp schedule_aggregation_check do
    Process.send_after(self(), :check_ready_investigations, @aggregation_check_interval)
  end

  defp convert_blackboard_results_to_source_list(results) when is_map(results) do
    results
    |> Enum.map(fn {agent_id, entry} ->
      source = agent_id_to_source(agent_id)
      data = entry.result
      {source, data}
    end)
  end

  # Memory Safety: Whitelist of valid source atoms for Czech Legal OSINT
  @valid_sources [:isir, :court_cases, :executors, :commercial_register, :ares, :cuzk, :justice]

  defp agent_id_to_source("isir_agent"), do: :isir
  defp agent_id_to_source("court_cases_agent"), do: :court_cases
  defp agent_id_to_source("executors_agent"), do: :executors
  defp agent_id_to_source("commercial_register_agent"), do: :commercial_register

  defp agent_id_to_source(agent_id) do
    # Memory Safety: Use String.to_existing_atom with whitelist fallback
    source_name = String.replace(agent_id, "_agent", "")

    try do
      atom = String.to_existing_atom(source_name)

      if atom in @valid_sources do
        atom
      else
        # Return unknown source as string to prevent atom proliferation
        {:unknown, source_name}
      end
    rescue
      ArgumentError ->
        # Atom doesn't exist - return as string identifier
        {:unknown, source_name}
    end
  end

  defp build_text_summary(aggregated_data) do
    risk = aggregated_data.risk_assessment
    summary = aggregated_data.summary

    """
    Risk Level: #{risk.insolvency_risk} (Score: #{risk.overall_score}/100)
    Active Enforcements: #{summary.active_enforcements}
    Court Cases: #{summary.court_cases}
    Insolvency Proceedings: #{format_count(summary.insolvency_proceedings, summary.insolvency_proceedings_at_least)}
    Total Debt: #{format_debt(summary.total_debt)}
    Flags: #{Enum.join(summary.flags, ", ")}
    """
  end

  defp format_debt(debt) when is_number(debt), do: "#{debt} CZK"
  defp format_debt(%{__struct__: Decimal} = debt), do: "#{Decimal.to_string(debt)} CZK"
  defp format_debt(_), do: "Unknown"

  defp format_count(count, _at_least) when is_integer(count), do: Integer.to_string(count)

  defp format_count(_unknown, at_least) when is_integer(at_least) and at_least > 0,
    do: "at least #{at_least} (incomplete)"

  defp format_count(_unknown, _at_least), do: "Unknown"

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
       aggregated_at: DateTime.utc_now() |> DateTime.truncate(:second)
     }}
  end

  defp build_entity_profile(data) do
    # Extract entity information from various sources
    commercial = get_in(data, [:commercial_register]) || %{}

    %{
      name: extract_entity_name(data),
      ico: extract_ico(data),
      registration_info: commercial,
      last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp extract_entity_name(data) do
    # Try to get entity name from various sources
    cond do
      commercial = get_in(data, [:commercial_register, :company_name]) ->
        commercial

      executors = first_executors_proceeding(data) ->
        get_in(executors, [:debtor_name])

      true ->
        "Unknown Entity"
    end
  end

  defp extract_ico(data) do
    get_in(data, [:commercial_register, :ico]) ||
      get_in(first_executors_proceeding(data) || %{}, [:debtor_ico])
  end

  # Without an executors result this was List.first(nil), which crashed every
  # aggregation of the other sources alone (found with an ISIR-only test).
  defp first_executors_proceeding(data) do
    data |> get_in([:executors, :proceedings]) |> List.wrap() |> List.first()
  end

  defp compute_risk_score(data) do
    score = 0

    # Active insolvency proceedings: +40 points. An unknown count scores
    # nothing but keeps the level from reading :low (below).
    isir_active = isir_active_count(get_in(data, [:isir]) || %{})

    insolvency_score =
      case isir_active do
        {:known, n} when n > 0 -> 40
        {:at_least, n} when n > 0 -> 40
        _none_or_unknown -> 0
      end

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

    unknown_factors = if match?({:known, _}, isir_active), do: [], else: [:isir_active_count]

    # Determine risk level. A score that is low only because an input is
    # unknown is not a low risk: it is :unknown.
    risk_level =
      cond do
        score >= 61 -> :high
        score >= 31 -> :medium
        unknown_factors != [] -> :unknown
        true -> :low
      end

    %{
      overall_score: score,
      insolvency_risk: risk_level,
      unknown_factors: unknown_factors,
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
      insolvency_proceedings:
        case isir_active_count(isir_data) do
          {:known, count} -> count
          _at_least_or_unknown -> :unknown
        end,
      insolvency_proceedings_at_least:
        case isir_active_count(isir_data) do
          {:known, count} -> count
          {:at_least, count} -> count
          :unknown -> 0
        end,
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
      case isir_active_count(isir_data) do
        {:known, count} when count > 0 ->
          ["ACTIVE_INSOLVENCY" | flags]

        {:known, _none} ->
          flags

        {:at_least, count} when count > 0 ->
          ["ACTIVE_INSOLVENCY", "INSOLVENCY_STATE_UNKNOWN" | flags]

        _unknown ->
          ["INSOLVENCY_STATE_UNKNOWN" | flags]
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

  # The ISIR agent's `active_count` is an integer, or nil when a proceeding's
  # state could not be read from the result list (#2094). nil must reach
  # neither `> 0` (term order makes `nil > 0` true) nor arithmetic, and must
  # not read as zero. A truncated list leaves the count unknown but its visible
  # part is a lower bound (`active_count_at_least`). No ISIR result at all (the
  # agent failed or did not run) is unknown, not zero: unmeasured is not clean.
  defp isir_active_count(isir_data) when map_size(isir_data) == 0, do: :unknown

  defp isir_active_count(isir_data) do
    case {Map.get(isir_data, :active_count), Map.get(isir_data, :active_count_at_least)} do
      {count, _} when is_integer(count) -> {:known, count}
      {_unknown, at_least} when is_integer(at_least) and at_least > 0 -> {:at_least, at_least}
      _unknown -> :unknown
    end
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
