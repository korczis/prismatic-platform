defmodule PrismaticPresales do
  @moduledoc """
  Prismatic Presales - AI-powered presales analysis platform.

  Provides comprehensive presales intelligence including:
  - Opportunity scoring with ML-powered analysis
  - Competitive intelligence and monitoring
  - Pricing strategy and ROI modeling
  - Proposal and document generation
  - Case management and knowledge evolution

  ## Usage

      # Score an opportunity
      PrismaticPresales.score_opportunity(%{
        client_size: :sme,
        industry: :fintech,
        budget_range: 200_000,
        timeline_weeks: 24
      })

      # Create a case
      PrismaticPresales.create_case("Fintech Portal", client: "Tech Corp", industry: :fintech)

      # Run full analysis
      PrismaticPresales.analyze("opportunity-slug", depth: :full)

  ## Integration

  Integrates with:
  - Prismatic OSINT for competitive research
  - Prismatic IR/PVM for document generation
  - MCP Blackboard for coordination
  - AIAD agent ecosystem
  """

  alias PrismaticPresales.{CaseManager, CompetitiveIntelligence, OpportunityScorer, PricingEngine}

  @doc """
  Score an opportunity based on provided attributes.

  Returns opportunity score (0-100), confidence level, risk factors,
  and go/no-go recommendation.
  """
  @spec score_opportunity(map()) :: {:ok, map()} | {:error, term()}
  def score_opportunity(opportunity_data) do
    OpportunityScorer.predict_score(opportunity_data)
  end

  @doc """
  Create a new presales case with structured directory.
  """
  @spec create_case(String.t(), keyword()) :: {:ok, String.t()} | {:error, term()}
  def create_case(name, opts \\ []) do
    CaseManager.create(name, opts)
  end

  @doc """
  Run full presales analysis on an opportunity.
  """
  @spec analyze(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(case_id, opts \\ []) do
    CaseManager.analyze(case_id, opts)
  end

  @doc """
  Get competitive intelligence for a target.
  """
  @spec research_competitors(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def research_competitors(target, opts \\ []) do
    CompetitiveIntelligence.research(target, opts)
  end

  @doc """
  Generate pricing strategy for an opportunity.
  """
  @spec generate_pricing(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def generate_pricing(case_id, opts \\ []) do
    PricingEngine.generate_strategy(case_id, opts)
  end

  @doc """
  List all presales cases.
  """
  @spec list_cases(keyword()) :: {:ok, list(map())} | {:error, term()}
  def list_cases(opts \\ []) do
    CaseManager.list(opts)
  end

  @doc """
  Get case status and progress.
  """
  @spec case_status(String.t()) :: {:ok, map()} | {:error, term()}
  def case_status(case_id) do
    CaseManager.status(case_id)
  end
end
