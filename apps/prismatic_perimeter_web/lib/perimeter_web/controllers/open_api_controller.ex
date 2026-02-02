defmodule PrismaticPerimeterWeb.OpenAPIController do
  @moduledoc """
  OpenAPI specification endpoint for Perimeter.
  """

  use Phoenix.Controller, formats: [:json]

  def init(opts), do: opts

  def spec(conn, _params) do
    spec = %{
      openapi: "3.0.0",
      info: %{
        title: "Prismatic Perimeter API",
        version: "1.0.0",
        description: "External Attack Surface Management API"
      },
      paths: %{
        "/health" => %{
          get: %{
            summary: "Health check",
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
        }
      }
    }

    json(conn, spec)
  end
end
