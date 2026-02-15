defmodule AppAiDriftWeb.GovernanceController do
  @moduledoc """
  REST API controller for AI Drift Governance framework.
  Provides endpoints for decision registry, risk management, and compliance.
  """

  use AppAiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AppAiDrift.Governance
  alias AppAiDriftWeb.Schemas.GovernanceSchemas

  action_fallback(AppAiDriftWeb.FallbackController)

  tags(["Governance"])

  operation(:list_decisions,
    summary: "List governance decisions",
    responses: [
      ok: {"Decision list", "application/json", GovernanceSchemas.DecisionList}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  List governance decisions
  """
  def list_decisions(conn, params) do
    tenant_id = params["tenant_id"] || "default"

    case Governance.DecisionRegistry.list_systems(tenant_id) do
      {:ok, systems} ->
        json(conn, %{
          data: systems,
          meta: %{count: length(systems)}
        })

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:create_decision,
    summary: "Create a governance decision",
    request_body: {"Decision input", "application/json", GovernanceSchemas.DecisionInput},
    responses: [
      created: {"Decision created", "application/json", GovernanceSchemas.Decision}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Create a governance decision
  """
  def create_decision(conn, params) do
    tenant_id = params["tenant_id"] || "default"

    case Governance.DecisionRegistry.register_system(tenant_id, params) do
      {:ok, system} ->
        conn
        |> put_status(:created)
        |> json(%{data: system})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: reason})
    end
  end

  operation(:get_decision,
    summary: "Get a governance decision",
    parameters: [
      id: [in: :path, description: "Decision ID", type: :string]
    ],
    responses: [
      ok: {"Decision details", "application/json", GovernanceSchemas.DecisionDetails}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Get a governance decision
  """
  def get_decision(conn, %{"id" => decision_id}) do
    case Governance.DecisionRegistry.get_system(decision_id) do
      {:ok, system} ->
        json(conn, %{data: system})

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "System not found"})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:list_non_conclusions,
    summary: "List non-conclusive outputs",
    responses: [
      ok: {"Non-conclusions list", "application/json", GovernanceSchemas.NonConclusionList}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  List non-conclusive outputs
  """
  def list_non_conclusions(conn, params) do
    case Governance.NonConclusionRegistry.list_non_conclusions(params) do
      {:ok, non_conclusions} ->
        json(conn, %{
          data: non_conclusions,
          meta: %{count: length(non_conclusions)}
        })

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:create_non_conclusion,
    summary: "Create non-conclusion record",
    request_body:
      {"Non-conclusion input", "application/json", GovernanceSchemas.NonConclusionInput},
    responses: [
      created: {"Non-conclusion created", "application/json", GovernanceSchemas.NonConclusion}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Create non-conclusion record
  """
  def create_non_conclusion(conn, params) do
    category = safe_non_conclusion_category(Map.get(params, "category", "unclassified"))
    attrs = Map.drop(params, ["category"])

    case Governance.NonConclusionRegistry.register_non_conclusion(category, attrs) do
      {:ok, non_conclusion} ->
        conn
        |> put_status(:created)
        |> json(%{data: non_conclusion})

      {:error, reason} ->
        conn
        |> put_status(:unprocessable_entity)
        |> json(%{error: reason})
    end
  end

  operation(:classify_intent,
    summary: "Classify decision intent",
    request_body:
      {"Intent classification input", "application/json",
       GovernanceSchemas.IntentClassificationInput},
    responses: [
      ok: {"Intent classification", "application/json", GovernanceSchemas.IntentClassification}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Classify intent for a drift event
  """
  def classify_intent(conn, params) do
    # Build a proper drift event structure from input
    drift_event =
      case params do
        %{"event_data" => data} when is_map(data) ->
          # Use provided event data directly
          data

        %{"text" => text} when is_binary(text) ->
          # Create a minimal drift event from text
          %{
            magnitude: 0.5,
            drift_type: :unclassified,
            confidence_delta: 0.0,
            timestamp: DateTime.utc_now(),
            text: text
          }

        _ ->
          # Default empty drift event
          %{
            magnitude: 0.0,
            drift_type: :unclassified,
            confidence_delta: 0.0,
            timestamp: DateTime.utc_now()
          }
      end

    context = params["context"] || %{}

    case Governance.IntentClassifier.classify_intent(drift_event, context) do
      {:ok, classification} ->
        json(conn, %{data: classification})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:get_risk_accumulation,
    summary: "Get accumulated risk metrics",
    parameters: [
      system_id: [in: :query, description: "System ID", type: :string],
      time_window: [in: :query, description: "Time window (e.g., 24h)", type: :string]
    ],
    responses: [
      ok: {"Risk accumulation", "application/json", GovernanceSchemas.RiskAccumulation}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Get accumulated risk metrics
  """
  def get_risk_accumulation(conn, params) do
    system_id = params["system_id"]
    time_window = params["time_window"] || "24h"

    case Governance.RiskAccumulation.get_accumulated_risk(system_id) do
      {:ok, risk_metrics} ->
        json(conn, %{
          data: risk_metrics,
          meta: %{time_window: time_window}
        })

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:get_timing_context,
    summary: "Get timing context for decision",
    parameters: [
      decision_id: [in: :path, description: "Decision ID", type: :string]
    ],
    responses: [
      ok: {"Timing context", "application/json", GovernanceSchemas.TimingContext}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Get timing context for decision
  """
  def get_timing_context(conn, %{"decision_id" => _decision_id}) do
    case Governance.TimingContext.get_queue_status() do
      {:ok, timing_context} ->
        json(conn, %{data: timing_context})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:generate_narrative,
    summary: "Generate governance narrative",
    request_body: {"Narrative input", "application/json", GovernanceSchemas.NarrativeInput},
    responses: [
      ok: {"Narrative response", "application/json", GovernanceSchemas.NarrativeResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Generate governance narrative
  """
  def generate_narrative(conn, params) do
    # Build proper event structure
    events =
      case params do
        %{"event_data" => data} when is_list(data) ->
          # Use provided event list directly
          data

        %{"event_data" => data} when is_map(data) ->
          # Wrap single event in list
          [data]

        %{"text" => text} when is_binary(text) ->
          # Create a minimal event from text
          [
            %{
              magnitude: 0.5,
              drift_type: :unclassified,
              confidence_delta: 0.0,
              timestamp: DateTime.utc_now(),
              text: text
            }
          ]

        _ ->
          # Default empty event list
          []
      end

    narrative_type =
      case params["narrative_type"] do
        nil -> :executive_summary
        type when is_atom(type) -> type
        type when is_binary(type) -> safe_narrative_type(type)
      end

    context = params["context"] || %{}

    # Note: Function signature is (type, events, context), not (events, type, context)
    case Governance.NarrativeGenerator.generate_narrative(
           narrative_type,
           events,
           context
         ) do
      {:ok, narrative} ->
        json(conn, %{data: narrative})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  operation(:route_alert,
    summary: "Route governance alert",
    request_body:
      {"Alert routing input", "application/json", GovernanceSchemas.AlertRoutingInput},
    responses: [
      ok: {"Alert routing response", "application/json", GovernanceSchemas.AlertRoutingResponse}
    ],
    security: [%{"ApiKeyAuth" => []}]
  )

  @doc """
  Route governance alert
  """
  def route_alert(conn, params) do
    case Governance.AlertRouter.route_alert(params) do
      {:ok, routing_result} ->
        json(conn, %{data: routing_result})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  @valid_non_conclusion_categories ~w(behavioral performance intent predictive causal evaluative discriminative unclassified)a

  defp safe_non_conclusion_category(str) when is_binary(str) do
    Enum.find(@valid_non_conclusion_categories, :unclassified, fn cat ->
      Atom.to_string(cat) == str
    end)
  end

  @valid_narrative_types ~w(executive_summary technical_report compliance_documentation incident_report trend_analysis)a

  defp safe_narrative_type(str) when is_binary(str) do
    Enum.find(@valid_narrative_types, :executive_summary, fn t ->
      Atom.to_string(t) == str
    end)
  end
end
