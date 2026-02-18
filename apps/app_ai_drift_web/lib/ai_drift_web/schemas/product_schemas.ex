defmodule AppAiDriftWeb.Schemas.ProductSchemas do
  @moduledoc """
  OpenAPI schemas for AI Drift Product endpoints.

  Defines request/response schemas for the product information,
  contract, capabilities, and compliance framework endpoints.
  """

  alias OpenApiSpex.Schema

  defmodule ContractResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ContractResponse",
      description: "Enterprise API contract specification",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            version: %Schema{type: :string, example: "2.0.0"},
            base_path: %Schema{type: :string, example: "/api/v1"},
            authentication: %Schema{type: :object},
            rate_limits: %Schema{type: :object},
            endpoints: %Schema{type: :object}
          }
        },
        meta: %Schema{
          type: :object,
          properties: %{
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end

  defmodule CapabilitiesResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "CapabilitiesResponse",
      description: "List of product capabilities with operational status",
      type: :object,
      properties: %{
        data: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              id: %Schema{type: :string, example: "drift_detection"},
              name: %Schema{type: :string, example: "Statistical Drift Detection"},
              description: %Schema{type: :string},
              status: %Schema{type: :string, enum: ["operational", "degraded", "offline"]},
              confidence: %Schema{
                type: :string,
                enum: ["very_high", "high", "medium", "low", "insufficient"]
              }
            }
          }
        },
        meta: %Schema{
          type: :object,
          properties: %{
            count: %Schema{type: :integer},
            product_version: %Schema{type: :string},
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end

  defmodule ComplianceFrameworksResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ComplianceFrameworksResponse",
      description: "Supported compliance frameworks with capability mapping",
      type: :object,
      properties: %{
        data: %Schema{
          type: :array,
          items: %Schema{
            type: :object,
            properties: %{
              framework: %Schema{type: :string, example: "eu_ai_act"},
              version: %Schema{type: :string, example: "2024/1689"}
            }
          }
        },
        meta: %Schema{
          type: :object,
          properties: %{
            count: %Schema{type: :integer},
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end

  defmodule ManifestResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ManifestResponse",
      description: "Complete product manifest for enterprise evaluation",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            product: %Schema{type: :string, example: "AI Drift Governance"},
            tagline: %Schema{type: :string},
            version: %Schema{type: :string},
            capabilities: %Schema{type: :array, items: %Schema{type: :object}},
            compliance_frameworks: %Schema{type: :array, items: %Schema{type: :string}},
            api_surface: %Schema{type: :object},
            demo_scenario: %Schema{type: :object}
          }
        },
        meta: %Schema{
          type: :object,
          properties: %{
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end

  defmodule DemoScenarioResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "DemoScenarioResponse",
      description: "Enterprise demo scenario specification",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            title: %Schema{type: :string},
            duration_minutes: %Schema{type: :integer},
            steps: %Schema{
              type: :array,
              items: %Schema{
                type: :object,
                properties: %{
                  step: %Schema{type: :integer},
                  name: %Schema{type: :string},
                  description: %Schema{type: :string},
                  endpoint: %Schema{type: :string}
                }
              }
            }
          }
        },
        meta: %Schema{
          type: :object,
          properties: %{
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end

  defmodule TelemetryResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "TelemetryResponse",
      description: "Real-time telemetry snapshot from all subsystems",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            timestamp: %Schema{type: :string, format: "date-time"},
            subsystems: %Schema{type: :object},
            throughput: %Schema{type: :object},
            quality: %Schema{type: :object}
          }
        },
        meta: %Schema{
          type: :object,
          properties: %{
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end

  defmodule ComplianceOverviewResponse do
    @moduledoc false
    require OpenApiSpex

    OpenApiSpex.schema(%{
      title: "ComplianceOverviewResponse",
      description: "Compliance overview across all supported frameworks for a tenant",
      type: :object,
      properties: %{
        data: %Schema{
          type: :object,
          properties: %{
            tenant_id: %Schema{type: :string},
            frameworks: %Schema{type: :array, items: %Schema{type: :object}},
            overall_status: %Schema{
              type: :string,
              enum: ["compliant", "partially_compliant", "non_compliant", "not_assessed"]
            },
            generated_at: %Schema{type: :string, format: "date-time"}
          }
        }
      }
    })
  end
end
