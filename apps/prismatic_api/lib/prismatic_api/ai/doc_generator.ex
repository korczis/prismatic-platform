defmodule PrismaticApi.AI.DocGenerator do
  @moduledoc """
  AI-powered documentation generator for the Prismatic API.

  Automatically generates rich, human-readable API documentation from code
  introspection data including @doc, @spec, @moduledoc, and code structure.

  ## Features

  - **Context Extraction**: Pulls documentation from Elixir AST and metadata
  - **Natural Language Generation**: Creates readable descriptions from specs
  - **Cross-Reference Linking**: Links related endpoints and types
  - **Markdown Output**: Generates properly formatted Markdown documentation
  - **Multi-Format Support**: Outputs to Markdown, HTML, and JSON

  ## Architecture

  ```
  EndpointDef --> DocGenerator --> DocumentationSet
                      |
                      v
              [NLP Enhancer] (optional Ollama/OpenAI integration)
  ```
  """

  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Discovery.Registry

  @type doc_format :: :markdown | :html | :json
  @type doc_section :: :summary | :description | :parameters | :responses | :examples | :related

  @type documentation :: %{
          endpoint: EndpointDef.t(),
          summary: String.t(),
          description: String.t(),
          parameter_docs: [parameter_doc()],
          response_docs: [response_doc()],
          examples: [example()],
          related_endpoints: [String.t()],
          generated_at: DateTime.t()
        }

  @type parameter_doc :: %{
          name: String.t(),
          type: String.t(),
          description: String.t(),
          required: boolean(),
          default: term() | nil,
          constraints: [String.t()]
        }

  @type response_doc :: %{
          status: pos_integer(),
          description: String.t(),
          schema_description: String.t(),
          example: map() | nil
        }

  @type example :: %{
          title: String.t(),
          description: String.t(),
          request: map(),
          response: map()
        }

  # Public API

  @doc """
  Generates documentation for all discovered endpoints.

  Returns a map of endpoint paths to their documentation.
  """
  @spec generate_all() :: %{String.t() => documentation()}
  def generate_all do
    Registry.all_endpoints()
    |> Enum.map(fn endpoint ->
      path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
      {path, generate_for_endpoint(endpoint)}
    end)
    |> Map.new()
  end

  @doc """
  Generates documentation for a specific endpoint.
  """
  @spec generate_for_endpoint(EndpointDef.t()) :: documentation()
  def generate_for_endpoint(endpoint) do
    %{
      endpoint: endpoint,
      summary: generate_summary(endpoint),
      description: generate_description(endpoint),
      parameter_docs: generate_parameter_docs(endpoint),
      response_docs: generate_response_docs(endpoint),
      examples: generate_examples(endpoint),
      related_endpoints: find_related_endpoints(endpoint),
      generated_at: DateTime.utc_now()
    }
  end

  @doc """
  Generates documentation for a specific app (module).
  """
  @spec generate_for_app(String.t()) :: %{String.t() => documentation()}
  def generate_for_app(app_name) do
    Registry.all_endpoints()
    |> Enum.filter(&(&1.app_name == app_name))
    |> Enum.map(fn endpoint ->
      path = "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}"
      {path, generate_for_endpoint(endpoint)}
    end)
    |> Map.new()
  end

  @doc """
  Exports documentation to the specified format.
  """
  @spec export(documentation() | %{String.t() => documentation()}, doc_format()) :: String.t()
  def export(docs, format \\ :markdown)

  def export(docs, :markdown) when is_map(docs) and not is_map_key(docs, :endpoint) do
    docs
    |> Enum.sort_by(fn {path, _} -> path end)
    |> Enum.map(fn {_path, doc} -> doc_to_markdown(doc) end)
    |> Enum.join("\n\n---\n\n")
  end

  def export(%{endpoint: _} = doc, :markdown) do
    doc_to_markdown(doc)
  end

  def export(docs, :html) when is_map(docs) and not is_map_key(docs, :endpoint) do
    markdown = export(docs, :markdown)
    markdown_to_html(markdown)
  end

  def export(%{endpoint: _} = doc, :html) do
    markdown = doc_to_markdown(doc)
    markdown_to_html(markdown)
  end

  def export(docs, :json) do
    Jason.encode!(docs, pretty: true)
  end

  @doc """
  Generates a complete API reference document.
  """
  @spec generate_api_reference() :: String.t()
  def generate_api_reference do
    all_docs = generate_all()
    apps = group_by_app(all_docs)

    header = """
    # Prismatic Platform API Reference

    **Generated**: #{DateTime.utc_now() |> DateTime.to_iso8601()}
    **Total Endpoints**: #{map_size(all_docs)}

    ## Table of Contents

    #{generate_toc(apps)}

    ---

    """

    body =
      apps
      |> Enum.sort_by(fn {app, _} -> app end)
      |> Enum.map(fn {app, docs} -> generate_app_section(app, docs) end)
      |> Enum.join("\n\n")

    header <> body
  end

  # Private Functions - Summary Generation

  defp generate_summary(endpoint) do
    cond do
      endpoint.doc && endpoint.doc != "" ->
        endpoint.doc
        |> String.split("\n")
        |> List.first()
        |> String.trim()
        |> truncate(120)

      true ->
        infer_summary_from_function(endpoint)
    end
  end

  defp infer_summary_from_function(endpoint) do
    action = endpoint.action_name
    module_name = endpoint.module |> Module.split() |> List.last()

    cond do
      String.starts_with?(action, "get_") ->
        subject = String.replace_prefix(action, "get_", "") |> humanize()
        "Retrieves #{subject} from #{module_name}"

      String.starts_with?(action, "list_") ->
        subject = String.replace_prefix(action, "list_", "") |> humanize()
        "Lists all #{subject} in #{module_name}"

      String.starts_with?(action, "create_") ->
        subject = String.replace_prefix(action, "create_", "") |> humanize()
        "Creates a new #{subject}"

      String.starts_with?(action, "update_") ->
        subject = String.replace_prefix(action, "update_", "") |> humanize()
        "Updates an existing #{subject}"

      String.starts_with?(action, "delete_") ->
        subject = String.replace_prefix(action, "delete_", "") |> humanize()
        "Deletes a #{subject}"

      String.starts_with?(action, "find_") ->
        subject = String.replace_prefix(action, "find_", "") |> humanize()
        "Finds #{subject} matching criteria"

      String.starts_with?(action, "search_") ->
        subject = String.replace_prefix(action, "search_", "") |> humanize()
        "Searches for #{subject}"

      String.starts_with?(action, "count_") ->
        subject = String.replace_prefix(action, "count_", "") |> humanize()
        "Counts #{subject}"

      true ->
        "Executes #{humanize(action)} operation"
    end
  end

  # Private Functions - Description Generation

  defp generate_description(endpoint) do
    base_description =
      if endpoint.doc && endpoint.doc != "" do
        endpoint.doc
      else
        generate_inferred_description(endpoint)
      end

    """
    #{base_description}

    ## Endpoint Details

    - **Module**: `#{inspect(endpoint.module)}`
    - **Function**: `#{endpoint.function}/#{endpoint.arity}`
    - **HTTP Method**: `#{String.upcase(to_string(endpoint.http_method))}`
    - **Path**: `/api/v1/#{endpoint.app_name}/#{endpoint.action_name}`

    #{generate_type_signature(endpoint)}
    """
  end

  defp generate_inferred_description(endpoint) do
    """
    This endpoint exposes the `#{endpoint.function}/#{endpoint.arity}` function
    from the `#{inspect(endpoint.module)}` module.

    It is automatically discovered and documented based on the module's
    `@spec` and `@doc` annotations.
    """
  end

  defp generate_type_signature(endpoint) do
    if endpoint.spec_ast do
      """
      ## Type Signature

      ```elixir
      @spec #{endpoint.function}(#{format_spec_params(endpoint.spec_ast)}) :: #{format_spec_return(endpoint.spec_ast)}
      ```
      """
    else
      ""
    end
  end

  # Private Functions - Parameter Documentation

  defp generate_parameter_docs(endpoint) do
    endpoint.param_specs
    |> Enum.map(&parameter_to_doc/1)
  end

  defp parameter_to_doc(param) do
    %{
      name: param.name,
      type: format_type(param.type),
      description: generate_param_description(param),
      required: param.required,
      default: param.default,
      constraints: extract_constraints(param)
    }
  end

  defp generate_param_description(param) do
    type_hint = format_type(param.type)
    required_hint = if param.required, do: "Required. ", else: "Optional. "

    default_hint =
      if param.default do
        "Defaults to `#{inspect(param.default)}`. "
      else
        ""
      end

    "#{required_hint}#{default_hint}Expected type: `#{type_hint}`."
  end

  defp extract_constraints(param) do
    constraints = []

    constraints =
      if param.required do
        ["Must be provided" | constraints]
      else
        constraints
      end

    constraints =
      case param.type do
        {:type, _, :pos_integer, _} ->
          ["Must be a positive integer" | constraints]

        {:type, _, :non_neg_integer, _} ->
          ["Must be a non-negative integer" | constraints]

        {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} ->
          ["Must be a valid UTF-8 string" | constraints]

        _ ->
          constraints
      end

    Enum.reverse(constraints)
  end

  # Private Functions - Response Documentation

  defp generate_response_docs(endpoint) do
    [
      %{
        status: 200,
        description: "Successful operation",
        schema_description: describe_success_response(endpoint),
        example: generate_success_example(endpoint)
      },
      %{
        status: 400,
        description: "Bad request - Invalid parameters",
        schema_description: "Error response with validation details",
        example: %{
          "ok" => false,
          "error" => "Invalid parameter",
          "code" => "VALIDATION_ERROR",
          "details" => %{"field" => "reason"}
        }
      },
      %{
        status: 401,
        description: "Unauthorized - Missing or invalid authentication",
        schema_description: "Authentication error response",
        example: %{
          "ok" => false,
          "error" => "Authentication required",
          "code" => "UNAUTHORIZED"
        }
      },
      %{
        status: 404,
        description: "Not found - Resource or endpoint not found",
        schema_description: "Not found error response",
        example: %{
          "ok" => false,
          "error" => "Resource not found",
          "code" => "NOT_FOUND"
        }
      },
      %{
        status: 500,
        description: "Internal server error",
        schema_description: "Server error response",
        example: %{
          "ok" => false,
          "error" => "Internal error occurred",
          "code" => "INTERNAL_ERROR"
        }
      }
    ]
  end

  defp describe_success_response(endpoint) do
    if endpoint.return_spec do
      "Returns `#{format_type(endpoint.return_spec)}` wrapped in success envelope"
    else
      "Returns operation result wrapped in success envelope"
    end
  end

  defp generate_success_example(endpoint) do
    data = generate_example_data(endpoint.return_spec)
    %{"ok" => true, "data" => data}
  end

  # Private Functions - Example Generation

  defp generate_examples(endpoint) do
    [
      %{
        title: "Basic Usage",
        description: "Simple example of calling this endpoint",
        request: generate_example_request(endpoint),
        response: generate_success_example(endpoint)
      }
    ]
  end

  defp generate_example_request(endpoint) do
    params =
      endpoint.param_specs
      |> Enum.map(fn param ->
        {param.name, generate_example_value(param.type)}
      end)
      |> Map.new()

    %{
      "method" => String.upcase(to_string(endpoint.http_method)),
      "path" => "/api/v1/#{endpoint.app_name}/#{endpoint.action_name}",
      "headers" => %{
        "Authorization" => "Bearer prism_your_api_token",
        "Content-Type" => "application/json"
      },
      "body" => if(endpoint.http_method == :get, do: nil, else: params)
    }
  end

  defp generate_example_value(type) do
    case type do
      {:type, _, :binary, _} -> "example_string"
      {:type, _, :integer, _} -> 42
      {:type, _, :pos_integer, _} -> 1
      {:type, _, :non_neg_integer, _} -> 0
      {:type, _, :float, _} -> 3.14
      {:type, _, :boolean, _} -> true
      {:type, _, :atom, _} -> "example_atom"
      {:remote_type, _, [{:atom, _, String}, {:atom, _, :t}, _]} -> "example_string"
      {:type, _, :list, [inner]} -> [generate_example_value(inner)]
      {:type, _, :map, _} -> %{"key" => "value"}
      _ -> "example_value"
    end
  end

  defp generate_example_data(return_type) do
    case return_type do
      {:type, _, :tuple, [{:atom, _, :ok}, inner]} ->
        generate_example_value(inner)

      {:type, _, :union, types} ->
        ok_type =
          Enum.find(types, fn t -> match?({:type, _, :tuple, [{:atom, _, :ok}, _]}, t) end)

        if ok_type do
          {:type, _, :tuple, [{:atom, _, :ok}, inner]} = ok_type
          generate_example_value(inner)
        else
          %{"result" => "success"}
        end

      _ ->
        %{"result" => "success"}
    end
  end

  # Private Functions - Related Endpoints

  defp find_related_endpoints(endpoint) do
    all_endpoints = Registry.all_endpoints()

    # Find endpoints in same module
    same_module =
      all_endpoints
      |> Enum.filter(&(&1.module == endpoint.module && &1.action_name != endpoint.action_name))
      |> Enum.map(&"/api/v1/#{&1.app_name}/#{&1.action_name}")

    # Find endpoints with similar names
    similar_names =
      all_endpoints
      |> Enum.filter(fn e ->
        e.action_name != endpoint.action_name &&
          (String.contains?(e.action_name, extract_subject(endpoint.action_name)) ||
             String.contains?(endpoint.action_name, extract_subject(e.action_name)))
      end)
      |> Enum.map(&"/api/v1/#{&1.app_name}/#{&1.action_name}")

    (same_module ++ similar_names)
    |> Enum.uniq()
    |> Enum.take(5)
  end

  defp extract_subject(action_name) do
    action_name
    |> String.replace(~r/^(get_|list_|create_|update_|delete_|find_|search_)/, "")
    |> String.split("_")
    |> List.first("")
  end

  # Private Functions - Markdown Generation

  defp doc_to_markdown(doc) do
    """
    ## #{doc.endpoint.http_method |> to_string() |> String.upcase()} /api/v1/#{doc.endpoint.app_name}/#{doc.endpoint.action_name}

    #{doc.summary}

    #{doc.description}

    ### Parameters

    #{format_parameters_markdown(doc.parameter_docs)}

    ### Responses

    #{format_responses_markdown(doc.response_docs)}

    ### Examples

    #{format_examples_markdown(doc.examples)}

    #{format_related_markdown(doc.related_endpoints)}
    """
  end

  defp format_parameters_markdown([]) do
    "_No parameters required._"
  end

  defp format_parameters_markdown(params) do
    params
    |> Enum.map(fn p ->
      required = if p.required, do: "**Required**", else: "_Optional_"

      """
      #### `#{p.name}`

      - **Type**: `#{p.type}`
      - **Status**: #{required}
      #{if p.default, do: "- **Default**: `#{inspect(p.default)}`", else: ""}
      - **Description**: #{p.description}
      #{format_constraints(p.constraints)}
      """
    end)
    |> Enum.join("\n")
  end

  defp format_constraints([]), do: ""

  defp format_constraints(constraints) do
    list = constraints |> Enum.map(&"  - #{&1}") |> Enum.join("\n")
    "- **Constraints**:\n#{list}"
  end

  defp format_responses_markdown(responses) do
    responses
    |> Enum.map(fn r ->
      """
      #### #{r.status} #{r.description}

      #{r.schema_description}

      ```json
      #{Jason.encode!(r.example, pretty: true)}
      ```
      """
    end)
    |> Enum.join("\n")
  end

  defp format_examples_markdown(examples) do
    examples
    |> Enum.map(fn e ->
      """
      #### #{e.title}

      #{e.description}

      **Request**:
      ```json
      #{Jason.encode!(e.request, pretty: true)}
      ```

      **Response**:
      ```json
      #{Jason.encode!(e.response, pretty: true)}
      ```
      """
    end)
    |> Enum.join("\n")
  end

  defp format_related_markdown([]), do: ""

  defp format_related_markdown(endpoints) do
    list = endpoints |> Enum.map(&"- `#{&1}`") |> Enum.join("\n")

    """
    ### Related Endpoints

    #{list}
    """
  end

  # Private Functions - HTML Generation

  defp markdown_to_html(markdown) do
    # Basic markdown to HTML conversion
    # In production, would use a proper markdown parser like Earmark
    markdown
    |> String.replace(~r/^# (.+)$/m, "<h1>\\1</h1>")
    |> String.replace(~r/^## (.+)$/m, "<h2>\\1</h2>")
    |> String.replace(~r/^### (.+)$/m, "<h3>\\1</h3>")
    |> String.replace(~r/^#### (.+)$/m, "<h4>\\1</h4>")
    |> String.replace(~r/\*\*(.+?)\*\*/, "<strong>\\1</strong>")
    |> String.replace(~r/_(.+?)_/, "<em>\\1</em>")
    |> String.replace(~r/`(.+?)`/, "<code>\\1</code>")
    |> String.replace(
      ~r/```json\n([\s\S]+?)\n```/,
      "<pre><code class=\"language-json\">\\1</code></pre>"
    )
    |> String.replace(
      ~r/```elixir\n([\s\S]+?)\n```/,
      "<pre><code class=\"language-elixir\">\\1</code></pre>"
    )
    |> String.replace(~r/^- (.+)$/m, "<li>\\1</li>")
    |> wrap_html()
  end

  defp wrap_html(body) do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Prismatic API Documentation</title>
      <style>
        body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif; max-width: 900px; margin: 0 auto; padding: 20px; }
        code { background: #f4f4f4; padding: 2px 6px; border-radius: 3px; }
        pre { background: #f8f8f8; padding: 16px; border-radius: 6px; overflow-x: auto; }
        h1 { border-bottom: 2px solid #333; padding-bottom: 10px; }
        h2 { color: #2563eb; margin-top: 40px; }
        h3 { color: #4b5563; }
        li { margin: 4px 0; }
      </style>
    </head>
    <body>
    #{body}
    </body>
    </html>
    """
  end

  # Private Functions - API Reference Generation

  defp group_by_app(docs) do
    docs
    |> Enum.group_by(fn {path, _doc} ->
      path |> String.split("/") |> Enum.at(3)
    end)
  end

  defp generate_toc(apps) do
    apps
    |> Enum.sort_by(fn {app, _} -> app end)
    |> Enum.map(fn {app, docs} ->
      "- [#{humanize(app)}](##{app}) (#{map_size(docs)} endpoints)"
    end)
    |> Enum.join("\n")
  end

  defp generate_app_section(app, docs) do
    """
    ## #{humanize(app)} {##{app}}

    #{map_size(docs)} endpoints available.

    #{docs |> Enum.sort_by(fn {path, _} -> path end) |> Enum.map(fn {_path, doc} -> doc_to_markdown(doc) end) |> Enum.join("\n\n---\n\n")}
    """
  end

  # Private Functions - Utilities

  defp truncate(string, max_length) do
    if String.length(string) > max_length do
      String.slice(string, 0, max_length - 3) <> "..."
    else
      string
    end
  end

  defp humanize(string) do
    string
    |> to_string()
    |> String.replace("_", " ")
    |> String.split(" ")
    |> Enum.map(&String.capitalize/1)
    |> Enum.join(" ")
  end

  defp format_type(nil), do: "any()"

  defp format_type({:type, _, name, []}) do
    to_string(name) <> "()"
  end

  defp format_type({:type, _, name, args}) when is_list(args) do
    args_str = args |> Enum.map(&format_type/1) |> Enum.join(", ")
    "#{name}(#{args_str})"
  end

  defp format_type({:remote_type, _, [{:atom, _, mod}, {:atom, _, type}, args]}) do
    if args == [] do
      "#{mod}.#{type}()"
    else
      args_str = args |> Enum.map(&format_type/1) |> Enum.join(", ")
      "#{mod}.#{type}(#{args_str})"
    end
  end

  defp format_type({:user_type, _, name, _}) do
    to_string(name) <> "()"
  end

  defp format_type({:atom, _, value}) do
    inspect(value)
  end

  defp format_type(other) do
    inspect(other)
  end

  defp format_spec_params(nil), do: ""

  defp format_spec_params({:type, _, :fun, [{:type, _, :product, params}, _return]}) do
    params |> Enum.map(&format_type/1) |> Enum.join(", ")
  end

  defp format_spec_params(_), do: ""

  defp format_spec_return(nil), do: "term()"

  defp format_spec_return({:type, _, :fun, [_params, return]}) do
    format_type(return)
  end

  defp format_spec_return(_), do: "term()"
end
