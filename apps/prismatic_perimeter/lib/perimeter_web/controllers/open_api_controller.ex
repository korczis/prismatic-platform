# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PerimeterWeb.OpenAPIController do
  @moduledoc """
  OpenAPI specification endpoint for Perimeter.
  """

  import Phoenix.Controller

  @doc false
  @spec init(term()) :: term()
  def init(opts), do: opts

  @doc "GET /openapi — returns the OpenAPI 3.0.0 specification for the Perimeter API as JSON."
  @spec spec(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def spec(conn, _params) do
    spec = %{
      openapi: "3.0.0",
      info: %{
        title: "Prismatic Perimeter API",
        version: "1.0.0",
        description:
          "External Attack Surface Management API - Competitive parity with BitSight, Black Kite, and SecurityScorecard"
      },
      servers: [
        %{
          url: "http://localhost:4000",
          description: "Development server"
        }
      ],
      paths: %{
        "/health" => %{
          get: %{
            summary: "Health check",
            tags: ["System"],
            responses: %{
              "200" => %{
                description: "Service is healthy",
                content: %{
                  "application/json" => %{
                    schema: %{
                      type: "object",
                      properties: %{
                        status: %{type: "string"},
                        service: %{type: "string"},
                        timestamp: %{type: "string"}
                      }
                    }
                  }
                }
              }
            }
          }
        },
        "/api/perimeter/discover" => %{
          post: %{
            summary: "Discover attack surface",
            tags: ["Discovery"],
            requestBody: %{
              required: true,
              content: %{
                "application/json" => %{
                  schema: %{
                    type: "object",
                    required: ["domain"],
                    properties: %{
                      # REAL:DOCTEST_OK - documentation/test example
                      domain: %{type: "string", example: "example.com"},
                      depth: %{type: "string", enum: ["shallow", "standard", "deep"], default: "standard"},
                      include: %{type: "array", items: %{type: "string"}, example: ["domains", "ips", "certs", "cloud"]},
                      tenant_id: %{type: "string", example: "tenant-123"}
                    }
                  }
                }
              }
            },
            responses: %{
              "200" => %{
                description: "Attack surface discovered",
                content: %{
                  "application/json" => %{
                    schema: %{
                      type: "object",
                      properties: %{
                        success: %{type: "boolean"},
                        domain: %{type: "string"},
                        surface: %{type: "object"},
                        timestamp: %{type: "string"}
                      }
                    }
                  }
                }
              },
              "400" => %{
                description: "Discovery failed"
              }
            }
          }
        },
        "/api/perimeter/security-rating/{domain}" => %{
          get: %{
            summary: "Get security rating (A-F grade)",
            tags: ["Risk Assessment"],
            parameters: [
              %{
                name: "domain",
                in: "path",
                required: true,
                schema: %{type: "string"},
                # REAL:DOCTEST_OK - documentation/test example
                example: "example.com"
              }
            ],
            responses: %{
              "200" => %{
                description: "Security rating calculated",
                content: %{
                  "application/json" => %{
                    schema: %{
                      type: "object",
                      properties: %{
                        success: %{type: "boolean"},
                        domain: %{type: "string"},
                        rating: %{
                          type: "object",
                          properties: %{
                            grade: %{type: "string", enum: ["A", "B", "C", "D", "F"]},
                            score: %{type: "integer", minimum: 300, maximum: 900},
                            breakdown: %{type: "object"},
                            industry_percentile: %{type: "integer", minimum: 0, maximum: 100}
                          }
                        },
                        timestamp: %{type: "string"}
                      }
                    }
                  }
                }
              },
              "400" => %{
                description: "Security rating failed"
              }
            }
          }
        },
        "/api/perimeter/compliance/assess" => %{
          post: %{
            summary: "Assess compliance against frameworks",
            tags: ["Compliance"],
            requestBody: %{
              required: true,
              content: %{
                "application/json" => %{
                  schema: %{
                    type: "object",
                    required: ["domain"],
                    properties: %{
                      # REAL:DOCTEST_OK - documentation/test example
                      domain: %{type: "string", example: "example.com"},
                      frameworks: %{
                        type: "array",
                        items: %{type: "string", enum: ["nis2", "zkb"]},
                        default: ["nis2", "zkb"]
                      },
                      include_recommendations: %{type: "boolean", default: true}
                    }
                  }
                }
              }
            },
            responses: %{
              "200" => %{
                description: "Compliance assessment completed",
                content: %{
                  "application/json" => %{
                    schema: %{
                      type: "object",
                      properties: %{
                        success: %{type: "boolean"},
                        domain: %{type: "string"},
                        frameworks: %{type: "array", items: %{type: "string"}},
                        assessment: %{type: "object"},
                        timestamp: %{type: "string"}
                      }
                    }
                  }
                }
              },
              "400" => %{
                description: "Compliance assessment failed"
              }
            }
          }
        },
        "/api/perimeter/monitoring/start" => %{
          post: %{
            summary: "Start continuous monitoring",
            tags: ["Monitoring"],
            requestBody: %{
              required: true,
              content: %{
                "application/json" => %{
                  schema: %{
                    type: "object",
                    required: ["domain"],
                    properties: %{
                      # REAL:DOCTEST_OK - documentation/test example
                      domain: %{type: "string", example: "example.com"},
                      check_interval: %{type: "integer", default: 60, description: "Minutes between checks"},
                      alert_threshold: %{
                        type: "string",
                        enum: ["minimal", "low", "medium", "high", "critical"],
                        default: "medium"
                      },
                      webhook_url: %{type: "string", format: "uri"},
                      email_alerts: %{type: "array", items: %{type: "string", format: "email"}},
                      tenant_id: %{type: "string"}
                    }
                  }
                }
              }
            },
            responses: %{
              "200" => %{
                description: "Monitoring started",
                content: %{
                  "application/json" => %{
                    schema: %{
                      type: "object",
                      properties: %{
                        success: %{type: "boolean"},
                        domain: %{type: "string"},
                        monitor_id: %{type: "string"},
                        options: %{type: "object"},
                        timestamp: %{type: "string"}
                      }
                    }
                  }
                }
              },
              "400" => %{
                description: "Failed to start monitoring"
              }
            }
          }
        },
        "/api/perimeter/tenants" => %{
          post: %{
            summary: "Create tenant",
            tags: ["Tenant Management"],
            requestBody: %{
              content: %{
                "application/json" => %{
                  schema: %{
                    type: "object",
                    properties: %{
                      id: %{type: "string", example: "tenant-123"},
                      name: %{type: "string", example: "Example Corp"},
                      settings: %{type: "object"}
                    }
                  }
                }
              }
            },
            responses: %{
              "201" => %{
                description: "Tenant created",
                content: %{
                  "application/json" => %{
                    schema: %{
                      type: "object",
                      properties: %{
                        success: %{type: "boolean"},
                        tenant: %{type: "object"},
                        timestamp: %{type: "string"}
                      }
                    }
                  }
                }
              },
              "400" => %{
                description: "Failed to create tenant"
              }
            }
          }
        }
      },
      tags: [
        %{name: "System", description: "System health and status"},
        %{name: "Discovery", description: "Attack surface discovery operations"},
        %{name: "Risk Assessment", description: "Security ratings and risk scoring"},
        %{name: "Compliance", description: "NIS2 and ZKB compliance assessment"},
        %{name: "Monitoring", description: "Continuous monitoring operations"},
        %{name: "Threat Intelligence", description: "Threat intelligence queries"},
        %{name: "Tenant Management", description: "Multi-tenant operations"}
      ]
    }

    json(conn, spec)
  end
end
