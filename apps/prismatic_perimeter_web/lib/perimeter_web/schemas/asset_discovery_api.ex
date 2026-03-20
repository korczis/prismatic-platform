# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticPerimeterWeb.Schemas.AssetDiscoveryApi do
  @moduledoc """
  OpenAPI schemas for Asset Discovery API endpoints
  """

  require OpenApiSpex
  alias OpenApiSpex.Schema

  defmodule AssetDiscoveryRequest do
    @moduledoc "Request schema for asset discovery"

    OpenApiSpex.schema(%{
      title: "AssetDiscoveryRequest",
      description: "Request to discover assets for a target",
      type: :object,
      properties: %{
        target: %Schema{
          type: :string,
          description: "Target domain or IP address"
        },
        asset_types: %Schema{
          type: :array,
          description: "Types of assets to discover",
          items: %Schema{
            type: :string,
            enum: ["domain", "ip", "certificate", "cloud", "service", "technology"]
          },
          default: ["domain", "ip", "service"]
        },
        depth: %Schema{
          type: :string,
          description: "Discovery depth",
          enum: ["shallow", "standard", "deep"],
          default: "standard"
        }
      },
      required: [:target],
      example: %{
        "target" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "asset_types" => ["domain", "ip", "service"],
        "depth" => "standard"
      }
    })
  end

  defmodule Asset do
    @moduledoc "Asset information"

    OpenApiSpex.schema(%{
      title: "Asset",
      description: "Discovered asset details",
      type: :object,
      properties: %{
        id: %Schema{type: :string, description: "Asset identifier"},
        type: %Schema{
          type: :string,
          description: "Asset type",
          enum: ["domain", "ip", "certificate", "cloud", "service", "technology"]
        },
        value: %Schema{type: :string, description: "Asset value (domain name, IP, etc.)"},
        discovered_at: %Schema{type: :string, format: :datetime},
        confidence: %Schema{type: :number, minimum: 0.0, maximum: 1.0},
        metadata: %Schema{
          type: :object,
          description: "Type-specific metadata",
          additionalProperties: true
        },
        risk_score: %Schema{
          type: :integer,
          description: "Risk score (0-100)",
          minimum: 0,
          maximum: 100,
          nullable: true
        }
      },
      required: [:id, :type, :value, :discovered_at],
      example: %{
        "id" => "asset_123",
        "type" => "domain",
        "value" => "api.example.com",
        "discovered_at" => "2026-01-30T10:30:00Z",
        "confidence" => 0.98,
        "metadata" => %{
          "dns_records" => ["A", "AAAA", "MX"],
          "parent_domain" => "example.com" # REAL:DOCTEST_OK - documentation/test example
        },
        "risk_score" => 45
      }
    })
  end

  defmodule AssetDetails do
    @moduledoc "Detailed asset information"

    OpenApiSpex.schema(%{
      title: "AssetDetails",
      description: "Detailed information about an asset",
      type: :object,
      properties: %{
        asset: %OpenApiSpex.Reference{"$ref": "#/components/schemas/Asset"},
        vulnerabilities: %Schema{
          type: :array,
          description: "Associated vulnerabilities",
          items: %Schema{type: :object}
        },
        services: %Schema{
          type: :array,
          description: "Running services",
          items: %Schema{
            type: :object,
            properties: %{
              port: %Schema{type: :integer},
              protocol: %Schema{type: :string},
              service: %Schema{type: :string},
              version: %Schema{type: :string, nullable: true}
            }
          }
        },
        relationships: %Schema{
          type: :array,
          description: "Related assets",
          items: %Schema{type: :string}
        }
      },
      required: [:asset],
      example: %{
        "asset" => %{
          "id" => "asset_123",
          "type" => "domain",
          "value" => "api.example.com"
        },
        "services" => [
          %{"port" => 443, "protocol" => "tcp", "service" => "https", "version" => "nginx/1.21"},
          %{"port" => 80, "protocol" => "tcp", "service" => "http", "version" => "nginx/1.21"}
        ],
        "relationships" => ["asset_456", "asset_789"]
      }
    })
  end

  defmodule AssetList do
    @moduledoc "List of assets"

    OpenApiSpex.schema(%{
      title: "AssetList",
      description: "Paginated list of assets",
      type: :object,
      properties: %{
        assets: %Schema{
          type: :array,
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/Asset"}
        },
        meta: %OpenApiSpex.Reference{"$ref": "#/components/schemas/PaginationMeta"}
      },
      required: [:assets, :meta],
      example: %{
        "assets" => [
          %{
            "id" => "asset_123",
            "type" => "domain",
            "value" => "api.example.com",
            "discovered_at" => "2026-01-30T10:30:00Z",
            "confidence" => 0.98
          }
        ],
        "meta" => %{
          "total" => 42,
          "page" => 1,
          "per_page" => 20,
          "total_pages" => 3
        }
      }
    })
  end

  defmodule AssetDiscoveryResponse do
    @moduledoc "Response schema for asset discovery"

    OpenApiSpex.schema(%{
      title: "AssetDiscoveryResponse",
      description: "Asset discovery results",
      type: :object,
      properties: %{
        target: %Schema{type: :string, description: "Discovery target"},
        discovery_id: %Schema{type: :string, description: "Discovery job identifier"},
        status: %Schema{
          type: :string,
          description: "Discovery status",
          enum: ["pending", "in_progress", "completed", "failed"]
        },
        assets_found: %Schema{type: :integer, description: "Number of assets discovered"},
        assets: %Schema{
          type: :array,
          description: "Discovered assets",
          items: %OpenApiSpex.Reference{"$ref": "#/components/schemas/Asset"}
        },
        started_at: %Schema{type: :string, format: :datetime},
        completed_at: %Schema{type: :string, format: :datetime, nullable: true}
      },
      required: [:target, :discovery_id, :status, :started_at],
      example: %{
        "target" => "example.com", # REAL:DOCTEST_OK - documentation/test example
        "discovery_id" => "disc_abc123",
        "status" => "completed",
        "assets_found" => 15,
        "assets" => [
          %{
            "id" => "asset_123",
            "type" => "domain",
            "value" => "api.example.com",
            "discovered_at" => "2026-01-30T10:30:00Z",
            "confidence" => 0.98
          }
        ],
        "started_at" => "2026-01-30T10:30:00Z",
        "completed_at" => "2026-01-30T10:35:00Z"
      }
    })
  end
end
