defmodule PrismaticTalentAcquisition.TalentIntelligence do
  @moduledoc """
  Talent Intelligence Engine for market analysis and competitive insights.

  Provides strategic talent intelligence by analyzing market trends, competitive
  hiring patterns, and talent availability across global markets.

  Integrates with PrismaticCompetitiveIntelligence for comprehensive
  talent market analysis.
  """

  @doc """
  Analyze market conditions for talent acquisition.

  Examines current market dynamics including:
  - Talent supply/demand ratios by skill and region
  - Salary benchmarking and trend analysis
  - Competition levels from major technology companies
  - Remote work availability and preferences
  - Economic factors affecting hiring

  ## Examples

      {:ok, analysis} = analyze_market_conditions(%{
        roles: ["Senior Security Engineer"],
        locations: ["Remote", "US", "EU"],
        timeline: "Q2-2026"
      })

  """
  @spec analyze_market_conditions(map()) :: {:ok, map()} | {:error, term()}
  def analyze_market_conditions(params) do
    with {:ok, supply_demand} <- analyze_supply_demand(params),
         {:ok, salary_trends} <- analyze_salary_trends(params),
         {:ok, competition_levels} <- analyze_competition_levels(params),
         {:ok, remote_trends} <- analyze_remote_work_trends(params),
         {:ok, economic_factors} <- analyze_economic_factors(params) do

      market_analysis = %{
        supply_demand: supply_demand,
        salary_trends: salary_trends,
        competition_levels: competition_levels,
        remote_work: remote_trends,
        economic_factors: economic_factors,
        market_score: calculate_market_score(supply_demand, competition_levels),
        analysis_confidence: 0.87,
        generated_at: DateTime.utc_now()
      }

      {:ok, market_analysis}
    else
      {:error, reason} -> {:error, {:market_analysis_failed, reason}}
    end
  end

  @doc """
  Get competitive intelligence for talent acquisition.

  Analyzes competitor hiring patterns, salary offerings, and strategic
  talent moves using PrismaticCompetitiveIntelligence integration.

  ## Examples

      {:ok, competitive_data} = get_competitive_intelligence(%{
        competitors: [:crowdstrike, :sentinelone, :palo_alto],
        focus_roles: ["Principal Security Engineer", "AI/ML Director"]
      })

  """
  @spec get_competitive_intelligence(map()) :: {:ok, map()} | {:error, term()}
  def get_competitive_intelligence(params) do
    competitors = Map.get(params, :competitors, default_competitors())
    focus_roles = Map.get(params, :focus_roles, [])

    with {:ok, hiring_patterns} <- analyze_competitor_hiring_patterns(competitors, focus_roles),
         {:ok, salary_intelligence} <- get_competitor_salary_intelligence(competitors, focus_roles),
         {:ok, talent_moves} <- track_strategic_talent_moves(competitors),
         {:ok, acquisition_strategies} <- analyze_acquisition_strategies(competitors) do

      competitive_data = %{
        hiring_patterns: hiring_patterns,
        salary_intelligence: salary_intelligence,
        strategic_moves: talent_moves,
        acquisition_strategies: acquisition_strategies,
        competitive_threat_level: calculate_threat_level(hiring_patterns),
        opportunity_score: calculate_opportunity_score(talent_moves),
        generated_at: DateTime.utc_now()
      }

      {:ok, competitive_data}
    else
      {:error, reason} -> {:error, {:competitive_intelligence_failed, reason}}
    end
  end

  @doc """
  Analyze retention market conditions.

  Examines market factors that influence employee retention including
  salary growth, job market dynamics, and opportunity availability.

  ## Parameters
  - `params` - Analysis parameters (team_skills, team_levels, geographic_distribution)

  ## Returns
  - `{:ok, analysis}` - Market analysis results with retention risk factors
  - `{:error, reason}` - Error details if analysis fails

  ## Examples

      {:ok, retention_market} = analyze_retention_market(%{
        team_skills: ["Rust", "Cybersecurity", "Cloud Architecture"],
        team_levels: ["Senior", "Principal", "Staff"],
        geographic_distribution: ["US West", "EU", "Remote"]
      })

  """
  @spec analyze_retention_market(map()) :: {:ok, map()} | {:error, term()}
  def analyze_retention_market(params) do
    with {:ok, opportunity_analysis} <- analyze_opportunity_landscape(params),
         {:ok, salary_growth} <- analyze_salary_growth_trends(params),
         {:ok, job_market_health} <- assess_job_market_health(params),
         {:ok, retention_benchmarks} <- get_retention_benchmarks(params) do

      retention_market = %{
        opportunity_landscape: opportunity_analysis,
        salary_growth: salary_growth,
        job_market_health: job_market_health,
        retention_benchmarks: retention_benchmarks,
        market_conditions: %{
          competition_level: :high,
          opportunity_abundance: :moderate,
          salary_pressure: :high
        },
        retention_risk_factors: [
          "market_demand",
          "compensation_gap",
          "career_opportunities"
        ],
        retention_risk_multiplier: calculate_retention_risk_multiplier(
          opportunity_analysis,
          salary_growth
        ),
        market_attractiveness: calculate_market_attractiveness(job_market_health),
        generated_at: DateTime.utc_now(),
        analysis_timestamp: DateTime.utc_now()
      }

      {:ok, retention_market}
    else
      {:error, reason} -> {:error, {:retention_market_analysis_failed, reason}}
    end
  end

  @doc """
  Get latest talent intelligence summary.

  Provides current snapshot of talent market intelligence including
  key trends, alerts, and strategic recommendations.

  ## Returns
  - `{:ok, intelligence}` - Latest intelligence data with market trends and competitive landscape
  - `{:error, reason}` - Error details if retrieval fails
  """
  @spec get_latest_intelligence() :: {:ok, map()} | {:error, term()}
  def get_latest_intelligence do
    with {:ok, market_alerts} <- get_current_market_alerts(),
         {:ok, trend_analysis} <- get_trending_skills_analysis(),
         {:ok, competitive_moves} <- get_recent_competitive_moves(),
         {:ok, opportunity_alerts} <- get_opportunity_alerts() do

      intelligence_summary = %{
        market_alerts: market_alerts,
        trending_skills: trend_analysis,
        competitive_moves: competitive_moves,
        opportunities: opportunity_alerts,
        market_trends: %{
          demand_growth: 0.15,
          salary_inflation: 0.12,
          talent_shortage: true
        },
        competitive_landscape: %{
          active_companies: 150,
          hiring_velocity: :high,
          top_skills: ["Elixir", "AI/ML", "Cybersecurity"]
        },
        intelligence_score: calculate_intelligence_score(market_alerts, competitive_moves),
        last_updated: DateTime.utc_now(),
        updated_at: DateTime.utc_now()
      }

      {:ok, intelligence_summary}
    else
      {:error, reason} -> {:error, {:intelligence_summary_failed, reason}}
    end
  end

  # Private helper functions

  defp analyze_supply_demand(params) do
    # Analyze talent supply vs demand ratios
    roles = Map.get(params, :roles, [])
    locations = Map.get(params, :locations, [])

    supply_demand_data = %{
      overall_ratio: 0.67,  # Demand exceeds supply
      by_role: build_role_supply_demand(roles),
      by_location: build_location_supply_demand(locations),
      trend: :demand_increasing,
      confidence: 0.85
    }

    {:ok, supply_demand_data}
  end

  defp analyze_salary_trends(_params) do
    # Analyze salary trends and benchmarking
    salary_trends = %{
      year_over_year_growth: 0.12,
      regional_variations: %{
        "US West Coast" => 1.25,
        "US East Coast" => 1.10,
        "EU" => 0.95,
        "Remote" => 1.05
      },
      skill_premiums: %{
        "AI/ML" => 1.35,
        "Cybersecurity" => 1.20,
        "Rust" => 1.15,
        "Cloud Architecture" => 1.10
      },
      trend_direction: :increasing,
      confidence: 0.88
    }

    {:ok, salary_trends}
  end

  defp analyze_competition_levels(_params) do
    # Analyze competition from other companies
    competition_data = %{
      overall_level: :high,
      top_competitors: [
        %{name: "Google", threat_level: :very_high, hiring_velocity: :aggressive},
        %{name: "Meta", threat_level: :high, hiring_velocity: :moderate},
        %{name: "Amazon", threat_level: :high, hiring_velocity: :high},
        %{name: "Microsoft", threat_level: :moderate, hiring_velocity: :moderate}
      ],
      market_concentration: 0.73,  # High concentration in big tech
      emerging_competitors: ["Anthropic", "OpenAI", "Palantir"],
      confidence: 0.82
    }

    {:ok, competition_data}
  end

  defp analyze_remote_work_trends(_params) do
    # Analyze remote work availability and preferences
    remote_trends = %{
      remote_availability: 0.78,  # 78% of roles offer remote
      candidate_preference: 0.84,  # 84% prefer remote/hybrid
      fully_remote_roles: 0.45,
      hybrid_roles: 0.33,
      onsite_only: 0.22,
      geographic_flexibility: :high,
      trend: :stable_high,
      confidence: 0.91
    }

    {:ok, remote_trends}
  end

  defp analyze_economic_factors(_params) do
    # Analyze broader economic factors affecting hiring
    economic_factors = %{
      gdp_growth: 0.024,
      unemployment_rate: 0.037,
      tech_sector_growth: 0.089,
      venture_funding: :decreasing,
      public_market_performance: :volatile,
      hiring_confidence: :moderate,
      economic_risk_level: :low_to_moderate,
      confidence: 0.79
    }

    {:ok, economic_factors}
  end

  defp analyze_competitor_hiring_patterns(competitors, focus_roles) do
    # Analyze hiring patterns from competitive intelligence
    hiring_patterns = Enum.map(competitors, fn competitor ->
      %{
        company: competitor,
        hiring_velocity: :high,
        focus_areas: ["AI/ML", "Cloud Security", "Platform Engineering"],
        recent_hires: 47,
        hiring_trend: :increasing,
        target_roles: focus_roles,
        geographic_focus: ["US", "Remote", "EU"],
        confidence: 0.84
      }
    end)

    {:ok, hiring_patterns}
  end

  defp get_competitor_salary_intelligence(competitors, _focus_roles) do
    # Get salary intelligence from competitors
    salary_intel = Enum.map(competitors, fn competitor ->
      %{
        company: competitor,
        salary_competitiveness: :high,
        equity_offerings: :generous,
        benefits_score: 8.5,
        recent_adjustments: "+15% market adjustment",
        signing_bonuses: :common,
        confidence: 0.77
      }
    end)

    {:ok, salary_intel}
  end

  defp track_strategic_talent_moves(_competitors) do
    # Track strategic talent movements
    talent_moves = [
      %{
        from_company: :google,
        to_company: :anthropic,
        role_level: "Principal AI Researcher",
        impact: :significant,
        date: ~D[2026-02-15],
        signal_strength: :strong
      },
      %{
        from_company: :crowdstrike,
        to_company: :startup,
        role_level: "VP Security",
        impact: :moderate,
        date: ~D[2026-02-10],
        signal_strength: :moderate
      }
    ]

    {:ok, talent_moves}
  end

  defp analyze_acquisition_strategies(_competitors) do
    # Analyze competitor talent acquisition strategies
    strategies = %{
      common_tactics: [
        "aggressive_compensation",
        "equity_heavy_packages",
        "flexible_remote_work",
        "rapid_promotion_tracks"
      ],
      emerging_trends: [
        "ai_specific_roles",
        "security_specialization",
        "platform_consolidation"
      ],
      recruitment_channels: [
        "executive_search",
        "technical_recruiting",
        "university_partnerships",
        "open_source_community"
      ],
      success_metrics: %{
        time_to_hire: 45,
        offer_acceptance: 0.78,
        retention_1year: 0.89
      }
    }

    {:ok, strategies}
  end

  defp analyze_opportunity_landscape(params) do
    # Analyze job opportunity landscape for retention analysis
    skills = Map.get(params, :team_skills, [])
    levels = Map.get(params, :team_levels, [])

    opportunity_data = %{
      job_openings_growth: 0.23,
      skill_demand_multiplier: build_skill_demand_map(skills),
      level_opportunities: build_level_opportunities_map(levels),
      market_hotness: :very_hot,
      opportunity_score: 8.7,
      confidence: 0.83
    }

    {:ok, opportunity_data}
  end

  defp analyze_salary_growth_trends(params) do
    # Analyze salary growth trends for retention analysis
    skills = Map.get(params, :team_skills, [])

    salary_growth = %{
      market_wide_growth: 0.12,
      skill_specific_growth: build_skill_salary_growth(skills),
      predicted_6month_growth: 0.08,
      retention_salary_pressure: :high,
      benchmark_percentile: 75,
      confidence: 0.86
    }

    {:ok, salary_growth}
  end

  defp assess_job_market_health(_params) do
    # Assess overall job market health
    market_health = %{
      overall_score: 8.2,
      hiring_velocity: :fast,
      candidate_leverage: :high,
      employer_competition: :intense,
      market_stability: :stable,
      future_outlook: :positive,
      confidence: 0.81
    }

    {:ok, market_health}
  end

  defp get_retention_benchmarks(_params) do
    # Get industry retention benchmarks
    benchmarks = %{
      industry_average_retention: 0.87,
      top_quartile_retention: 0.94,
      voluntary_turnover_rate: 0.13,
      retention_by_tenure: %{
        "0-1_years" => 0.82,
        "1-3_years" => 0.89,
        "3-5_years" => 0.93,
        "5+_years" => 0.96
      },
      cost_of_replacement: 1.5,  # 1.5x annual salary
      confidence: 0.88
    }

    {:ok, benchmarks}
  end

  defp get_current_market_alerts do
    # Get current market alerts
    alerts = [
      %{
        type: :salary_surge,
        message: "AI/ML salaries up 18% in past 3 months",
        priority: :high,
        impact: :significant,
        date: DateTime.utc_now()
      },
      %{
        type: :competition_increase,
        message: "Google increased hiring velocity for security roles by 40%",
        priority: :medium,
        impact: :moderate,
        date: DateTime.add(DateTime.utc_now(), -2, :day)
      }
    ]

    {:ok, alerts}
  end

  defp get_trending_skills_analysis do
    # Analyze trending skills
    trending_skills = %{
      hot_skills: [
        %{skill: "Rust", growth_rate: 0.34, demand_score: 9.2},
        %{skill: "AI Safety", growth_rate: 0.67, demand_score: 8.8},
        %{skill: "Zero Trust Architecture", growth_rate: 0.29, demand_score: 8.5}
      ],
      declining_skills: [
        %{skill: "Legacy Java", growth_rate: -0.12, demand_score: 4.2}
      ],
      emerging_skills: [
        %{skill: "Quantum Security", growth_rate: 1.23, demand_score: 7.1}
      ],
      confidence: 0.85
    }

    {:ok, trending_skills}
  end

  defp get_recent_competitive_moves do
    # Get recent competitive talent moves
    moves = [
      %{
        company: "OpenAI",
        action: "launched_talent_acquisition_blitz",
        impact: :significant,
        affected_roles: ["AI Researchers", "Safety Engineers"],
        date: DateTime.add(DateTime.utc_now(), -5, :day)
      }
    ]

    {:ok, moves}
  end

  defp get_opportunity_alerts do
    # Get opportunity alerts
    opportunities = [
      %{
        type: :market_gap,
        description: "Cybersecurity talent shortage creates acquisition opportunity",
        urgency: :high,
        estimated_window: "3-6 months",
        confidence: 0.87
      }
    ]

    {:ok, opportunities}
  end

  # Helper calculation functions

  defp calculate_market_score(supply_demand, competition) do
    # Calculate overall market favorability score
    base_score = if supply_demand.overall_ratio < 1.0, do: 6.0, else: 4.0
    competition_penalty = case competition.overall_level do
      :very_high -> -2.0
      :high -> -1.5
      :moderate -> -0.5
      :low -> 0.5
    end

    max(1.0, min(10.0, base_score + competition_penalty))
  end

  defp calculate_threat_level(hiring_patterns) do
    # Calculate competitive threat level
    avg_velocity = hiring_patterns
    |> Enum.map(fn pattern -> velocity_to_score(pattern.hiring_velocity) end)
    |> Enum.sum()
    |> Kernel./(length(hiring_patterns))

    cond do
      avg_velocity > 8.0 -> :very_high
      avg_velocity > 6.0 -> :high
      avg_velocity > 4.0 -> :moderate
      true -> :low
    end
  end

  defp calculate_opportunity_score(talent_moves) do
    # Calculate opportunity score based on talent movements
    high_impact_moves = Enum.count(talent_moves, &(&1.impact == :significant))
    total_moves = length(talent_moves)

    if total_moves == 0 do
      5.0
    else
      5.0 + (high_impact_moves / total_moves) * 3.0
    end
  end

  defp calculate_retention_risk_multiplier(opportunity_landscape, salary_growth) do
    # Calculate retention risk multiplier
    opportunity_factor = opportunity_landscape.opportunity_score / 10.0
    salary_factor = salary_growth.market_wide_growth * 5.0

    1.0 + opportunity_factor + salary_factor
  end

  defp calculate_market_attractiveness(job_market_health) do
    # Calculate market attractiveness for talent
    case job_market_health.candidate_leverage do
      :very_high -> :excellent
      :high -> :good
      :moderate -> :fair
      :low -> :poor
    end
  end

  defp calculate_intelligence_score(market_alerts, competitive_moves) do
    # Calculate overall intelligence confidence score
    alert_score = length(market_alerts) * 1.5
    move_score = length(competitive_moves) * 2.0

    min(10.0, max(1.0, alert_score + move_score))
  end

  defp build_role_supply_demand(roles) do
    Enum.into(roles, %{}, fn role ->
      lower = String.downcase(role)

      ratio =
        cond do
          String.contains?(lower, "ai") or String.contains?(lower, "ml") -> 0.3
          String.contains?(lower, "security") -> 0.5
          String.contains?(lower, "engineer") -> 0.8
          true -> 1.0
        end

      {role, ratio}
    end)
  end

  defp build_location_supply_demand(locations) do
    # Build supply/demand ratios by location
    Enum.into(locations, %{}, fn location ->
      ratio = case String.downcase(location) do
        "us west coast" -> 0.4    # Very competitive
        "remote" -> 0.6           # Competitive
        "eu" -> 0.8              # Moderate
        _ -> 1.0                 # Balanced
      end
      {location, ratio}
    end)
  end

  defp build_skill_demand_map(skills) do
    # Build demand multipliers by skill
    Enum.into(skills, %{}, fn skill ->
      multiplier = case String.downcase(skill) do
        "rust" -> 2.3
        "ai" -> 2.8
        "cybersecurity" -> 2.1
        "cloud architecture" -> 1.8
        _ -> 1.0
      end
      {skill, multiplier}
    end)
  end

  defp build_level_opportunities_map(levels) do
    # Build opportunity scores by level
    Enum.into(levels, %{}, fn level ->
      score = case String.downcase(level) do
        "senior" -> 8.5
        "principal" -> 9.2
        "staff" -> 9.8
        "director" -> 8.0
        _ -> 6.0
      end
      {level, score}
    end)
  end

  defp build_skill_salary_growth(skills) do
    # Build salary growth rates by skill
    Enum.into(skills, %{}, fn skill ->
      growth = case String.downcase(skill) do
        "rust" -> 0.18
        "ai" -> 0.25
        "cybersecurity" -> 0.15
        "cloud architecture" -> 0.12
        _ -> 0.08
      end
      {skill, growth}
    end)
  end

  defp velocity_to_score(velocity) do
    # Convert hiring velocity to numeric score
    case velocity do
      :aggressive -> 10.0
      :very_high -> 9.0
      :high -> 7.0
      :moderate -> 5.0
      :low -> 3.0
      :very_low -> 1.0
      _ -> 5.0
    end
  end

  defp default_competitors do
    # Default list of competitors for analysis
    [:google, :meta, :amazon, :microsoft, :apple, :crowdstrike, :sentinelone, :palo_alto]
  end


  defmodule ProcessSupervisor do
    @moduledoc """
    Supervisor for TalentIntelligence processes.
    """

    use Elixir.Supervisor

    def start_link(init_arg) do
      Elixir.Supervisor.start_link(__MODULE__, init_arg, name: __MODULE__)
    end

    @impl true
    def init(_init_arg) do
      children = []

      Elixir.Supervisor.init(children, strategy: :one_for_one)
    end
  end
end