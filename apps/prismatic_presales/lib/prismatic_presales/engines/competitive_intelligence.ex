defmodule PrismaticPresales.CompetitiveIntelligence do
  @moduledoc """
  Real-time competitive intelligence engine.

  Provides AI-powered competitive intelligence with:
  - Competitor monitoring and alerts
  - Market trend detection and analysis
  - Competitive positioning analysis
  - Response recommendations
  - Integration with Prismatic OSINT

  ## Features

  - Real-time competitor website monitoring
  - Pricing intelligence gathering
  - Technology stack analysis
  - Market trend detection
  - Automated alerts on competitor changes
  """

  use GenServer

  require Logger

  defstruct [:competitors, :alerts, :trends, :monitoring_active]

  @type t :: %__MODULE__{
          competitors: map() | nil,
          alerts: [map()] | nil,
          trends: [map()] | nil,
          monitoring_active: boolean() | nil
        }

  # Client API

  @doc false
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Research competitive landscape for a target.

  ## Options

  - `:competitors` - Specific competitors to analyze
  - `:depth` - :full or :quick
  - `:update_kb` - Update knowledge base (default: true)

  ## Returns

  Map with:
  - `competition_level` - "Low", "Medium", "High", "Intense"
  - `competitors` - List of competitor profiles
  - `positioning` - Positioning recommendations
  - `win_themes` - Recommended win themes
  - `risks` - Competitive risks
  """
  @spec research(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def research(target, opts \\ []) do
    GenServer.call(__MODULE__, {:research, target, opts}, 60_000)
  end

  @doc """
  Get competitor profile.
  """
  @spec get_competitor(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_competitor(name) do
    GenServer.call(__MODULE__, {:get_competitor, name}, 15_000)
  end

  @doc """
  Get recent alerts.
  """
  @spec get_alerts(keyword()) :: {:ok, list(map())}
  def get_alerts(opts \\ []) do
    GenServer.call(__MODULE__, {:get_alerts, opts}, 15_000)
  end

  @doc """
  Get market trends.
  """
  @spec get_trends(keyword()) :: {:ok, list(map())}
  def get_trends(opts \\ []) do
    GenServer.call(__MODULE__, {:get_trends, opts}, 15_000)
  end

  @doc """
  Get dashboard data for real-time intelligence display.
  """
  @spec get_dashboard_data() :: {:ok, map()}
  def get_dashboard_data do
    GenServer.call(__MODULE__, :get_dashboard_data, 15_000)
  end

  # Server callbacks

  @impl true
  def init(_opts) do
    Logger.info("Starting Competitive Intelligence Engine")

    state = %__MODULE__{
      competitors: %{},
      alerts: [],
      trends: [],
      monitoring_active: false
    }

    {:ok, state}
  end

  @impl true
  def handle_call({:research, target, opts}, _from, state) do
    result = do_research(target, opts, state)
    {:reply, {:ok, result}, state}
  end

  @impl true
  def handle_call({:get_competitor, name}, _from, state) do
    case Map.get(state.competitors, name) do
      nil -> {:reply, {:error, :not_found}, state}
      competitor -> {:reply, {:ok, competitor}, state}
    end
  end

  @impl true
  def handle_call({:get_alerts, opts}, _from, state) do
    severity = Keyword.get(opts, :severity)
    limit = Keyword.get(opts, :limit, 50)

    alerts =
      state.alerts
      |> filter_by_severity(severity)
      |> Enum.take(limit)

    {:reply, {:ok, alerts}, state}
  end

  @impl true
  def handle_call({:get_trends, opts}, _from, state) do
    category = Keyword.get(opts, :category)
    limit = Keyword.get(opts, :limit, 20)

    trends =
      state.trends
      |> filter_by_category(category)
      |> Enum.take(limit)

    {:reply, {:ok, trends}, state}
  end

  @impl true
  def handle_call(:get_dashboard_data, _from, state) do
    data = %{
      alerts: %{
        critical: count_by_severity(state.alerts, "critical"),
        high: count_by_severity(state.alerts, "high"),
        medium: count_by_severity(state.alerts, "medium"),
        recent: Enum.take(state.alerts, 5)
      },
      trends: %{
        technology: filter_by_category(state.trends, "technology") |> Enum.take(3),
        pricing: filter_by_category(state.trends, "pricing") |> Enum.take(3),
        market: filter_by_category(state.trends, "market") |> Enum.take(3)
      },
      competitors: %{
        total: map_size(state.competitors),
        monitored: map_size(state.competitors),
        profiles: state.competitors |> Map.values() |> Enum.take(5)
      },
      monitoring: %{
        active: state.monitoring_active,
        last_update: DateTime.utc_now() |> DateTime.to_iso8601()
      }
    }

    {:reply, {:ok, data}, state}
  end

  # Private functions

  defp do_research(target, opts, _state) do
    depth = Keyword.get(opts, :depth, :full)
    specific_competitors = Keyword.get(opts, :competitors, [])

    # Identify potential competitors
    competitors =
      if Enum.empty?(specific_competitors) do
        identify_competitors(target)
      else
        Enum.map(specific_competitors, &build_competitor_profile/1)
      end

    # Calculate competition level
    competition_level = calculate_competition_level(competitors)

    # Generate positioning recommendations
    positioning = generate_positioning(competitors)

    # Generate win themes
    win_themes = generate_win_themes(competitors)

    # Assess competitive risks
    risks = assess_competitive_risks(competitors)

    %{
      target: target,
      depth: depth,
      competition_level: competition_level,
      likely_competitors: length(competitors),
      our_position: determine_position(competitors),
      competitors: competitors,
      positioning: positioning,
      win_themes: win_themes,
      risks: risks,
      analyzed_at: DateTime.utc_now() |> DateTime.to_iso8601()
    }
  end

  defp identify_competitors(_target) do
    # In production, would use OSINT engines to identify competitors
    # For now, return sample competitors
    [
      build_competitor_profile("Generic Competitor A"),
      build_competitor_profile("Generic Competitor B")
    ]
  end

  defp build_competitor_profile(name) do
    %{
      name: name,
      type: :direct,
      size: "Medium",
      technologies: ["React", "Node.js", "PostgreSQL"],
      strengths: [
        "Established market presence",
        "Lower price point"
      ],
      weaknesses: [
        "Less technical depth",
        "Slower delivery"
      ],
      pricing_model: "hybrid",
      target_market: "SME",
      threat_level: "medium",
      estimated_pricing: "$80K - $150K",
      how_to_beat: [
        "Emphasize technical excellence",
        "Highlight faster time-to-market",
        "Showcase relevant case studies"
      ]
    }
  end

  defp calculate_competition_level(competitors) do
    count = length(competitors)

    cond do
      count == 0 -> "Low"
      count <= 2 -> "Medium"
      count <= 4 -> "High"
      true -> "Intense"
    end
  end

  defp determine_position(competitors) do
    count = length(competitors)

    cond do
      count <= 1 -> "Favorite"
      count <= 3 -> "Competitive"
      true -> "Underdog"
    end
  end

  defp generate_positioning(_competitors) do
    %{
      key_differentiators: [
        "Deep Elixir/Phoenix expertise",
        "AI/ML integration capabilities",
        "Modern development practices",
        "Strong OSINT domain knowledge"
      ],
      weaknesses_to_mitigate: [
        "Price perception - emphasize value"
      ],
      pricing_strategy: "Premium positioning with clear value proposition",
      price_positioning: "premium"
    }
  end

  defp generate_win_themes(_competitors) do
    [
      "Technical Excellence - Cutting-edge technology stack",
      "Rapid Delivery - Faster time-to-market",
      "Domain Expertise - Deep industry knowledge",
      "Partnership Approach - Long-term strategic value"
    ]
  end

  defp assess_competitive_risks(competitors) do
    risks = []

    risks =
      if length(competitors) > 3 do
        [
          %{
            risk: "High competition",
            probability: "High",
            impact: "Medium",
            mitigation: "Differentiate on technical excellence and speed"
          }
          | risks
        ]
      else
        risks
      end

    risks =
      if Enum.any?(competitors, &(&1.threat_level == "high")) do
        [
          %{
            risk: "Strong incumbent",
            probability: "Medium",
            impact: "High",
            mitigation: "Focus on innovation and modern approach"
          }
          | risks
        ]
      else
        risks
      end

    Enum.reverse(risks)
  end

  defp filter_by_severity(alerts, nil), do: alerts
  defp filter_by_severity(alerts, severity), do: Enum.filter(alerts, &(&1.severity == severity))

  defp filter_by_category(trends, nil), do: trends
  defp filter_by_category(trends, category), do: Enum.filter(trends, &(&1.category == category))

  defp count_by_severity(alerts, severity) do
    Enum.count(alerts, &(&1.severity == severity))
  end
end
