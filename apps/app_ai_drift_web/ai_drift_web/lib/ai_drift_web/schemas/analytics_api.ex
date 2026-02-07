defmodule AppAiDriftWeb.Schemas.AnalyticsApi do
  @moduledoc """
  OpenAPI schemas for analytics and trending
  """

  alias OpenApiSpex.Schema

  defmodule TrendData do
    @moduledoc "Trend data schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "TrendData",
      description: "Time-series trend data",
      type: :object,
      properties: %{
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        metric: %Schema{
          type: :string,
          enum: [:confidence, :prediction, :drift_magnitude, :event_rate],
          description: "Metric being tracked"
        },
        data_points: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              timestamp: %Schema{type: :string, format: :"date-time"},
              value: %Schema{type: :number, format: :float},
              count: %Schema{type: :integer}
            }
          },
          description: "Time-series data points"
        },
        trend: %Schema{
          type: :string,
          enum: [:increasing, :decreasing, :stable, :volatile],
          description: "Overall trend direction"
        },
        statistics: %Schema{
          type: :object,
          properties: %{
            mean: %Schema{type: :number, format: :float},
            std: %Schema{type: :number, format: :float},
            slope: %Schema{type: :number, format: :float}
          }
        }
      },
      required: [:system_id, :tenant_id, :metric, :data_points],
      example: %{
        system_id: "model-v2",
        tenant_id: "tenant-123",
        metric: "confidence",
        data_points: [
          %{timestamp: "2026-01-30T00:00:00Z", value: 0.92, count: 1250},
          %{timestamp: "2026-01-30T01:00:00Z", value: 0.89, count: 1180},
          %{timestamp: "2026-01-30T02:00:00Z", value: 0.87, count: 1320}
        ],
        trend: "decreasing",
        statistics: %{mean: 0.89, std: 0.02, slope: -0.025}
      }
    })
  end

  defmodule DistributionData do
    @moduledoc "Distribution data schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DistributionData",
      description: "Statistical distribution data",
      type: :object,
      properties: %{
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        metric: %Schema{type: :string},
        histogram: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              bin_start: %Schema{type: :number, format: :float},
              bin_end: %Schema{type: :number, format: :float},
              count: %Schema{type: :integer},
              frequency: %Schema{type: :number, format: :float}
            }
          }
        },
        percentiles: %Schema{
          type: :object,
          additionalProperties: %Schema{type: :number, format: :float}
        },
        statistics: %Schema{
          type: :object,
          properties: %{
            mean: %Schema{type: :number, format: :float},
            median: %Schema{type: :number, format: :float},
            std: %Schema{type: :number, format: :float},
            skewness: %Schema{type: :number, format: :float},
            kurtosis: %Schema{type: :number, format: :float}
          }
        }
      },
      required: [:system_id, :tenant_id, :metric, :histogram],
      example: %{
        system_id: "model-v2",
        tenant_id: "tenant-123",
        metric: "confidence",
        histogram: [
          %{bin_start: 0.0, bin_end: 0.1, count: 12, frequency: 0.01},
          %{bin_start: 0.1, bin_end: 0.2, count: 45, frequency: 0.04},
          %{bin_start: 0.8, bin_end: 0.9, count: 350, frequency: 0.35}
        ],
        percentiles: %{"50" => 0.85, "95" => 0.95, "99" => 0.98},
        statistics: %{
          mean: 0.82,
          median: 0.85,
          std: 0.12,
          skewness: -0.5,
          kurtosis: 2.8
        }
      }
    })
  end
end
