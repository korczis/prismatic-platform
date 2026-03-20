# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Schemas.DiscoveryApi do
  @moduledoc """
  OpenAPI schemas for STRICT Discovery API.

  Reflects atomic all-or-nothing persistence model.
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule DiscoveryRequest do
    @moduledoc "Request to perform atomic discovery"

    OpenApiSpex.schema(%{
      title: "DiscoveryRequest",
      description: """
      Request for STRICT atomic discovery.
      Either ALL analysis succeeds and is persisted, or NOTHING is saved.
      """,
      type: :object,
      properties: %{
        domain: %Schema{
          type: :string,
          description: "Domain to discover",
          pattern: "^[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?(\\.[a-zA-Z0-9][a-zA-Z0-9-]{0,61}[a-zA-Z0-9]?)*$"
        },
        depth: %Schema{
          type: :string,
          description: "Discovery depth",
          enum: ["shallow", "standard", "deep"],
          default: "standard"
        }
      },
      required: [:domain],
      example: %{
        "domain" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "depth" => "standard"
      }
    })
  end

  defmodule DiscoveryAsset do
    @moduledoc "Discovered asset information"

    OpenApiSpex.schema(%{
      title: "DiscoveryAsset",
      description: "Asset discovered during analysis",
      type: :object,
      properties: %{
        type: %Schema{
          type: :string,
          description: "Asset type",
          enum: ["dns", "tls", "http"]
        },
        confidence: %Schema{
          type: :number,
          description: "Confidence score",
          minimum: 0.0,
          maximum: 1.0
        },
        data: %Schema{
          type: :object,
          description: "Asset-specific data",
          additionalProperties: true
        }
      },
      required: [:type, :confidence, :data],
      example: %{
        "type" => "dns",
        "confidence" => 1.0,
        "data" => %{
          "a_records" => ["93.184.216.34"],
          "mx_records" => ["mail.example.com"]
        }
      }
    })
  end

  defmodule DiscoveryResponse do
    @moduledoc "Response for completed atomic discovery"

    OpenApiSpex.schema(%{
      title: "DiscoveryResponse",
      description: """
      Completed discovery result.
      Only returned with 201 when ALL analysis succeeds and is persisted atomically.
      """,
      type: :object,
      properties: %{
        discovery_id: %Schema{
          type: :string,
          description: "Unique discovery identifier",
          pattern: "^disc_[a-f0-9]{16}$"
        },
        domain: %Schema{
          type: :string,
          description: "Discovered domain"
        },
        status: %Schema{
          type: :string,
          description: "Discovery status (always 'completed' for successful discoveries)",
          enum: ["completed"]
        },
        assets_discovered: %Schema{
          type: :integer,
          description: "Number of assets discovered",
          minimum: 3
        },
        assets: %Schema{
          type: :array,
          description: "Discovered assets (minimum 3: DNS, TLS, HTTP)",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/DiscoveryAsset"},
          minItems: 3
        },
        dns_analysis: %Schema{
          type: :object,
          description: "DNS analysis results",
          additionalProperties: true
        },
        tls_analysis: %Schema{
          type: :object,
          description: "TLS analysis results",
          additionalProperties: true
        },
        http_analysis: %Schema{
          type: :object,
          description: "HTTP analysis results",
          additionalProperties: true
        },
        started_at: %Schema{
          type: :string,
          format: :datetime,
          description: "Discovery start time"
        },
        completed_at: %Schema{
          type: :string,
          format: :datetime,
          description: "Discovery completion time"
        }
      },
      required: [
        :discovery_id,
        :domain,
        :status,
        :assets_discovered,
        :assets,
        :dns_analysis,
        :tls_analysis,
        :http_analysis,
        :started_at,
        :completed_at
      ],
      example: %{
        "discovery_id" => "disc_a1b2c3d4e5f67890",
        "domain" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "status" => "completed",
        "assets_discovered" => 3,
        "assets" => [
          %{
            "type" => "dns",
            "confidence" => 1.0,
            "data" => %{"a_records" => ["93.184.216.34"]}
          },
          %{
            "type" => "tls",
            "confidence" => 0.95,
            "data" => %{"protocol_version" => "TLSv1.3"}
          },
          %{
            "type" => "http",
            "confidence" => 0.9,
            "data" => %{"status_code" => 200, "server" => "nginx"}
          }
        ],
        "dns_analysis" => %{
          "a_records" => ["93.184.216.34"],
          "mx_records" => ["mail.example.com"]
        },
        "tls_analysis" => %{
          "protocol_version" => "TLSv1.3",
          "cipher_suite" => "TLS_AES_128_GCM_SHA256"
        },
        "http_analysis" => %{
          "status_code" => 200,
          "server" => "nginx/1.21.0"
        },
        "started_at" => "2026-02-02T10:30:00Z",
        "completed_at" => "2026-02-02T10:30:45Z"
      }
    })
  end

  defmodule DiscoveryErrorResponse do
    @moduledoc "Error response for failed discovery"

    OpenApiSpex.schema(%{
      title: "DiscoveryErrorResponse",
      description: """
      Error response when discovery fails.
      424: Network analysis failed (DNS/TLS/HTTP) - NOTHING persisted.
      503: Database unavailable - NOTHING persisted.
      """,
      type: :object,
      properties: %{
        error: %Schema{
          type: :string,
          description: "Error code",
          enum: ["failed_dependency", "service_unavailable", "invalid_domain", "not_found"]
        },
        message: %Schema{
          type: :string,
          description: "Human-readable error message"
        },
        domain: %Schema{
          type: :string,
          description: "Domain that failed discovery",
          nullable: true
        },
        discovery_id: %Schema{
          type: :string,
          description: "Discovery ID (for retrieval errors)",
          nullable: true
        }
      },
      required: [:error, :message],
      example: %{
        "error" => "failed_dependency",
        "message" => "Network analysis failed. No data was persisted.",
        "domain" => "unreachable.example.com"
      }
    })
  end

  defmodule DiscoveryList do
    @moduledoc "List of completed discoveries"

    OpenApiSpex.schema(%{
      title: "DiscoveryList",
      description: "List of completed discoveries for a domain",
      type: :object,
      properties: %{
        domain: %Schema{
          type: :string,
          description: "Domain filter"
        },
        discoveries: %Schema{
          type: :array,
          description: "Completed discoveries",
          items: %Schema{
            type: :object,
            properties: %{
              discovery_id: %Schema{type: :string},
              status: %Schema{type: :string, enum: ["completed"]},
              assets_discovered: %Schema{type: :integer},
              started_at: %Schema{type: :string, format: :datetime},
              completed_at: %Schema{type: :string, format: :datetime}
            }
          }
        },
        count: %Schema{
          type: :integer,
          description: "Number of discoveries returned"
        }
      },
      required: [:domain, :discoveries, :count],
      example: %{
        "domain" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "discoveries" => [
          %{
            "discovery_id" => "disc_001",
            "status" => "completed",
            "assets_discovered" => 3,
            "started_at" => "2026-02-02T10:00:00Z",
            "completed_at" => "2026-02-02T10:00:45Z"
          }
        ],
        "count" => 1
      }
    })
  end
end
