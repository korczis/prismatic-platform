defmodule PrismaticApi.Spec.OperationBuilder do
  @moduledoc """
  Builds OpenAPI Operation objects from endpoint definitions.

  Converts `%EndpointDef{}` structs into `%OpenApiSpex.Operation{}` objects
  with full documentation including:
  - operationId
  - summary (first line of @doc)
  - description (full @doc)
  - tags
  - parameters (query params for GET)
  - requestBody (JSON schema for POST)
  - responses (200, 400, 401, 403, 404, 422, 500)
  - security requirements
  """

  alias OpenApiSpex.Operation
  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Spec.SchemaBuilder
  alias PrismaticApi.Spec.TagBuilder

  @doc """
  Builds an OpenAPI Operation from an endpoint definition.

  ## Examples

      endpoint = %EndpointDef{
        module: PrismaticStorage,
        function: :get,
        arity: 2,
        app_name: "storage",
        action_name: "get",
        http_method: :get,
        doc: "Retrieves a value by key.\\n\\nReturns the stored value or error."
      }

      operation = OperationBuilder.build_operation(endpoint)
      # => %OpenApiSpex.Operation{operationId: "storage_get", ...}
  """
  @spec build_operation(EndpointDef.t()) :: Operation.t()
  def build_operation(%EndpointDef{} = endpoint) do
    # Check implementation status to provide accurate documentation
    impl_status =
      PrismaticApi.ImplementationStatus.check_endpoint(
        endpoint.app_name,
        endpoint.action_name
      )

    impl_details =
      PrismaticApi.ImplementationStatus.get_implementation_details(
        endpoint.app_name,
        endpoint.action_name
      )

    # Add implementation warning to summary if not implemented
    summary =
      case impl_status do
        :not_implemented ->
          "[NOT IMPLEMENTED] " <> extract_summary(endpoint)

        _ ->
          extract_summary(endpoint)
      end

    # Add implementation details to description
    description =
      case impl_status do
        :not_implemented ->
          build_description(endpoint) <>
            "\n\n⚠️ **NOT IMPLEMENTED**: " <>
            impl_details.message <>
            "\n\n**Planned for**: " <> (impl_details[:planned_phase] || "Future Release")

        _ ->
          build_description(endpoint)
      end

    %Operation{
      operationId: build_operation_id(endpoint),
      summary: summary,
      description: description,
      tags: [TagBuilder.tag_name_for_endpoint(endpoint)],
      deprecated: is_deprecated?(endpoint) || impl_status == :not_implemented,
      parameters: SchemaBuilder.build_query_parameters(endpoint),
      requestBody: SchemaBuilder.build_request_body(endpoint),
      responses: SchemaBuilder.build_responses(endpoint),
      security: build_security_requirements(endpoint)
    }
  end

  @doc """
  Builds the operationId for an endpoint.

  Format: `{app_name}_{action_name}`

  ## Examples

      iex> build_operation_id(%EndpointDef{app_name: "storage", action_name: "get"})
      "storage_get"

      iex> build_operation_id(%EndpointDef{app_name: "perimeter", action_name: "discover"})
      "perimeter_discover"
  """
  @spec build_operation_id(EndpointDef.t()) :: String.t()
  def build_operation_id(%EndpointDef{app_name: app_name, action_name: action_name}) do
    "#{app_name}_#{action_name}"
  end

  @doc """
  Extracts the summary from an endpoint's documentation.

  Takes the first line of the @doc string, truncating if necessary.
  """
  @spec extract_summary(EndpointDef.t()) :: String.t() | nil
  def extract_summary(%EndpointDef{doc: nil, function: function, module: module}) do
    "#{inspect(module)}.#{function}"
  end

  def extract_summary(%EndpointDef{doc: doc}) when is_binary(doc) do
    doc
    |> String.split("\n", parts: 2)
    |> List.first()
    |> String.trim()
    |> truncate_summary(120)
  end

  @doc """
  Builds the full description for an endpoint.

  Includes the full @doc content plus function signature information.
  """
  @spec build_description(EndpointDef.t()) :: String.t()
  def build_description(%EndpointDef{doc: nil} = endpoint) do
    build_signature_description(endpoint)
  end

  def build_description(%EndpointDef{doc: doc} = endpoint) when is_binary(doc) do
    signature = build_signature_description(endpoint)
    "#{doc}\n\n---\n\n#{signature}"
  end

  @doc """
  Checks if an endpoint is marked as deprecated.

  Looks for @deprecated attribute or "deprecated" in docs.
  """
  @spec is_deprecated?(EndpointDef.t()) :: boolean()
  def is_deprecated?(%EndpointDef{doc: doc}) when is_binary(doc) do
    String.contains?(String.downcase(doc), "deprecated")
  end

  def is_deprecated?(_), do: false

  @doc """
  Builds security requirements for an endpoint.

  By default, all endpoints require BearerAuth or SessionAuth.
  """
  @spec build_security_requirements(EndpointDef.t()) :: [map()]
  def build_security_requirements(%EndpointDef{action_name: action_name}) do
    # Health and info endpoints don't require auth
    if action_name in ["health", "info", "version", "status"] do
      []
    else
      [
        %{"BearerAuth" => []},
        %{"SessionAuth" => []}
      ]
    end
  end

  # Private functions

  defp truncate_summary(nil, _max), do: nil

  defp truncate_summary(text, max) when byte_size(text) <= max do
    text
  end

  defp truncate_summary(text, max) do
    String.slice(text, 0, max - 3) <> "..."
  end

  defp build_signature_description(%EndpointDef{} = endpoint) do
    method = endpoint.http_method |> Atom.to_string() |> String.upcase()
    path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
    signature = "#{inspect(endpoint.module)}.#{endpoint.function}/#{endpoint.arity}"

    """
    **Endpoint**: `#{method} #{path}`

    **Function**: `#{signature}`

    **HTTP Method**: #{method} (#{http_method_rationale(endpoint)})
    """
  end

  defp http_method_rationale(%EndpointDef{http_method: :get, arity: arity}) do
    "#{arity} parameter(s), simple retrieval"
  end

  defp http_method_rationale(%EndpointDef{http_method: :post, arity: arity}) do
    "#{arity} parameter(s), complex input"
  end

  defp http_method_rationale(%EndpointDef{http_method: method}) do
    "determined by function name pattern (#{method})"
  end
end
