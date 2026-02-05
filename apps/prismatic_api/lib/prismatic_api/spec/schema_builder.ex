defmodule PrismaticApi.Spec.SchemaBuilder do
  @moduledoc """
  Builds OpenAPI request and response schemas from endpoint definitions.

  Converts Elixir @spec types to OpenAPI JSON Schema definitions for:
  - Request body schemas (POST/PUT endpoints)
  - Query parameter schemas (GET endpoints)
  - Response body schemas (all endpoints)

  Delegates type conversion to `PrismaticApi.Types.Mapper`.
  """

  alias OpenApiSpex.MediaType
  alias OpenApiSpex.Parameter
  alias OpenApiSpex.RequestBody
  alias OpenApiSpex.Response
  alias OpenApiSpex.Schema
  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Types.Mapper

  @doc """
  Builds a request body schema for POST/PUT endpoints.

  Returns `nil` for GET/DELETE endpoints or endpoints with no parameters.
  """
  @spec build_request_body(EndpointDef.t()) :: RequestBody.t() | nil
  def build_request_body(%EndpointDef{http_method: method}) when method in [:get, :delete] do
    nil
  end

  def build_request_body(%EndpointDef{param_specs: []} = endpoint) do
    # No explicit params, but POST methods still need request body handling
    if endpoint.arity > 0 do
      %RequestBody{
        description: "Request parameters",
        required: true,
        content: %{
          "application/json" => %MediaType{
            schema: %Schema{
              type: :object,
              additionalProperties: true,
              description: "Request body for #{endpoint.action_name}"
            }
          }
        }
      }
    else
      nil
    end
  end

  def build_request_body(%EndpointDef{param_specs: param_specs} = endpoint) do
    schema = build_params_schema(param_specs, endpoint)

    %RequestBody{
      description: "Request parameters",
      required: has_required_params?(param_specs),
      content: %{
        "application/json" => %MediaType{schema: schema}
      }
    }
  end

  @doc """
  Builds query parameters for GET endpoints.

  Returns a list of `%OpenApiSpex.Parameter{}` structs.
  """
  @spec build_query_parameters(EndpointDef.t()) :: [Parameter.t()]
  def build_query_parameters(%EndpointDef{http_method: method}) when method != :get do
    []
  end

  def build_query_parameters(%EndpointDef{param_specs: []}) do
    # Default query parameters for GET endpoints
    [
      build_id_parameter(),
      build_page_parameter(),
      build_page_size_parameter()
    ]
  end

  def build_query_parameters(%EndpointDef{param_specs: param_specs}) do
    Enum.map(param_specs, &param_spec_to_parameter/1)
  end

  @doc """
  Builds response schemas for all standard HTTP status codes.

  Returns a map of status code -> Response structs.
  """
  @spec build_responses(EndpointDef.t()) :: %{integer() => Response.t()}
  def build_responses(%EndpointDef{return_spec: return_spec} = endpoint) do
    success_schema = build_success_schema(return_spec, endpoint)

    # Check if this endpoint is actually implemented
    impl_status =
      PrismaticApi.ImplementationStatus.check_endpoint(
        endpoint.app_name,
        endpoint.action_name
      )

    base_responses = %{
      200 => %Response{
        description: "Successful operation",
        content: %{
          "application/json" => %MediaType{
            schema: %Schema{
              type: :object,
              properties: %{
                "ok" => %Schema{type: :boolean, description: "Operation success indicator"},
                "data" => success_schema
              },
              required: ["ok"]
            }
          }
        }
      },
      400 => build_error_response("Bad Request", "Invalid request parameters"),
      401 => build_error_response("Unauthorized", "Authentication required"),
      403 => build_error_response("Forbidden", "Insufficient permissions"),
      404 => build_error_response("Not Found", "Resource or endpoint not found"),
      422 => build_error_response("Unprocessable Entity", "Validation error"),
      428 => build_error_response("Precondition Required", "Required preconditions not met"),
      429 => build_error_response("Too Many Requests", "Rate limit exceeded"),
      500 => build_error_response("Internal Server Error", "Unexpected server error"),
      501 => build_not_implemented_response(endpoint),
      503 => build_error_response("Service Unavailable", "Service temporarily unavailable"),
      424 => build_error_response("Failed Dependency", "Dependent service failed")
    }

    # If endpoint is not implemented, emphasize the 501 response
    if impl_status == :not_implemented do
      Map.put(base_responses, :default, base_responses[501])
    else
      base_responses
    end
  end

  @doc """
  Builds the success response schema from a return type spec.
  """
  @spec build_success_schema(term(), EndpointDef.t()) :: Schema.t()
  def build_success_schema(nil, _endpoint) do
    %Schema{type: :object, additionalProperties: true}
  end

  def build_success_schema(return_spec, _endpoint) do
    # Unwrap {:ok, t} | {:error, _} patterns
    unwrapped = Mapper.unwrap_ok_error(return_spec)
    Mapper.to_schema!(unwrapped)
  end

  # Private functions

  defp build_params_schema(param_specs, endpoint) do
    properties =
      param_specs
      |> Enum.reject(fn p -> p.name == :opts end)
      |> Map.new(fn param ->
        schema = param_type_to_schema(param)
        {Atom.to_string(param.name), schema}
      end)

    required =
      param_specs
      |> Enum.filter(fn p -> p.required and p.name != :opts end)
      |> Enum.map(fn p -> Atom.to_string(p.name) end)

    description =
      if endpoint.doc do
        "Parameters for #{endpoint.action_name}"
      else
        nil
      end

    %Schema{
      type: :object,
      properties: properties,
      required: if(required == [], do: nil, else: required),
      description: description
    }
  end

  defp param_type_to_schema(%{type_schema: schema})
       when is_map(schema) and map_size(schema) > 0 do
    schema_to_openapi(schema)
  end

  defp param_type_to_schema(%{type: type}) do
    type_to_basic_schema(type)
  end

  defp type_to_basic_schema(:string), do: %Schema{type: :string}
  defp type_to_basic_schema(:integer), do: %Schema{type: :integer}
  defp type_to_basic_schema(:float), do: %Schema{type: :number}
  defp type_to_basic_schema(:boolean), do: %Schema{type: :boolean}
  defp type_to_basic_schema(:atom), do: %Schema{type: :string, format: "atom"}
  defp type_to_basic_schema(:map), do: %Schema{type: :object, additionalProperties: true}
  defp type_to_basic_schema(:list), do: %Schema{type: :array}
  defp type_to_basic_schema(:keyword), do: %Schema{type: :object, additionalProperties: true}
  defp type_to_basic_schema(_), do: %Schema{type: :object, additionalProperties: true}

  defp schema_to_openapi(schema) when is_map(schema) do
    struct(Schema, schema)
  end

  defp has_required_params?(param_specs) do
    Enum.any?(param_specs, fn p -> p.required and p.name != :opts end)
  end

  defp param_spec_to_parameter(%{name: name, type: type, required: required, doc: doc}) do
    %Parameter{
      name: Atom.to_string(name),
      in: :query,
      required: required,
      schema: type_to_basic_schema(type),
      description: doc
    }
  end

  defp build_id_parameter do
    %Parameter{
      name: "id",
      in: :query,
      required: false,
      schema: %Schema{type: :string},
      description: "Resource identifier"
    }
  end

  defp build_page_parameter do
    %Parameter{
      name: "page",
      in: :query,
      required: false,
      schema: %Schema{type: :integer, minimum: 1, default: 1},
      description: "Page number for pagination"
    }
  end

  defp build_page_size_parameter do
    %Parameter{
      name: "page_size",
      in: :query,
      required: false,
      schema: %Schema{type: :integer, minimum: 1, maximum: 100, default: 20},
      description: "Number of items per page"
    }
  end

  defp build_error_response(description, error_message) do
    %Response{
      description: description,
      content: %{
        "application/json" => %MediaType{
          schema: %Schema{
            type: :object,
            properties: %{
              "ok" => %Schema{type: :boolean, enum: [false]},
              "error" => %Schema{
                type: :string,
                description: "Error message",
                example: error_message
              },
              "code" => %Schema{type: :string, description: "Error code"},
              "details" => %Schema{
                type: :object,
                additionalProperties: true,
                description: "Additional error details"
              }
            },
            required: ["ok", "error"]
          }
        }
      }
    }
  end

  defp build_not_implemented_response(endpoint) do
    details =
      PrismaticApi.ImplementationStatus.get_implementation_details(
        endpoint.app_name,
        endpoint.action_name
      )

    %Response{
      description: "Not Implemented - This endpoint is not yet functional",
      content: %{
        "application/json" => %MediaType{
          schema: %Schema{
            type: :object,
            properties: %{
              "ok" => %Schema{type: :boolean, enum: [false]},
              "error" => %Schema{
                type: :string,
                description: "Implementation status message",
                example: details.message
              },
              "code" => %Schema{
                type: :string,
                enum: ["NOT_IMPLEMENTED"],
                description: "Error code indicating endpoint is not implemented"
              },
              "details" => %Schema{
                type: :object,
                properties: %{
                  "endpoint" => %Schema{
                    type: :string,
                    example: "#{endpoint.app_name}/#{endpoint.action_name}"
                  },
                  "planned_phase" => %Schema{
                    type: :string,
                    example: details[:planned_phase] || "Future Release"
                  },
                  "alternatives" => %Schema{
                    type: :array,
                    items: %Schema{type: :string},
                    description: "Alternative approaches or endpoints"
                  }
                },
                description: "Details about why endpoint is not implemented"
              }
            },
            required: ["ok", "error", "code"],
            example: %{
              "ok" => false,
              "error" => details.message,
              "code" => "NOT_IMPLEMENTED",
              "details" => %{
                "endpoint" => "#{endpoint.app_name}/#{endpoint.action_name}",
                "planned_phase" => details[:planned_phase] || "Future Release",
                "alternatives" => details[:alternatives] || []
              }
            }
          }
        }
      }
    }
  end
end
