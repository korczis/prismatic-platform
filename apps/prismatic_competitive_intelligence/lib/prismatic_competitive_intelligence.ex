defmodule PrismaticCompetitiveIntelligence do
  @moduledoc """
  OMEGA HOTEL SQUAD - Competitive Intelligence Singularity

  Breakthrough competitive intelligence exceeding human analytical capacity.
  Provides real-time monitoring, predictive analysis, and strategic advantage
  through transcendent intelligence gathering.

  ## Core Capabilities

  - Real-time competitive monitoring across all major cybersecurity vendors
  - Predictive analysis of competitor strategic moves 6-12 months ahead
  - Market intelligence synthesis identifying breakthrough opportunities
  - Competitive weakness analysis for strategic exploitation
  - Technology gap analysis revealing transcendent advantages

  ## Architecture

  ```
  CompetitiveIntelligence
  ├── Monitor (real-time data ingestion)
  ├── Analyzer (predictive analysis engine)
  ├── Synthesizer (market intelligence synthesis)
  ├── Reporter (strategic insights generation)
  └── Dashboard (executive intelligence interface)
  ```
  """

  alias PrismaticCompetitiveIntelligence.{
    Monitor,
    Analyzer,
    Synthesizer,
    Reporter,
    Dashboard
  }

  @doc """
  Start real-time competitive monitoring for specified vendors.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.start_monitoring([:crowdstrike, :sentinelone, :palo_alto])
      {:ok, %{active_monitors: 3, status: :monitoring}}

  """
  @spec start_monitoring(list(atom())) :: {:ok, map()} | {:error, term()}
  def start_monitoring(vendors) when is_list(vendors) do
    Monitor.start_monitoring(vendors)
  end

  @doc """
  Generate predictive analysis for competitor strategic moves.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.predict_moves(:crowdstrike, %{horizon: "6-months"})
      {:ok, %{predictions: [...], confidence: 0.87}}

  """
  @spec predict_moves(atom(), map()) :: {:ok, map()} | {:error, term()}
  def predict_moves(vendor, opts \\ %{}) do
    Analyzer.predict_moves(vendor, opts)
  end

  @doc """
  Synthesize market intelligence to identify breakthrough opportunities.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.synthesize_market_intelligence(%{focus: :emerging_threats})
      {:ok, %{opportunities: [...], strategic_gaps: [...]}}

  """
  @spec synthesize_market_intelligence(map()) :: {:ok, map()} | {:error, term()}
  def synthesize_market_intelligence(opts \\ %{}) do
    Synthesizer.synthesize_intelligence(opts)
  end

  @doc """
  Generate strategic intelligence report for executives.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.generate_report(%{type: :strategic_advantage})
      {:ok, %{report_id: "...", insights: [...], actions: [...]}}

  """
  @spec generate_report(map()) :: {:ok, map()} | {:error, term()}
  def generate_report(opts \\ %{}) do
    Reporter.generate_report(opts)
  end

  @doc """
  Get competitive intelligence dashboard data.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.dashboard_data()
      {:ok, %{vendors: [...], threats: [...], opportunities: [...]}}

  """
  @spec dashboard_data() :: {:ok, map()} | {:error, term()}
  def dashboard_data do
    Dashboard.get_data()
  end

  @doc """
  Analyze competitive weaknesses for strategic exploitation.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.analyze_weaknesses([:crowdstrike, :sentinelone])
      {:ok, %{weaknesses: [...], exploitation_strategies: [...]}}

  """
  @spec analyze_weaknesses(list(atom())) :: {:ok, map()} | {:error, term()}
  def analyze_weaknesses(vendors) when is_list(vendors) do
    Analyzer.analyze_weaknesses(vendors)
  end

  @doc """
  Identify technology gaps revealing transcendent advantages.

  ## Examples

      iex> PrismaticCompetitiveIntelligence.identify_tech_gaps(%{domain: :ai_security})
      {:ok, %{gaps: [...], advantages: [...], investment_areas: [...]}}

  """
  @spec identify_tech_gaps(map()) :: {:ok, map()} | {:error, term()}
  def identify_tech_gaps(opts \\ %{}) do
    Analyzer.identify_tech_gaps(opts)
  end
end
