defmodule AppAiDriftWeb.Schemas.EventApi do
  @moduledoc """
  OpenAPI schemas for AI Drift event ingestion and management
  """

  alias OpenApiSpex.Schema
  alias AppAiDriftWeb.Schemas.Common

  defmodule Event do
    @moduledoc "Event schema"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "Event",
      description: "AI decision event",
      type: :object,
      properties: %{
        id: %Schema{type: :string, format: :uuid, description: "Event UUID"},
        event_type: %Schema{
          type: :string,
          enum: [:inference, :decision, :feedback, :baseline, :drift],
          description: "Event type category"
        },
        system_id: %Schema{type: :string, description: "Source system identifier"},
        tenant_id: %Schema{type: :string, description: "Tenant identifier for isolation"},
        timestamp: %Schema{type: :string, format: :"date-time", description: "Event timestamp"},
        confidence: %Schema{
          type: :number,
          format: :float,
          minimum: 0.0,
          maximum: 1.0,
          description: "Model confidence score (0.0-1.0)"
        },
        payload: %Schema{
          type: :object,
          description: "Event-specific data",
          additionalProperties: true
        },
        features: %Schema{
          type: :object,
          description: "Extracted statistical features",
          additionalProperties: true
        },
        inserted_at: %Schema{
          type: :string,
          format: :"date-time",
          description: "Database insertion time"
        }
      },
      required: [:id, :event_type, :system_id, :tenant_id, :timestamp, :payload],
      example: %{
        id: "a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11",
        event_type: "inference",
        system_id: "model-v2-prod",
        tenant_id: "tenant-123",
        timestamp: "2026-01-30T12:00:00Z",
        confidence: 0.92,
        payload: %{
          prediction: 0.85,
          input_hash: "abc123def456",
          model_version: "2.1.0"
        },
        features: %{
          mean: 0.75,
          std: 0.12,
          entropy: 0.65
        },
        inserted_at: "2026-01-30T12:00:01Z"
      }
    })
  end

  defmodule EventRequest do
    @moduledoc "Event submission request"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "EventRequest",
      description: "Request to submit new event(s)",
      type: :object,
      properties: %{
        events: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              event_type: %Schema{
                type: :string,
                enum: [:inference, :decision, :feedback, :baseline, :drift]
              },
              system_id: %Schema{type: :string},
              tenant_id: %Schema{type: :string},
              timestamp: %Schema{type: :string, format: :"date-time"},
              confidence: %Schema{type: :number, format: :float, minimum: 0.0, maximum: 1.0},
              payload: %Schema{type: :object, additionalProperties: true}
            },
            required: [:event_type, :system_id, :tenant_id, :timestamp, :payload]
          },
          description: "Array of events to ingest"
        }
      },
      required: [:events],
      example: %{
        events: [
          %{
            event_type: "inference",
            system_id: "model-v2",
            tenant_id: "tenant-123",
            timestamp: "2026-01-30T12:00:00Z",
            confidence: 0.92,
            payload: %{prediction: 0.85, input_hash: "abc123"}
          }
        ]
      }
    })
  end

  defmodule EventResponse do
    @moduledoc "Event submission response"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "EventResponse",
      description: "Response after event submission",
      type: :object,
      properties: %{
        success: %Schema{type: :boolean, description: "Whether submission succeeded"},
        processed: %Schema{type: :integer, description: "Number of events processed"},
        failed: %Schema{type: :integer, description: "Number of events that failed"},
        event_ids: %Schema{
          type: :array,
          items: %Schema{type: :string, format: :uuid},
          description: "IDs of successfully processed events"
        },
        errors: %Schema{
          type: :array,
          items: %Schema{type: :string},
          description: "Error messages for failed events"
        }
      },
      required: [:success, :processed, :failed, :event_ids],
      example: %{
        success: true,
        processed: 10,
        failed: 0,
        event_ids: [
          "a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11",
          "b1ffcd88-8d1a-5fg9-cc7e-7cc0ce491b22"
        ],
        errors: []
      }
    })
  end

  defmodule EventList do
    @moduledoc "Paginated event list"
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "EventList",
      description: "Paginated list of events",
      type: :object,
      properties: %{
        events: %Schema{
          type: :array,
          items: Event,
          description: "Array of events"
        },
        meta: Common.PaginationMeta
      },
      required: [:events, :meta],
      example: %{
        events: [
          %{
            id: "a0eebc99-9c0b-4ef8-bb6d-6bb9bd380a11",
            event_type: "inference",
            system_id: "model-v2",
            tenant_id: "tenant-123",
            timestamp: "2026-01-30T12:00:00Z",
            confidence: 0.92,
            payload: %{prediction: 0.85}
          }
        ],
        meta: %{
          total: 1250,
          page: 1,
          per_page: 50,
          total_pages: 25
        }
      }
    })
  end
end
