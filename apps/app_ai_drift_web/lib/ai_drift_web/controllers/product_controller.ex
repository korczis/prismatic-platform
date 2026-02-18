defmodule AppAiDriftWeb.ProductController do
  @moduledoc """
  Product information controller for AI Drift Enterprise API.

  Exposes the product contract, capabilities, compliance frameworks,
  and demo scenarios through REST endpoints. All responses are read-only
  projections from the core product modules.

  No scoring logic, no mutation, no side effects.
  """

  use AppAiDriftWeb, :controller
  use OpenApiSpex.ControllerSpecs

  alias AppAiDrift.Product.{Contract, Facade}

  action_fallback(AppAiDriftWeb.FallbackController)

  tags(["Product"])

  operation(:contract,
    summary: "Get enterprise API contract",
    description: """
    Returns the complete enterprise API contract specification including
    version, authentication requirements, rate limits, and all available
    endpoints. This is the authoritative reference for API integrations.
    """,
    responses: %{
      200 =>
        {"API Contract", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.ContractResponse}
    }
  )

  @doc """
  Returns the enterprise API contract specification.
  """
  def contract(conn, _params) do
    json(conn, %{
      data: Contract.api_surface(),
      meta: %{
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  operation(:capabilities,
    summary: "List product capabilities",
    description: """
    Returns all AI Drift Governance capabilities with their current
    operational status and confidence levels. Use this to understand
    what the product can do and verify operational readiness.
    """,
    responses: %{
      200 =>
        {"Capabilities list", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.CapabilitiesResponse}
    }
  )

  @doc """
  Returns the list of product capabilities with status.
  """
  def capabilities(conn, _params) do
    capabilities = Facade.capabilities()

    json(conn, %{
      data: capabilities,
      meta: %{
        count: length(capabilities),
        product_version: Contract.version(),
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  operation(:compliance_frameworks,
    summary: "List supported compliance frameworks",
    description: """
    Returns all supported compliance frameworks with their mapping
    to AI Drift capabilities. Each framework includes article-level
    or clause-level mapping showing which capabilities satisfy which
    regulatory requirements.
    """,
    responses: %{
      200 =>
        {"Compliance frameworks", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.ComplianceFrameworksResponse}
    }
  )

  @doc """
  Returns supported compliance frameworks with capability mapping.
  """
  def compliance_frameworks(conn, _params) do
    frameworks =
      Contract.supported_frameworks()
      |> Enum.map(fn framework ->
        case Contract.compliance_mapping(framework) do
          {:ok, mapping} -> mapping
          {:error, _} -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    json(conn, %{
      data: frameworks,
      meta: %{
        count: length(frameworks),
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  operation(:manifest,
    summary: "Get product manifest",
    description: """
    Returns the complete product manifest including tagline, version,
    capabilities, compliance frameworks, API surface, and demo scenario.
    This is the primary endpoint for enterprise evaluation and sales.
    """,
    responses: %{
      200 =>
        {"Product manifest", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.ManifestResponse}
    }
  )

  @doc """
  Returns the complete product manifest.
  """
  def manifest(conn, _params) do
    manifest = Facade.product_manifest()

    json(conn, %{
      data: manifest,
      meta: %{
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  operation(:demo_scenario,
    summary: "Get enterprise demo scenario",
    description: """
    Returns the step-by-step enterprise demo scenario specification.
    Use this to walk through a complete governance workflow demonstration
    for enterprise evaluation.
    """,
    responses: %{
      200 =>
        {"Demo scenario", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.DemoScenarioResponse}
    }
  )

  @doc """
  Returns the enterprise demo scenario.
  """
  def demo_scenario(conn, _params) do
    scenario = Contract.demo_scenario()

    json(conn, %{
      data: scenario,
      meta: %{
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  operation(:telemetry,
    summary: "Get real-time telemetry snapshot",
    description: """
    Returns a point-in-time telemetry snapshot from all AI Drift
    subsystems. Includes operational status, throughput metrics,
    and quality indicators.
    """,
    responses: %{
      200 =>
        {"Telemetry snapshot", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.TelemetryResponse}
    }
  )

  @doc """
  Returns real-time telemetry snapshot.
  """
  def telemetry(conn, _params) do
    snapshot = Facade.telemetry_snapshot()

    json(conn, %{
      data: snapshot,
      meta: %{
        generated_at: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    })
  end

  operation(:compliance_overview,
    summary: "Get compliance overview for tenant",
    description: """
    Returns compliance status across all supported frameworks for
    a specific tenant. Includes framework-level and article-level
    compliance assessments.
    """,
    parameters: [
      tenant_id: [
        in: :path,
        type: :string,
        description: "Tenant identifier",
        example: "tenant_001"
      ]
    ],
    responses: %{
      200 =>
        {"Compliance overview", "application/json",
         AppAiDriftWeb.Schemas.ProductSchemas.ComplianceOverviewResponse}
    }
  )

  @doc """
  Returns compliance overview for a tenant.
  """
  def compliance_overview(conn, %{"tenant_id" => tenant_id}) do
    {:ok, overview} = Facade.compliance_overview(tenant_id)
    json(conn, %{data: overview})
  end
end
