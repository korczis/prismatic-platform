defmodule AppAiDrift.Governance.NonConclusionRegistry do
  @moduledoc """
  Explicit Non-Conclusion Registry for AI Drift Governance.

  Maintains a registry of explicit boundaries defining what the system does NOT
  conclude, infer, or evaluate. This is critical for HRAiME compliance and
  legal defensibility.

  ## Registry Categories

  - **Behavioral Non-Conclusions**: No individual behavior analysis
  - **Performance Non-Conclusions**: No performance evaluation
  - **Intent Non-Conclusions**: No intent inference
  - **Predictive Non-Conclusions**: No individual predictions
  - **Causal Non-Conclusions**: No causation claims

  ## Governance Purpose

  This registry serves as:
  - Legal protection against misinterpretation
  - Clear scope boundaries for stakeholders
  - Audit trail of system limitations
  - Compliance evidence for regulations
  """

  use GenServer
  require Logger

  @type non_conclusion_category ::
          :behavioral
          | :performance
          | :intent
          | :predictive
          | :causal
          | :evaluative
          | :discriminative

  @type non_conclusion :: %{
          id: String.t(),
          category: non_conclusion_category(),
          statement: String.t(),
          rationale: String.t(),
          examples: list(String.t()),
          legal_reference: String.t() | nil,
          active: boolean(),
          created_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @type boundary_check :: %{
          allowed: boolean(),
          reason: String.t(),
          applicable_non_conclusions: list(String.t())
        }

  @type state :: %{
          registry: %{String.t() => non_conclusion()},
          categories: %{non_conclusion_category() => MapSet.t()},
          boundary_checks: list(map()),
          config: map()
        }

  # Client API

  @doc """
  Starts the Non-Conclusion Registry GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Registers a non-conclusion statement.

  ## Examples

      iex> register_non_conclusion(:behavioral, %{
      ...>   statement: "System does not analyze individual employee productivity",
      ...>   rationale: "HRAiME compliance - no individual evaluation"
      ...> })
      {:ok, %{id: "nc_001", category: :behavioral, ...}}
  """
  @spec register_non_conclusion(non_conclusion_category(), map()) ::
          {:ok, non_conclusion()} | {:error, term()}
  def register_non_conclusion(category, attrs) do
    GenServer.call(__MODULE__, {:register_non_conclusion, category, attrs})
  end

  @doc """
  Checks if an analysis request violates non-conclusion boundaries.

  ## Examples

      iex> check_boundary(%{
      ...>   analysis_type: "individual_performance",
      ...>   scope: "employee_evaluation"
      ...> })
      {:ok, %{allowed: false, reason: "Violates performance non-conclusion nc_002"}}
  """
  @spec check_boundary(map()) :: {:ok, boundary_check()}
  def check_boundary(request) do
    GenServer.call(__MODULE__, {:check_boundary, request})
  end

  @doc """
  Lists all active non-conclusions.
  """
  @spec list_non_conclusions(non_conclusion_category() | nil) :: {:ok, list(non_conclusion())}
  def list_non_conclusions(category \\ nil) do
    GenServer.call(__MODULE__, {:list_non_conclusions, category})
  end

  @doc """
  Generates compliance report of non-conclusions.
  """
  @spec generate_compliance_report() :: {:ok, map()}
  def generate_compliance_report do
    GenServer.call(__MODULE__, :generate_compliance_report)
  end

  @doc """
  Updates a non-conclusion statement.
  """
  @spec update_non_conclusion(String.t(), map()) :: {:ok, non_conclusion()} | {:error, term()}
  def update_non_conclusion(id, updates) do
    GenServer.call(__MODULE__, {:update_non_conclusion, id, updates})
  end

  @doc """
  Deactivates a non-conclusion (soft delete for audit trail).
  """
  @spec deactivate_non_conclusion(String.t()) :: :ok | {:error, term()}
  def deactivate_non_conclusion(id) do
    GenServer.call(__MODULE__, {:deactivate_non_conclusion, id})
  end

  # Server Callbacks

  @impl true
  def init(_opts) do
    state = %{
      registry: load_default_non_conclusions(),
      categories: build_category_index(load_default_non_conclusions()),
      boundary_checks: [],
      config: %{
        max_check_history: 1000,
        strict_mode: true,
        audit_all_checks: true
      }
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:register_non_conclusion, category, attrs}, _from, state) do
    id = generate_non_conclusion_id()

    non_conclusion = %{
      id: id,
      category: category,
      statement: Map.get(attrs, :statement, ""),
      rationale: Map.get(attrs, :rationale, ""),
      examples: Map.get(attrs, :examples, []),
      legal_reference: Map.get(attrs, :legal_reference),
      active: true,
      created_at: DateTime.utc_now(),
      updated_at: DateTime.utc_now()
    }

    # Update registry
    new_registry = Map.put(state.registry, id, non_conclusion)

    # Update category index
    new_categories =
      Map.update(state.categories, category, MapSet.new([id]), fn existing ->
        MapSet.put(existing, id)
      end)

    new_state = %{
      state
      | registry: new_registry,
        categories: new_categories
    }

    Logger.info("[NonConclusionRegistry] Registered non-conclusion #{id} in category #{category}")

    {:reply, {:ok, non_conclusion}, new_state}
  end

  @impl true
  def handle_call({:check_boundary, request}, _from, state) do
    # Check request against all active non-conclusions
    violations = check_for_violations(request, state.registry, state.config)

    boundary_check =
      if Enum.empty?(violations) do
        %{
          allowed: true,
          reason: "Request within defined boundaries",
          applicable_non_conclusions: []
        }
      else
        %{
          allowed: false,
          reason: format_violation_reason(violations),
          applicable_non_conclusions: Enum.map(violations, & &1.id)
        }
      end

    # Record check for audit
    if state.config.audit_all_checks do
      check_record = %{
        timestamp: DateTime.utc_now(),
        request: request,
        result: boundary_check
      }

      new_state = %{
        state
        | boundary_checks: [
            check_record | Enum.take(state.boundary_checks, state.config.max_check_history - 1)
          ]
      }

      {:reply, {:ok, boundary_check}, new_state}
    else
      {:reply, {:ok, boundary_check}, state}
    end
  end

  @impl true
  def handle_call({:list_non_conclusions, category}, _from, state) do
    non_conclusions =
      if category do
        ids = Map.get(state.categories, category, MapSet.new())

        ids
        |> Enum.map(&Map.get(state.registry, &1))
        |> Enum.filter(& &1.active)
      else
        state.registry
        |> Map.values()
        |> Enum.filter(& &1.active)
      end
      |> Enum.sort_by(& &1.created_at, {:desc, DateTime})

    {:reply, {:ok, non_conclusions}, state}
  end

  @impl true
  def handle_call(:generate_compliance_report, _from, state) do
    report = %{
      total_non_conclusions: map_size(state.registry),
      active_non_conclusions: count_active(state.registry),
      by_category: generate_category_breakdown(state),
      recent_boundary_checks: Enum.take(state.boundary_checks, 10),
      boundary_violations: count_violations(state.boundary_checks),
      compliance_statement: generate_compliance_statement(state),
      generated_at: DateTime.utc_now()
    }

    {:reply, {:ok, report}, state}
  end

  @impl true
  def handle_call({:update_non_conclusion, id, updates}, _from, state) do
    case Map.get(state.registry, id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      non_conclusion ->
        updated =
          non_conclusion
          |> Map.merge(updates)
          |> Map.put(:updated_at, DateTime.utc_now())

        new_registry = Map.put(state.registry, id, updated)

        # Update category index if category changed
        new_state =
          if Map.get(updates, :category) && Map.get(updates, :category) != non_conclusion.category do
            new_categories =
              state.categories
              |> Map.update(non_conclusion.category, MapSet.new(), &MapSet.delete(&1, id))
              |> Map.update(Map.get(updates, :category), MapSet.new([id]), &MapSet.put(&1, id))

            %{state | registry: new_registry, categories: new_categories}
          else
            %{state | registry: new_registry}
          end

        Logger.info("[NonConclusionRegistry] Updated non-conclusion #{id}")

        {:reply, {:ok, updated}, new_state}
    end
  end

  @impl true
  def handle_call({:deactivate_non_conclusion, id}, _from, state) do
    case Map.get(state.registry, id) do
      nil ->
        {:reply, {:error, :not_found}, state}

      non_conclusion ->
        deactivated =
          non_conclusion
          |> Map.put(:active, false)
          |> Map.put(:updated_at, DateTime.utc_now())

        new_registry = Map.put(state.registry, id, deactivated)
        new_state = %{state | registry: new_registry}

        Logger.warning("[NonConclusionRegistry] Deactivated non-conclusion #{id}")

        {:reply, :ok, new_state}
    end
  end

  # Private Functions

  defp generate_non_conclusion_id do
    "nc_#{:crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)}"
  end

  defp load_default_non_conclusions do
    [
      # Behavioral Non-Conclusions
      %{
        id: "nc_behavioral_001",
        category: :behavioral,
        statement:
          "The system does NOT analyze, evaluate, or draw conclusions about individual human behavior patterns",
        rationale:
          "HRAiME compliance requires non-interventionist monitoring without behavioral analytics",
        examples: [
          "No tracking of individual work patterns",
          "No analysis of personal productivity rhythms",
          "No behavioral profiling or pattern matching"
        ],
        legal_reference: "EU AI Act Article 5.1(b)",
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },
      %{
        id: "nc_behavioral_002",
        category: :behavioral,
        statement:
          "The system does NOT correlate timing patterns with individual performance or capability",
        rationale:
          "Timing data is used solely for administrative scheduling, not performance assessment",
        examples: [
          "Response time is not interpreted as skill level",
          "Decision timing is not used for capability assessment",
          "Work hour patterns are not analyzed for performance"
        ],
        legal_reference: nil,
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },

      # Performance Non-Conclusions
      %{
        id: "nc_performance_001",
        category: :performance,
        statement: "The system does NOT evaluate, score, or rank individual or team performance",
        rationale: "System monitors AI drift only, not human performance metrics",
        examples: [
          "No performance scores generated",
          "No comparative rankings created",
          "No efficiency metrics calculated for individuals"
        ],
        legal_reference: "GDPR Article 22",
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },
      %{
        id: "nc_performance_002",
        category: :performance,
        statement: "The system does NOT make recommendations about personnel decisions",
        rationale: "HR decisions remain entirely under human control without AI influence",
        examples: [
          "No promotion recommendations",
          "No termination suggestions",
          "No team composition advice"
        ],
        legal_reference: nil,
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },

      # Intent Non-Conclusions
      %{
        id: "nc_intent_001",
        category: :intent,
        statement:
          "The system does NOT infer human intent, motivation, or purpose from detected patterns",
        rationale: "Intent inference would violate non-interventionist principles",
        examples: [
          "Drift patterns are not interpreted as intentional manipulation",
          "System changes are not attributed to specific motivations",
          "No assumptions about user goals or objectives"
        ],
        legal_reference: nil,
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },

      # Predictive Non-Conclusions
      %{
        id: "nc_predictive_001",
        category: :predictive,
        statement:
          "The system does NOT make predictions about individual future behavior or outcomes",
        rationale: "Predictive analytics limited to technical system drift, not human factors",
        examples: [
          "No prediction of individual decision-making",
          "No forecasting of personal outcomes",
          "No anticipation of individual actions"
        ],
        legal_reference: "EU AI Act Article 5.1(d)",
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },

      # Causal Non-Conclusions
      %{
        id: "nc_causal_001",
        category: :causal,
        statement:
          "The system does NOT establish causal relationships between human actions and system outcomes",
        rationale: "Correlation tracking only, no causation claims",
        examples: [
          "Drift is not attributed to specific user actions",
          "System changes are not blamed on individuals",
          "No root cause analysis involving human factors"
        ],
        legal_reference: nil,
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },

      # Evaluative Non-Conclusions
      %{
        id: "nc_evaluative_001",
        category: :evaluative,
        statement: "The system does NOT make value judgments about detected patterns or changes",
        rationale: "Objective measurement only, no subjective evaluation",
        examples: [
          "Drift is not labeled as 'good' or 'bad'",
          "Changes are not deemed 'appropriate' or 'inappropriate'",
          "No quality judgments about decisions"
        ],
        legal_reference: nil,
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      },

      # Discriminative Non-Conclusions
      %{
        id: "nc_discriminative_001",
        category: :discriminative,
        statement:
          "The system does NOT differentiate, profile, or categorize based on protected characteristics",
        rationale: "Anti-discrimination compliance and ethical AI principles",
        examples: [
          "No analysis based on demographics",
          "No profiling by protected categories",
          "No differential treatment or analysis"
        ],
        legal_reference: "EU Charter Article 21",
        active: true,
        created_at: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }
    ]
    |> Enum.map(fn nc -> {nc.id, nc} end)
    |> Map.new()
  end

  defp build_category_index(registry) do
    registry
    |> Enum.reduce(%{}, fn {id, nc}, acc ->
      Map.update(acc, nc.category, MapSet.new([id]), &MapSet.put(&1, id))
    end)
  end

  defp check_for_violations(request, registry, config) do
    # Keywords that trigger boundary checks
    violation_triggers = [
      # Behavioral triggers
      {["behavior", "pattern", "habit", "routine"], :behavioral},
      {["performance", "productivity", "efficiency", "effectiveness"], :performance},
      {["intent", "motivation", "purpose", "goal"], :intent},
      {["predict", "forecast", "anticipate", "expect"], :predictive},
      {["cause", "because", "due to", "result of"], :causal},
      {["good", "bad", "better", "worse", "quality"], :evaluative},
      {["demographic", "gender", "age", "race", "ethnicity"], :discriminative}
    ]

    request_text = stringify_request(request)

    violations =
      violation_triggers
      |> Enum.flat_map(fn {keywords, category} ->
        if Enum.any?(keywords, &String.contains?(String.downcase(request_text), &1)) do
          Map.get(
            registry,
            Map.get(build_category_index(registry), category, MapSet.new())
            |> Enum.at(0),
            %{}
          )
          |> List.wrap()
        else
          []
        end
      end)
      |> Enum.filter(&Map.get(&1, :active))

    # In strict mode, also check for ambiguous requests
    if config.strict_mode &&
         String.contains?(request_text, ["individual", "person", "employee", "user"]) do
      violations ++ [Map.get(registry, "nc_behavioral_001")]
    else
      violations
    end
  end

  defp stringify_request(request) when is_map(request) do
    request
    |> Map.values()
    |> Enum.map(&to_string/1)
    |> Enum.join(" ")
  end

  defp stringify_request(request), do: to_string(request)

  defp format_violation_reason([]), do: "No violations"

  defp format_violation_reason([violation]) do
    "Violates non-conclusion: #{violation.statement}"
  end

  defp format_violation_reason(violations) do
    "Violates #{length(violations)} non-conclusions including: #{List.first(violations).statement}"
  end

  defp count_active(registry) do
    registry
    |> Map.values()
    |> Enum.count(& &1.active)
  end

  defp generate_category_breakdown(state) do
    state.categories
    |> Enum.map(fn {category, ids} ->
      active_count =
        ids
        |> Enum.map(&Map.get(state.registry, &1))
        |> Enum.count(& &1.active)

      {category, %{total: MapSet.size(ids), active: active_count}}
    end)
    |> Map.new()
  end

  defp count_violations(boundary_checks) do
    Enum.count(boundary_checks, &(not &1.result.allowed))
  end

  defp generate_compliance_statement(state) do
    active_count = count_active(state.registry)

    violation_rate =
      if length(state.boundary_checks) > 0 do
        Float.round(
          count_violations(state.boundary_checks) / length(state.boundary_checks) * 100,
          1
        )
      else
        0.0
      end

    """
    System maintains #{active_count} active non-conclusion boundaries across #{map_size(state.categories)} categories.
    Recent boundary check violation rate: #{violation_rate}%.
    Compliance status: #{if violation_rate < 5, do: "COMPLIANT", else: "REVIEW REQUIRED"}
    """
  end
end
