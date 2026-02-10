defmodule PrismaticWeb.GraphQL.Intelligence.Schema do
  @moduledoc """
  GraphQL schema definition for the Intelligence API.

  Assembles types, queries, mutations, and subscriptions into a complete
  GraphQL schema that can be served via HTTP POST or WebSocket.

  ## Schema Structure

  ```graphql
  type Query {
    # Unified overview
    intelligenceOverview: IntelligenceOverview

    # Quality Prediction Engine
    qualityPredictions: [QualityPrediction!]!
    qualityPrediction(horizon: PredictionHorizon!): QualityPrediction
    predictionDashboard: PredictionDashboard
    alertStatus: AlertStatusResponse
    currentFeatures: FeatureSet
    modelStatus: ModelStatus
    predictionHistory(limit: Int, horizon: PredictionHorizon): [QualityPrediction!]!

    # Quality Floor Guardian
    qualityGuardianStatus: QualityGuardianStatus
    qualityDashboard: QualityDashboardMetrics
    trendAnalysis: TrendAnalysis
    domainHealth: JSON

    # Self-Healing Coordinator
    healingStatus: HealingStatus
    healthStatus: JSON
    healingHistory(limit: Int): [HealingEvent!]!
    pendingIssues: [JSON!]!

    # Failure Pattern Engine
    failureEngineStatus: FailureEngineStatus
    failurePatterns: [FailurePattern!]!
    failurePredictions(component: String): [FailurePrediction!]!
    anomalies: [Anomaly!]!
    failureHistory(limit: Int): [JSON!]!
  }

  type Subscription {
    predictionUpdated(horizon: PredictionHorizon): QualityPrediction
    alertLevelChanged: AlertLevelChangeEvent
    qualityAlertReceived(minSeverity: String): QualityAlertEvent
    autoEvolutionTriggered: AutoEvolutionEvent
    emergencyBlockActivated: EmergencyBlockEvent
    intelligenceHeartbeat: IntelligenceHeartbeat
  }
  ```

  ## Endpoint

  The schema is served at `/graphql/intelligence` and supports:
  - POST requests for queries
  - WebSocket connections for subscriptions
  - GET requests for schema introspection
  """

  alias PrismaticWeb.GraphQL.Intelligence.Resolvers
  alias PrismaticWeb.GraphQL.Intelligence.Subscriptions
  alias PrismaticWeb.GraphQL.Intelligence.Types

  # ==========================================================================
  # Schema Assembly
  # ==========================================================================

  @doc """
  Returns the complete schema definition including types, queries, and subscriptions.
  """
  @spec schema() :: map()
  def schema do
    %{
      types: Types.schema_definitions(),
      queries: query_definitions(),
      mutations: [],
      subscriptions: Subscriptions.subscription_definitions(),
      scalars: scalar_definitions(),
      description:
        "Intelligence Systems GraphQL API for real-time quality prediction, " <>
          "quality monitoring, self-healing, and failure pattern analysis."
    }
  end

  @doc """
  Returns the schema as SDL (Schema Definition Language) text.
  """
  @spec to_sdl() :: String.t()
  def to_sdl do
    schema_def = schema()

    [
      "# Intelligence Systems GraphQL Schema",
      "# Auto-generated from PrismaticSafety GenServer systems",
      "#",
      "# Systems:",
      "#   - Quality Prediction Engine (ML-based forecasting)",
      "#   - Quality Floor Guardian (autonomous monitoring)",
      "#   - Self-Healing Coordinator (platform resilience)",
      "#   - Failure Pattern Engine (failure detection)",
      "",
      generate_scalar_sdl(schema_def.scalars),
      generate_enum_sdl(schema_def.types),
      generate_type_sdl(schema_def.types),
      generate_query_sdl(schema_def.queries),
      generate_subscription_sdl(schema_def.subscriptions)
    ]
    |> List.flatten()
    |> Enum.join("\n")
  end

  @doc """
  Resolves a query field by name.

  Used by the GraphQL controller to dispatch queries to the correct resolver.
  """
  @spec resolve_query(String.t(), map(), map()) :: {:ok, term()} | {:error, String.t()}
  def resolve_query(field_name, args, resolution) do
    case resolver_for_query(field_name) do
      nil ->
        {:error, "Unknown query field: #{field_name}"}

      resolver_fn ->
        resolver_fn.(%{}, args, resolution)
    end
  end

  @doc """
  Returns the resolver function for a given query field name.
  """
  @spec resolver_for_query(String.t()) :: (map(), map(), map() -> {:ok, term()} | {:error, term()}) | nil
  def resolver_for_query(field_name) do
    resolver_map()[field_name]
  end

  # ==========================================================================
  # Query Definitions
  # ==========================================================================

  @spec query_definitions() :: [map()]
  defp query_definitions do
    [
      # Unified overview
      query_field(
        "intelligenceOverview",
        {:object, "IntelligenceOverview"},
        "Unified intelligence overview aggregating all four subsystem dashboards",
        []
      ),

      # Quality Prediction Engine
      query_field(
        "qualityPredictions",
        {:list, {:object, "QualityPrediction"}},
        "Quality predictions for all time horizons (1h, 4h, 24h, 7d)",
        []
      ),
      query_field(
        "qualityPrediction",
        {:object, "QualityPrediction"},
        "Quality prediction for a specific time horizon",
        [arg("horizon", {:non_null, :string}, "Time horizon: HOUR_1, HOUR_4, HOUR_24, DAY_7")]
      ),
      query_field(
        "predictionDashboard",
        {:object, "PredictionDashboard"},
        "Complete prediction dashboard data optimized for visualization",
        []
      ),
      query_field("alertStatus", :json, "Current alert status based on quality predictions", []),
      query_field(
        "currentFeatures",
        {:object, "FeatureSet"},
        "Current system feature values used for ML predictions",
        []
      ),
      query_field("modelStatus", {:object, "ModelStatus"}, "ML model training status and accuracy metrics", []),
      query_field(
        "predictionHistory",
        {:list, {:object, "QualityPrediction"}},
        "Historical predictions with optional filtering",
        [
          arg("limit", :integer, "Maximum entries to return (default: 100)"),
          arg("horizon", :string, "Filter by prediction horizon")
        ]
      ),

      # Quality Floor Guardian
      query_field(
        "qualityGuardianStatus",
        {:object, "QualityGuardianStatus"},
        "Quality Floor Guardian current operational status",
        []
      ),
      query_field(
        "qualityDashboard",
        {:object, "QualityDashboardMetrics"},
        "Comprehensive quality dashboard metrics including trends and alerts",
        []
      ),
      query_field(
        "trendAnalysis",
        {:object, "TrendAnalysis"},
        "Quality trend analysis with regression risk assessment",
        []
      ),
      query_field("domainHealth", :json, "Per-domain quality health status across all quality domains", []),

      # Self-Healing Coordinator
      query_field(
        "healingStatus",
        {:object, "HealingStatus"},
        "Self-Healing Coordinator comprehensive status and statistics",
        []
      ),
      query_field("healthStatus", :json, "Current platform health status from the coordinator", []),
      query_field("healingHistory", {:list, {:object, "HealingEvent"}}, "Self-healing event history", [
        arg("limit", :integer, "Maximum entries to return (default: 50)")
      ]),
      query_field("pendingIssues", {:list, :json}, "Issues awaiting resolution by the self-healing system", []),

      # Failure Pattern Engine
      query_field(
        "failureEngineStatus",
        {:object, "FailureEngineStatus"},
        "Failure Pattern Engine operational status",
        []
      ),
      query_field(
        "failurePatterns",
        {:list, {:object, "FailurePattern"}},
        "Known failure patterns from the ML pattern library",
        []
      ),
      query_field(
        "failurePredictions",
        {:list, {:object, "FailurePrediction"}},
        "Predicted failures with probabilities and prevention recommendations",
        [arg("component", :string, "Optional component name to filter predictions")]
      ),
      query_field("anomalies", {:list, {:object, "Anomaly"}}, "Detected anomalies in system behavior patterns", []),
      query_field("failureHistory", {:list, :json}, "Recent failure event history", [
        arg("limit", :integer, "Maximum entries to return (default: 100)")
      ])
    ]
  end

  # ==========================================================================
  # Resolver Map
  # ==========================================================================

  @spec resolver_map() :: %{String.t() => function()}
  defp resolver_map do
    %{
      # Unified
      "intelligenceOverview" => &Resolvers.resolve_overview/3,

      # Prediction Engine
      "qualityPredictions" => &Resolvers.resolve_predictions/3,
      "qualityPrediction" => &Resolvers.resolve_prediction/3,
      "predictionDashboard" => &Resolvers.resolve_prediction_dashboard/3,
      "alertStatus" => &Resolvers.resolve_alert_status/3,
      "currentFeatures" => &Resolvers.resolve_features/3,
      "modelStatus" => &Resolvers.resolve_model_status/3,
      "predictionHistory" => &Resolvers.resolve_prediction_history/3,

      # Quality Guardian
      "qualityGuardianStatus" => &Resolvers.resolve_guardian_status/3,
      "qualityDashboard" => &Resolvers.resolve_quality_dashboard/3,
      "trendAnalysis" => &Resolvers.resolve_trend_analysis/3,
      "domainHealth" => &Resolvers.resolve_domain_health/3,

      # Self-Healing
      "healingStatus" => &Resolvers.resolve_healing_status/3,
      "healthStatus" => &Resolvers.resolve_health_status/3,
      "healingHistory" => &Resolvers.resolve_healing_history/3,
      "pendingIssues" => &Resolvers.resolve_pending_issues/3,

      # Failure Patterns
      "failureEngineStatus" => &Resolvers.resolve_failure_engine_status/3,
      "failurePatterns" => &Resolvers.resolve_failure_patterns/3,
      "failurePredictions" => &Resolvers.resolve_failure_predictions/3,
      "anomalies" => &Resolvers.resolve_anomalies/3,
      "failureHistory" => &Resolvers.resolve_failure_history/3
    }
  end

  # ==========================================================================
  # Scalar Definitions
  # ==========================================================================

  @spec scalar_definitions() :: [map()]
  defp scalar_definitions do
    [
      %{
        name: "DateTime",
        description: "ISO 8601 datetime string (e.g., 2026-01-31T12:00:00Z)"
      },
      %{
        name: "JSON",
        description: "Arbitrary JSON data (object, array, or primitive)"
      }
    ]
  end

  # ==========================================================================
  # SDL Generation
  # ==========================================================================

  @spec generate_scalar_sdl([map()]) :: [String.t()]
  defp generate_scalar_sdl(scalars) do
    Enum.flat_map(scalars, fn s ->
      [
        "\"\"\"#{s.description}\"\"\"",
        "scalar #{s.name}",
        ""
      ]
    end)
  end

  @spec generate_enum_sdl([map()]) :: [String.t()]
  defp generate_enum_sdl(types) do
    types
    |> Enum.filter(&(&1.kind == :enum))
    |> Enum.flat_map(fn enum_def ->
      values = Enum.map_join(enum_def.values, "\n  ", &"#{&1}")

      [
        "\"\"\"#{enum_def.description}\"\"\"",
        "enum #{enum_def.name} {",
        "  #{values}",
        "}",
        ""
      ]
    end)
  end

  @spec generate_type_sdl([map()]) :: [String.t()]
  defp generate_type_sdl(types) do
    types
    |> Enum.filter(&(&1.kind == :object))
    |> Enum.flat_map(fn type_def ->
      fields =
        Enum.map_join(type_def.fields, "\n", fn f ->
          type_str = sdl_type(f.type)
          "  \"\"\"#{f.description}\"\"\"\n  #{f.name}: #{type_str}"
        end)

      [
        "\"\"\"#{type_def.description}\"\"\"",
        "type #{type_def.name} {",
        fields,
        "}",
        ""
      ]
    end)
  end

  @spec generate_query_sdl([map()]) :: [String.t()]
  defp generate_query_sdl(queries) do
    fields =
      Enum.map_join(queries, "\n", fn q ->
        args_str = sdl_args(q.args)
        type_str = sdl_type(q.type)
        "  \"\"\"#{q.description}\"\"\"\n  #{q.name}#{args_str}: #{type_str}"
      end)

    [
      "type Query {",
      fields,
      "}",
      ""
    ]
  end

  @spec generate_subscription_sdl([map()]) :: [String.t()]
  defp generate_subscription_sdl(subscriptions) do
    fields =
      Enum.map_join(subscriptions, "\n", fn s ->
        args_str = sdl_args(s.args)
        type_str = sdl_type(s.type)
        "  \"\"\"#{s.description}\"\"\"\n  #{s.name}#{args_str}: #{type_str}"
      end)

    [
      "type Subscription {",
      fields,
      "}",
      ""
    ]
  end

  @spec sdl_type(term()) :: String.t()
  defp sdl_type(:string), do: "String"
  defp sdl_type(:integer), do: "Int"
  defp sdl_type(:float), do: "Float"
  defp sdl_type(:boolean), do: "Boolean"
  defp sdl_type(:id), do: "ID"
  defp sdl_type(:json), do: "JSON"
  defp sdl_type(:datetime), do: "DateTime"
  defp sdl_type({:non_null, inner}), do: "#{sdl_type(inner)}!"
  defp sdl_type({:list, inner}), do: "[#{sdl_type(inner)}]"
  defp sdl_type({:object, name}), do: name
  defp sdl_type({:enum, name, _values}), do: name
  defp sdl_type(_), do: "JSON"

  @spec sdl_args([map()]) :: String.t()
  defp sdl_args([]), do: ""

  defp sdl_args(args) do
    inner =
      Enum.map_join(args, ", ", fn a ->
        type_str = sdl_type(a.type)
        "#{a.name}: #{type_str}"
      end)

    "(#{inner})"
  end

  # ==========================================================================
  # Schema Helpers
  # ==========================================================================

  @spec query_field(String.t(), term(), String.t(), [map()]) :: map()
  defp query_field(name, type, description, args) do
    %{
      name: name,
      type: type,
      description: description,
      args: args
    }
  end

  @spec arg(String.t(), term(), String.t()) :: map()
  defp arg(name, type, description) do
    %{
      name: name,
      type: type,
      description: description,
      default: nil
    }
  end
end
