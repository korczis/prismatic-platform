defmodule PrismaticWeb.Schemas.MirrorSchemas do
  @moduledoc """
  OpenAPI schema definitions for Mirror diagnostic endpoints.
  """

  alias OpenApiSpex.Schema

  defmodule MirrorResponse do
    @moduledoc "Mirror echo response schema"
    require OpenApiSpex

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "MirrorResponse",
      description: "Complete mirror of HTTP request with chaos engineering metadata",
      type: :object,
      properties: %{
        method: %Schema{type: :string, description: "HTTP method", example: "POST"},
        path: %Schema{type: :string, description: "Request path", example: "/api/mirror/echo"},
        query_string: %Schema{
          type: :string,
          description: "Raw query string",
          example: "chaos_delay_ms=500"
        },
        query_params: %Schema{
          type: :object,
          description: "Parsed query parameters (PII redacted)",
          additionalProperties: true,
          example: %{"test_param" => "value"}
        },
        headers: %Schema{
          type: :object,
          description: "Request headers (PII redacted: Authorization, Cookie)",
          additionalProperties: %Schema{type: :string},
          example: %{
            "content-type" => "application/json",
            "authorization" => "[REDACTED]"
          }
        },
        body: %Schema{
          oneOf: [
            %Schema{type: :object, additionalProperties: true},
            %Schema{type: :string}
          ],
          description: "Request body (parsed JSON or raw string)",
          example: %{"test" => "data"}
        },
        body_length: %Schema{
          type: :integer,
          description: "Request body size in bytes",
          example: 42
        },
        remote_ip: %Schema{
          type: :string,
          description: "Client IP address",
          example: "127.0.0.1"
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time",
          description: "Request timestamp (UTC)",
          example: "2025-10-11T14:30:00Z"
        },
        processing_time_ms: %Schema{
          type: :integer,
          description: "Processing time in milliseconds (includes chaos delay)",
          example: 523
        },
        chaos_config: %Schema{
          type: :object,
          description: "Chaos engineering configuration applied",
          properties: %{
            delay_ms: %Schema{type: :integer, description: "Base delay in ms", example: 500},
            jitter_ms: %Schema{type: :integer, description: "Jitter range in ms", example: 200},
            drop_rate: %Schema{
              type: :number,
              description: "Drop probability (0.0-1.0)",
              example: 0.1
            },
            status_override: %Schema{
              type: :integer,
              nullable: true,
              description: "HTTP status code override",
              example: 503
            }
          }
        },
        chaos_applied: %Schema{
          type: :object,
          description: "Actual chaos effects applied to this request",
          properties: %{
            delay_applied: %Schema{
              type: :boolean,
              description: "Whether delay/jitter was applied",
              example: true
            },
            drop_risk: %Schema{
              type: :number,
              description: "Drop probability for this request",
              example: 0.1
            },
            status_override: %Schema{
              type: :integer,
              nullable: true,
              description: "Status code override applied",
              example: 503
            }
          }
        }
      },
      required: [
        :method,
        :path,
        :headers,
        :body,
        :remote_ip,
        :timestamp,
        :processing_time_ms,
        :chaos_config,
        :chaos_applied
      ],
      example: %{
        "method" => "POST",
        "path" => "/api/mirror/echo",
        "query_string" => "chaos_delay_ms=500&chaos_jitter_ms=200",
        "query_params" => %{"test" => "value"},
        "headers" => %{
          "content-type" => "application/json",
          "authorization" => "[REDACTED]",
          "user-agent" => "curl/7.68.0"
        },
        "body" => %{"test" => "data", "nested" => %{"key" => "value"}},
        "body_length" => 42,
        "remote_ip" => "127.0.0.1",
        "timestamp" => "2025-10-11T14:30:00Z",
        "processing_time_ms" => 523,
        "chaos_config" => %{
          "delay_ms" => 500,
          "jitter_ms" => 200,
          "drop_rate" => 0.0,
          "status_override" => nil
        },
        "chaos_applied" => %{
          "delay_applied" => true,
          "drop_risk" => 0.0,
          "status_override" => nil
        }
      }
    })
  end

  defmodule MirrorError do
    @moduledoc "Mirror error response schema (e.g., chaos drop)"
    require OpenApiSpex

    @spec schema() :: OpenApiSpex.Schema.t()
    OpenApiSpex.schema(%{
      title: "MirrorError",
      description: "Error response from mirror endpoint (e.g., chaos engineering drop)",
      type: :object,
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error message",
          example: "Request dropped by chaos engineering"
        },
        chaos_config: %Schema{
          type: :object,
          description: "Chaos configuration that triggered the error",
          properties: %{
            delay_ms: %Schema{type: :integer},
            jitter_ms: %Schema{type: :integer},
            drop_rate: %Schema{type: :number},
            status_override: %Schema{type: :integer, nullable: true}
          }
        },
        timestamp: %Schema{
          type: :string,
          format: :"date-time",
          description: "Error timestamp (UTC)"
        }
      },
      required: [:error, :chaos_config, :timestamp],
      example: %{
        "error" => "Request dropped by chaos engineering",
        "chaos_config" => %{
          "delay_ms" => 0,
          "jitter_ms" => 0,
          "drop_rate" => 0.5,
          "status_override" => nil
        },
        "timestamp" => "2025-10-11T14:30:00Z"
      }
    })
  end
end
