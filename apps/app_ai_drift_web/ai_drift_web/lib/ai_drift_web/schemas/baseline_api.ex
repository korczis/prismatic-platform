defmodule AppAiDriftWeb.Schemas.BaselineApi do
  @moduledoc """
  OpenAPI schemas for baseline management
  """

  alias OpenApiSpex.Schema

  defmodule Baseline do
    @moduledoc "Baseline schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Baseline",
      description: "Statistical baseline for drift detection",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid},
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        baseline_type: %Schema{
          type: :string,
          enum: [:initial, :rolling, :seasonal],
          description: "Baseline calculation type"
        },
        statistics: %Schema{
          type: :object,
          properties: %{
            mean: %Schema{type: :number, format: :float},
            std: %Schema{type: :number, format: :float},
            min: %Schema{type: :number, format: :float},
            max: %Schema{type: :number, format: :float},
            percentiles: %Schema{type: :object, additionalProperties: true}
          }
        },
        event_count: %Schema{type: :integer},
        start_date: %Schema{type: :string, format: :"date-time"},
        end_date: %Schema{type: :string, format: :"date-time"},
        created_at: %Schema{type: :string, format: :"date-time"}
      },
      required: [:id, :system_id, :tenant_id, :baseline_type, :statistics],
      example: %{
        id: "b1ffcd88-8d1a-5fg9-cc7e-7cc0ce491b22",
        system_id: "model-v2",
        tenant_id: "tenant-123",
        baseline_type: "initial",
        statistics: %{
          mean: 0.75,
          std: 0.12,
          min: 0.45,
          max: 0.95,
          percentiles: %{"50" => 0.75, "95" => 0.92}
        },
        event_count: 5000,
        start_date: "2026-01-01T00:00:00Z",
        end_date: "2026-01-30T23:59:59Z",
        created_at: "2026-01-30T12:00:00Z"
      }
    })
  end

  defmodule BaselineRequest do
    @moduledoc "Baseline creation request"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "BaselineRequest",
      description: "Request to create new baseline",
      type: :object,
      properties: %{
        system_id: %Schema{type: :string},
        tenant_id: %Schema{type: :string},
        baseline_type: %Schema{
          type: :string,
          enum: [:initial, :rolling, :seasonal]
        },
        start_date: %Schema{type: :string, format: :"date-time"},
        end_date: %Schema{type: :string, format: :"date-time"}
      },
      required: [:system_id, :tenant_id, :baseline_type],
      example: %{
        system_id: "model-v2",
        tenant_id: "tenant-123",
        baseline_type: "initial",
        start_date: "2026-01-01T00:00:00Z",
        end_date: "2026-01-30T23:59:59Z"
      }
    })
  end

  defmodule BaselineResponse do
    @moduledoc "Baseline creation response"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "BaselineResponse",
      description: "Response after baseline creation",
      type: :object,
      properties: %{
        baseline: Baseline,
        message: %Schema{type: :string}
      },
      required: [:baseline],
      example: %{
        baseline: %{
          id: "b1ffcd88-8d1a-5fg9-cc7e-7cc0ce491b22",
          system_id: "model-v2",
          tenant_id: "tenant-123",
          baseline_type: "initial",
          statistics: %{mean: 0.75, std: 0.12}
        },
        message: "Baseline created successfully"
      }
    })
  end
end
