defmodule SparklineWeb.ApiSpec do
  @moduledoc """
  OpenAPI specification for Sparkline API
  """

  alias OpenApiSpex.{OpenApi, Server, Info}
  alias SparklineWeb.{Endpoint, Router}
  alias SparklineWeb.Schemas.SparklineAnalyzeApi

  @behaviour OpenApi

  @impl OpenApi
  def spec do
    %OpenApi{
      info: %Info{
        title: "Sparkline CORE Analysis API",
        version: "1.1.0",
        description: """
        ## Sparkline CORE Analysis Engine

        Production API for the Sparkline CORE v1.1.0 strategic content analysis engine.

        ### Single Mode Operation:
        - **CORE Mode ONLY**: Full epistemic analysis with Monte Carlo simulation (~8s)
        - **No Mode Switching**: API always uses CORE - no parameters or fallback options
        - **Internal Baseline**: LITE exists only internally for validation (not exposed)

        ### CORE Engine Features:
        - Deterministic analysis with seeded randomness
        - Epistemic confidence splitting (content vs model confidence)
        - Monte Carlo distribution simulation (1000+ iterations)
        - Platform-specific algorithmic gates analysis
        - Counterfactual scenario generation with impact scoring
        - Audience resonance modeling across archetypes
        - Truth claims extraction with confidence scoring
        - Uncertainty detection and conflict resolution

        ### Production Use Cases:
        - Strategic content optimization for paying customers
        - Data-driven posting decisions based on epistemic confidence
        - Platform-specific content adaptation strategies
        - A/B testing scenarios with counterfactual analysis
        - Engagement prediction with distribution modeling
        """
      },
      servers: [
        Server.from_endpoint(Endpoint)
      ],
      paths: OpenApiSpex.Paths.from_router(Router),
      components: %OpenApiSpex.Components{
        schemas: %{
          "SparklineAnalyzeRequest" => SparklineAnalyzeApi.AnalyzeRequest,
          "SparklineAnalyzeResponse" => SparklineAnalyzeApi.AnalyzeResponse,
          "SparklineErrorResponse" => SparklineAnalyzeApi.ErrorResponse
        }
      }
    }
    |> OpenApiSpex.resolve_schema_modules()
  end
end
