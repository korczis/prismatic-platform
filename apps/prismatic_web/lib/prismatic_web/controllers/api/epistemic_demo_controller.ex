# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticWeb.API.EpistemicDemoController do
  @moduledoc """
  API controller for demonstrating the epistemic pipeline.

  Provides endpoints to showcase the B+A approach with real entity testing.
  """

  use PrismaticWeb, :controller

  alias Prismatic.Epistemic.Assertion
  alias Prismatic.Epistemic.ConflictDetector
  alias Prismatic.Epistemic.Entity
  alias Prismatic.Epistemic.MycelialIntegration
  alias Prismatic.Epistemic.Pipeline
  alias Prismatic.Epistemic.SourceSpec

  require Logger

  @doc """
  GET /api/epistemic/demo
  Returns a simple status and overview of the epistemic system.
  """
  def index(conn, _params) do
    sources = SourceSpec.list_ids()
    health = MycelialIntegration.network_health()

    demo_data = %{
      status: "operational",
      version: "1.0.0",
      approach: "B+A (Source-first + Entity-first)",
      wave1_sources: sources,
      mycelial_health: health,
      capabilities: [
        "Multi-source data collection",
        "Evidence-backed assertions",
        "Conflict detection",
        "Identity mismatch detection",
        "Gap analysis",
        "Mycelial pattern propagation"
      ]
    }

    json(conn, demo_data)
  end

  @doc """
  POST /api/epistemic/demo/quick-test
  Runs a quick test with predefined entities (safe, no external calls).
  """
  def quick_test(conn, _params) do
    Logger.info("[EpistemicDemo] Running quick test")

    test_entities = [
      %{type: :email, address: "demo@example.com"},
      # REAL:DOCTEST_OK - documentation/test example
      %{type: :domain, name: "example.com"},
      %{type: :company, ico: "12345678", name: "Demo Company"}
    ]

    results =
      Enum.map(test_entities, fn entity ->
        canonical_id = Entity.canonical_id(entity)
        applicable_sources = Entity.applicable_sources(entity)

        %{
          entity: canonical_id,
          type: entity.type,
          applicable_sources: applicable_sources,
          status: "ready"
        }
      end)

    summary = %{
      test_type: "quick_normalization_test",
      entities_tested: length(test_entities),
      total_sources: length(SourceSpec.list_ids()),
      results: results,
      status: "completed",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    json(conn, summary)
  end

  @doc """
  POST /api/epistemic/demo/run-pipeline
  Runs the full epistemic pipeline on a provided entity.
  WARNING: This makes external HTTP calls.
  """
  def run_pipeline(conn, %{"entity" => entity_params}) do
    Logger.info("[EpistemicDemo] Running pipeline for entity: #{inspect(entity_params)}")

    with {:ok, entity} <- normalize_entity_params(entity_params),
         {:ok, result} <- Pipeline.run(entity) do
      summary = Pipeline.summarize(result)

      response = %{
        entity: Entity.canonical_id(entity),
        pipeline_result: summary,
        conflicts: result.conflicts,
        gaps: result.gaps,
        status: "completed",
        timestamp: DateTime.truncate(DateTime.utc_now(), :second)
      }

      # Propagate patterns to mycelial network
      if result.assertions != [] do
        Enum.each(result.assertions, &MycelialIntegration.propagate_evidence/1)
      end

      if result.conflicts != [] do
        Enum.each(result.conflicts, &MycelialIntegration.propagate_conflict/1)
        MycelialIntegration.evolve_from_conflicts(result.conflicts)
      end

      json(conn, response)
    else
      {:error, reason} ->
        Logger.error("[EpistemicDemo] Pipeline failed: #{inspect(reason)}")

        conn
        |> put_status(:bad_request)
        |> json(%{error: "Pipeline failed", reason: inspect(reason)})
    end
  end

  @doc """
  POST /api/epistemic/demo/conflict-demo
  Demonstrates conflict detection with predefined conflicting data.
  """
  def conflict_demo(conn, _params) do
    Logger.info("[EpistemicDemo] Running conflict detection demo")

    # Create sample conflicting assertions for the famous IČO case
    ico_entity = %{type: :company, ico: "45274649", name: "IČO 45274649"}

    # User assumption vs ARES reality
    assertion1 = Assertion.new(:company_name, ico_entity, "Česká spořitelna", :user_assumption, "mock_hash1")
    assertion2 = Assertion.new(:company_name, ico_entity, "ČEZ, a. s.", :cz_ares, "mock_hash2")

    assertions = [assertion1, assertion2]
    conflicts = ConflictDetector.detect_conflicts(assertions)
    conflict_summary = ConflictDetector.summarize(conflicts)

    demo_result = %{
      demo_type: "identity_mismatch_detection",
      entity: Entity.canonical_id(ico_entity),
      scenario: "User assumed 'Česká spořitelna' but ARES registry shows 'ČEZ, a. s.'",
      assertions_count: length(assertions),
      conflicts_detected: length(conflicts),
      conflict_details: conflicts,
      conflict_summary: conflict_summary,
      epistemic_value: "Demonstrates how the epistemic engine catches incorrect assumptions with authoritative sources",
      status: "completed",
      timestamp: DateTime.truncate(DateTime.utc_now(), :second)
    }

    # Propagate the conflict for learning
    if conflicts != [] do
      Enum.each(conflicts, &MycelialIntegration.propagate_conflict/1)
    end

    json(conn, demo_result)
  end

  @doc """
  GET /api/epistemic/demo/sources
  Returns information about all Wave-1 sources.
  """
  def sources(conn, _params) do
    sources = SourceSpec.wave1_sources()

    formatted_sources =
      Enum.map(sources, fn {source_id, spec} ->
        %{
          id: source_id,
          name: spec.name,
          category: spec.category,
          base_confidence: spec.trust_profile.base_confidence,
          reliability_score: spec.trust_profile.reliability_score,
          rate_limit: spec.rate_limit,
          failure_modes: spec.failure_modes,
          supported_entities: spec.supported_entities
        }
      end)

    json(conn, %{
      wave: 1,
      sources: formatted_sources,
      count: length(formatted_sources)
    })
  end

  # Private helpers

  defp normalize_entity_params(%{"type" => "email", "address" => address}) do
    {:ok, %{type: :email, address: address, name: address}}
  end

  defp normalize_entity_params(%{"type" => "domain", "name" => name}) do
    {:ok, %{type: :domain, name: name}}
  end

  defp normalize_entity_params(%{"type" => "company", "ico" => ico}) do
    {:ok, %{type: :company, ico: ico, name: "IČO #{ico}"}}
  end

  defp normalize_entity_params(params) do
    {:error, "Invalid entity parameters: #{inspect(params)}"}
  end
end
