defmodule AiDriftWeb.GovernanceController do
  @moduledoc """
  REST API controller for AI Drift Governance framework.
  Provides endpoints for decision registry, risk management, and compliance.
  """

  use Phoenix.Controller, formats: [:json]
  alias AiDrift.Governance

  action_fallback(AiDriftWeb.FallbackController)

  @doc """
  List registered decision systems
  """
  def list_systems(conn, params) do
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

  @doc """
  Register a new decision system
  """
  def create_system(conn, params) do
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

  @doc """
  Get a specific decision system
  """
  def get_system(conn, %{"id" => system_id}) do
    case Governance.DecisionRegistry.get_system(system_id) do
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

  @doc """
  Classify intent for a drift event
  """
  def classify_intent(conn, params) do
    case Governance.IntentClassifier.classify_intent(
           params["event_data"],
           params["context"] || %{}
         ) do
      {:ok, classification} ->
        json(conn, %{data: classification})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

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

  @doc """
  Generate governance narrative
  """
  def generate_narrative(conn, params) do
    case Governance.NarrativeGenerator.generate_narrative(
           params["event_data"],
           params["narrative_type"] || :executive,
           params["context"] || %{}
         ) do
      {:ok, narrative} ->
        json(conn, %{data: narrative})

      {:error, reason} ->
        conn
        |> put_status(:bad_request)
        |> json(%{error: reason})
    end
  end

  @doc """
  Get governance status overview
  """
  def status(conn, _params) do
    json(conn, %{
      status: "active",
      modules: [
        "DecisionRegistry",
        "IntentClassifier",
        "RiskAccumulation",
        "TimingContext",
        "NarrativeGenerator",
        "NonConclusionRegistry",
        "AlertRouter"
      ],
      version: "1.0.0"
    })
  end
end
