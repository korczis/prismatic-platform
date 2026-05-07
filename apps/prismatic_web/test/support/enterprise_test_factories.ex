# credo:disable-for-this-file Credo.Check.Warning.RandInProduction
# credo:disable-for-this-file Credo.Check.Warning.EnumRandomInProduction
# Why: Enterprise test factories — synthetic data for enterprise tests.
defmodule PrismaticWeb.EnterpriseTestFactories do
  @moduledoc """
  Factory functions for generating consistent test data across enterprise tests.

  Provides realistic, varied test data that maintains consistency across different
  test scenarios while allowing for specific customizations.
  """

  @doc """
  Generates enterprise overview data with realistic financial metrics.
  """
  def enterprise_overview_factory(attrs \\ %{}) do
    base_data = %{
      total_revenue: "$12.4M",
      profit_margin: 18.7,
      growth_rate: 15.3,
      market_share: 8.9,
      risk_score: 23,
      efficiency_rating: 87.4,
      dependencies_mapped: 156,
      integration_status: "Active"
    }

    Map.merge(base_data, attrs)
  end

  @doc """
  Generates financial intelligence data with detailed metrics.
  """
  def financial_intelligence_factory(attrs \\ %{}) do
    base_data = %{
      revenue_streams: [
        %{source: "Core Products", amount: "$8.2M", percentage: 66},
        %{source: "Services", amount: "$3.1M", percentage: 25},
        %{source: "Partnerships", amount: "$1.1M", percentage: 9}
      ],
      cost_structure: %{
        operational: "$6.8M",
        marketing: "$1.9M",
        rd: "$1.4M",
        administrative: "$1.1M"
      },
      cash_flow: %{
        operating: "$2.8M",
        investing: "-$0.8M",
        financing: "$0.4M",
        net: "$2.4M"
      },
      financial_ratios: %{
        current_ratio: 2.3,
        debt_to_equity: 0.45,
        return_on_assets: 12.7,
        return_on_equity: 18.9
      }
    }

    deep_merge(base_data, attrs)
  end

  @doc """
  Generates revenue analytics data with trends and forecasts.
  """
  def revenue_analytics_factory(attrs \\ %{}) do
    base_data = %{
      monthly_trends: generate_monthly_revenue_data(),
      forecasts: %{
        next_quarter: "$3.2M",
        next_year: "$14.8M",
        confidence: 85
      },
      segments: [
        %{segment: "Enterprise", revenue: "$7.4M", growth: 12.8},
        %{segment: "SMB", revenue: "$3.8M", growth: 18.4},
        %{segment: "Consumer", revenue: "$1.2M", growth: 24.1}
      ],
      seasonal_patterns: %{
        q1_multiplier: 0.9,
        q2_multiplier: 1.1,
        q3_multiplier: 0.8,
        q4_multiplier: 1.2
      }
    }

    deep_merge(base_data, attrs)
  end

  @doc """
  Generates risk assessment data with detailed categories.
  """
  def risk_assessment_factory(attrs \\ %{}) do
    base_data = %{
      overall_score: 23,
      risk_categories: [
        %{category: "Financial", score: 18, level: "Low"},
        %{category: "Operational", score: 25, level: "Medium"},
        %{category: "Market", score: 20, level: "Low"},
        %{category: "Regulatory", score: 15, level: "Low"},
        %{category: "Technology", score: 30, level: "Medium"}
      ],
      key_risks: [
        "Supply chain disruption",
        "Market competition increase",
        "Regulatory changes",
        "Technology obsolescence"
      ],
      mitigation_strategies: [
        "Diversify supplier base",
        "Invest in innovation",
        "Maintain compliance monitoring",
        "Technology roadmap planning"
      ]
    }

    deep_merge(base_data, attrs)
  end

  @doc """
  Generates market intelligence data with competitive analysis.
  """
  def market_intelligence_factory(attrs \\ %{}) do
    base_data = %{
      market_size: "$1.8B",
      growth_rate: 12.4,
      competitive_position: "Strong",
      market_share: 8.9,
      competitors: [
        %{name: "CompetitorA", share: 15.2, threat_level: "High"},
        %{name: "CompetitorB", share: 12.8, threat_level: "Medium"},
        %{name: "CompetitorC", share: 9.4, threat_level: "Medium"}
      ],
      opportunities: [
        "Emerging market expansion",
        "Product line extension",
        "Strategic partnerships",
        "Technology integration"
      ],
      threats: [
        "New market entrants",
        "Price competition",
        "Economic downturn",
        "Regulatory restrictions"
      ]
    }

    deep_merge(base_data, attrs)
  end

  @doc """
  Generates dependencies mapping data with system relationships.
  """
  def dependencies_mapping_factory(attrs \\ %{}) do
    base_data = %{
      total_mapped: 156,
      critical_dependencies: 23,
      systems: [
        %{name: "ERP System", criticality: "High", status: "Operational"},
        %{name: "CRM Platform", criticality: "High", status: "Operational"},
        %{name: "Payment Gateway", criticality: "High", status: "Operational"},
        %{name: "Analytics Platform", criticality: "Medium", status: "Operational"}
      ],
      vendors: [
        %{name: "Primary Cloud Provider", dependency: "Infrastructure", risk: "Medium"},
        %{name: "Software Vendor A", dependency: "Core System", risk: "Low"},
        %{name: "Payment Processor", dependency: "Revenue", risk: "Low"}
      ],
      business_processes: [
        %{process: "Order Management", dependencies: 8, automation: 75},
        %{process: "Customer Support", dependencies: 6, automation: 60},
        %{process: "Financial Reporting", dependencies: 12, automation: 90}
      ]
    }

    deep_merge(base_data, attrs)
  end

  @doc """
  Generates chart data in the format expected by Chart.js.
  """
  def chart_data_factory(chart_type, attrs \\ %{}) do
    base_data =
      case chart_type do
        :revenue_trends ->
          %{
            labels: ["Jan", "Feb", "Mar", "Apr", "May", "Jun"],
            datasets: [
              %{
                label: "Monthly Revenue",
                data: [120_000, 150_000, 180_000, 200_000, 240_000, 280_000],
                borderColor: "rgb(59, 130, 246)",
                backgroundColor: "rgba(59, 130, 246, 0.1)",
                tension: 0.4
              }
            ]
          }

        :risk_matrix ->
          %{
            labels: ["Financial", "Operational", "Market", "Regulatory", "Technology"],
            datasets: [
              %{
                label: "Risk Scores",
                data: [18, 25, 20, 15, 30],
                backgroundColor: "rgba(239, 68, 68, 0.2)",
                borderColor: "rgb(239, 68, 68)",
                borderWidth: 2
              }
            ]
          }

        :market_share ->
          %{
            labels: ["Our Company", "Competitor A", "Competitor B", "Competitor C", "Others"],
            datasets: [
              %{
                label: "Market Share (%)",
                data: [8.9, 15.2, 12.8, 9.4, 53.7],
                backgroundColor: [
                  "#3b82f6",
                  "#ef4444",
                  "#f59e0b",
                  "#10b981",
                  "#6b7280"
                ]
              }
            ]
          }

        :dependencies_network ->
          %{
            nodes: [
              %{id: "ERP", label: "ERP System", criticality: "high"},
              %{id: "CRM", label: "CRM Platform", criticality: "high"},
              %{id: "PAYMENT", label: "Payment Gateway", criticality: "high"},
              %{id: "ANALYTICS", label: "Analytics", criticality: "medium"}
            ],
            edges: [
              %{from: "ERP", to: "CRM", strength: "strong"},
              %{from: "CRM", to: "PAYMENT", strength: "medium"},
              %{from: "ANALYTICS", to: "ERP", strength: "weak"}
            ]
          }

        _ ->
          %{
            labels: ["Data 1", "Data 2", "Data 3"],
            datasets: [
              %{
                label: "Sample Data",
                data: [10, 20, 30],
                backgroundColor: ["#3b82f6", "#ef4444", "#f59e0b"]
              }
            ]
          }
      end

    deep_merge(base_data, attrs)
  end

  @doc """
  Generates operation progress data for testing async operations.
  """
  def operation_progress_factory(phase \\ :starting) do
    case phase do
      :starting ->
        %{
          progress: 0,
          phase: "Initializing",
          status: :active,
          current_step: "Loading modules"
        }

      :in_progress ->
        %{
          progress: 45,
          phase: "Analysis in Progress",
          status: :active,
          current_step: "Processing data"
        }

      :completing ->
        %{
          progress: 90,
          phase: "Finalizing Results",
          status: :active,
          current_step: "Generating reports"
        }

      :completed ->
        %{
          progress: 100,
          phase: "Completed",
          status: :completed,
          current_step: "Ready for review"
        }
    end
  end

  @doc """
  Generates system metrics for performance testing.
  """
  def system_metrics_factory(attrs \\ %{}) do
    base_data = %{
      cpu_usage: :rand.uniform(80) + 10,
      memory_usage: :rand.uniform(70) + 15,
      disk_usage: :rand.uniform(60) + 20,
      network_io: :rand.uniform(1000),
      active_connections: :rand.uniform(500) + 50,
      requests_per_second: :rand.uniform(1000) + 100,
      average_response_time: :rand.uniform(100) + 10,
      error_rate: :rand.uniform(5) / 10
    }

    Map.merge(base_data, attrs)
  end

  # Private helper functions

  defp generate_monthly_revenue_data do
    base_revenue = 1_000_000

    Enum.map(1..12, fn month ->
      seasonal_factor =
        case month do
          # Holiday season
          month when month in [11, 12] -> 1.2
          # Post-holiday
          month when month in [1, 2] -> 0.9
          # Summer
          month when month in [6, 7, 8] -> 1.1
          _ -> 1.0
        end

      revenue = trunc(base_revenue * seasonal_factor * (1 + :rand.uniform() * 0.2 - 0.1))
      %{month: month, revenue: revenue}
    end)
  end

  defp deep_merge(map1, map2) when is_map(map1) and is_map(map2) do
    Map.merge(map1, map2, fn
      _key, v1, v2 when is_map(v1) and is_map(v2) -> deep_merge(v1, v2)
      _key, _v1, v2 -> v2
    end)
  end

  defp deep_merge(_v1, v2), do: v2
end
