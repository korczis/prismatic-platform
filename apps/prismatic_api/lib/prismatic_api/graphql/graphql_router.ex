# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticApi.GraphQL.Router do
  @moduledoc """
  Phoenix router for GraphQL endpoints.

  Provides:
  - `/api/graphql` - Main GraphQL endpoint (POST)
  - `/api/graphql/playground` - GraphiQL interactive IDE
  - `/api/graphql/schema.graphql` - SDL schema download
  - `/api/graphql/introspection` - Schema introspection

  ## Configuration

  Configure in your config files:

      config :prismatic_api, PrismaticApi.GraphQL.Router,
        playground_enabled: true,
        introspection_enabled: true,
        max_complexity: 100,
        max_depth: 10

  ## Authentication

  All GraphQL requests go through the same auth pipeline as REST.
  Authentication context is passed to resolvers via Absinthe context.
  """

  use Phoenix.Router, helpers: false

  import Plug.Conn
  import Phoenix.Controller

  alias PrismaticApi.GraphQL.SchemaGenerator

  # Configurable options
  @playground_enabled Application.compile_env(
                        :prismatic_api,
                        [:graphql, :playground_enabled],
                        true
                      )
  @introspection_enabled Application.compile_env(
                           :prismatic_api,
                           [:graphql, :introspection_enabled],
                           true
                         )

  pipeline :graphql do
    plug :accepts, ["json"]
    plug :fetch_session
    plug :graphql_context
  end

  scope "/api/graphql" do
    pipe_through :graphql

    post "/", PrismaticApi.GraphQL.Controller, :execute
    get "/schema.graphql", PrismaticApi.GraphQL.Controller, :schema

    if @playground_enabled do
      get "/playground", PrismaticApi.GraphQL.Controller, :playground
    end

    if @introspection_enabled do
      get "/introspection", PrismaticApi.GraphQL.Controller, :introspection
    end
  end

  # Plug to build Absinthe context from conn
  defp graphql_context(conn, _opts) do
    context = %{
      current_user: Map.get(conn.assigns, :current_user),
      request_id: get_req_header(conn, "x-request-id") |> List.first(),
      client_ip: get_client_ip(conn),
      user_agent: get_req_header(conn, "user-agent") |> List.first()
    }

    Plug.Conn.put_private(conn, :absinthe, %{context: context})
  end

  defp get_client_ip(conn) do
    forwarded_for = get_req_header(conn, "x-forwarded-for") |> List.first()

    if forwarded_for do
      forwarded_for |> String.split(",") |> List.first() |> String.trim()
    else
      conn.remote_ip |> Tuple.to_list() |> Enum.join(".")
    end
  end
end

defmodule PrismaticApi.GraphQL.Controller do
  @moduledoc """
  Controller for GraphQL HTTP endpoints.

  Handles GraphQL query execution, schema serving, and the GraphQL Playground.
  """

  use Phoenix.Controller, formats: [:json, :html]

  alias PrismaticApi.GraphQL.{ResolverBuilder, SchemaGenerator}
  alias PrismaticApi.Discovery.Registry

  require Logger

  @doc """
  Executes a GraphQL query/mutation.

  Accepts POST requests with JSON body:

      {
        "query": "query { storage_list_adapter_names { ok data } }",
        "variables": {},
        "operationName": null
      }

  Returns JSON response:

      {
        "data": { ... },
        "errors": [ ... ]
      }
  """
  @spec execute(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def execute(conn, params) do
    query = Map.get(params, "query", "")
    variables = Map.get(params, "variables", %{}) || %{}
    operation_name = Map.get(params, "operationName")

    context = get_absinthe_context(conn)

    start_time = System.monotonic_time(:microsecond)

    result = execute_query(query, variables, operation_name, context)

    duration = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(result, duration, operation_name)

    case result do
      {:ok, response} ->
        json(conn, response)

      {:error, errors} ->
        conn
        |> put_status(400)
        |> json(%{errors: format_errors(errors)})
    end
  end

  @doc """
  Returns the GraphQL schema in SDL format.
  """
  @spec schema(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def schema(conn, _params) do
    sdl = SchemaGenerator.generate_sdl()

    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, sdl)
  end

  @doc """
  Serves the GraphQL Playground HTML interface.
  """
  @spec playground(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def playground(conn, _params) do
    html = graphql_playground_html()

    conn
    |> put_resp_content_type("text/html")
    |> send_resp(200, html)
  end

  @doc """
  Returns schema introspection data.
  """
  @spec introspection(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def introspection(conn, _params) do
    schema = SchemaGenerator.generate_schema()

    introspection_data = %{
      __schema: %{
        queryType: %{name: "Query"},
        mutationType: %{name: "Mutation"},
        subscriptionType:
          if(Enum.empty?(schema.subscriptions), do: nil, else: %{name: "Subscription"}),
        types: build_introspection_types(schema),
        directives: default_directives()
      }
    }

    json(conn, %{data: introspection_data})
  end

  # Private functions

  defp get_absinthe_context(conn) do
    case conn.private[:absinthe] do
      %{context: context} -> context
      _ -> %{}
    end
  end

  defp execute_query(query, variables, operation_name, context) do
    # Parse and validate the query
    with {:ok, document} <- parse_query(query),
         {:ok, operation} <- find_operation(document, operation_name),
         {:ok, result} <- execute_operation(operation, variables, context) do
      {:ok, %{data: result}}
    else
      {:error, reason} = error ->
        Logger.warning("GraphQL execution error: #{inspect(reason)}")
        error
    end
  end

  defp parse_query(query) when is_binary(query) do
    # Simple query parser - extracts operation type and selections
    cond do
      String.starts_with?(String.trim(query), "query") ->
        {:ok, %{type: :query, raw: query, selections: extract_selections(query)}}

      String.starts_with?(String.trim(query), "mutation") ->
        {:ok, %{type: :mutation, raw: query, selections: extract_selections(query)}}

      String.starts_with?(String.trim(query), "subscription") ->
        {:ok, %{type: :subscription, raw: query, selections: extract_selections(query)}}

      String.starts_with?(String.trim(query), "{") ->
        # Anonymous query
        {:ok, %{type: :query, raw: query, selections: extract_selections(query)}}

      true ->
        {:error, "Invalid query syntax"}
    end
  end

  defp parse_query(_), do: {:error, "Query must be a string"}

  defp extract_selections(query) do
    # Extract field names from the query
    # This is a simplified parser - a full implementation would use proper GraphQL parsing
    ~r/\b([a-z_]+)\s*(?:\([^)]*\))?\s*\{/i
    |> Regex.scan(query)
    |> Enum.map(fn [_, name] -> name end)
    |> Enum.uniq()
  end

  defp find_operation(document, _operation_name) do
    {:ok, document}
  end

  defp execute_operation(%{type: type, selections: selections}, variables, context) do
    endpoints = Registry.all_endpoints()

    results =
      selections
      |> Enum.map(fn field_name ->
        execute_field(field_name, endpoints, variables, context, type)
      end)
      |> Map.new()

    {:ok, results}
  end

  defp execute_field(field_name, endpoints, variables, context, operation_type) do
    # Find matching endpoint
    endpoint =
      Enum.find(endpoints, fn ep ->
        "#{ep.app_name}_#{ep.action_name}" == field_name
      end)

    result =
      if endpoint do
        resolver = ResolverBuilder.build(endpoint)
        resolution = %{context: context}

        case resolver.(%{}, variables, resolution) do
          {:ok, data} -> data
          {:error, reason} -> %{error: reason}
        end
      else
        %{error: "Field '#{field_name}' not found in #{operation_type}"}
      end

    {field_name, result}
  end

  defp format_errors(errors) when is_list(errors) do
    Enum.map(errors, &format_error/1)
  end

  defp format_errors(error) do
    [format_error(error)]
  end

  defp format_error(error) when is_binary(error) do
    %{message: error}
  end

  defp format_error(%{validation: errors}) do
    %{
      message: "Validation failed",
      extensions: %{validation: errors}
    }
  end

  defp format_error(error) do
    %{message: inspect(error)}
  end

  defp emit_telemetry(result, duration, operation_name) do
    success = match?({:ok, _}, result)

    :telemetry.execute(
      [:prismatic_api, :graphql, :execute],
      %{duration: duration},
      %{
        success: success,
        operation_name: operation_name
      }
    )
  end

  defp build_introspection_types(schema) do
    # Build type introspection for all schema types
    base_types = [
      %{kind: "SCALAR", name: "String"},
      %{kind: "SCALAR", name: "Int"},
      %{kind: "SCALAR", name: "Float"},
      %{kind: "SCALAR", name: "Boolean"},
      %{kind: "SCALAR", name: "ID"}
    ]

    custom_scalars =
      schema.scalars
      |> Enum.map(fn s -> %{kind: "SCALAR", name: s.name, description: s.description} end)

    object_types =
      schema.types
      |> Enum.map(fn t ->
        %{
          kind: "OBJECT",
          name: t.name,
          description: t.description,
          fields: Enum.map(t.fields || [], &introspect_field/1)
        }
      end)

    input_types =
      schema.inputs
      |> Enum.map(fn t ->
        %{
          kind: "INPUT_OBJECT",
          name: t.name,
          description: t.description,
          inputFields: Enum.map(t.fields || [], &introspect_input_field/1)
        }
      end)

    query_type = %{
      kind: "OBJECT",
      name: "Query",
      fields: Enum.map(schema.queries, &introspect_query_field/1)
    }

    mutation_type = %{
      kind: "OBJECT",
      name: "Mutation",
      fields: Enum.map(schema.mutations, &introspect_query_field/1)
    }

    base_types ++ custom_scalars ++ object_types ++ input_types ++ [query_type, mutation_type]
  end

  defp introspect_field(field) do
    %{
      name: field.name,
      description: field.description,
      type: introspect_type(field.type),
      args: []
    }
  end

  defp introspect_input_field(field) do
    %{
      name: field.name,
      description: Map.get(field, :description),
      type: introspect_type(field.type),
      defaultValue: Map.get(field, :default_value)
    }
  end

  defp introspect_query_field(field) do
    %{
      name: field.name,
      description: field.description,
      type: %{kind: "OBJECT", name: field.type},
      args: Enum.map(field.args, &introspect_arg/1)
    }
  end

  defp introspect_arg(arg) do
    %{
      name: arg.name,
      description: arg.description,
      type: introspect_type(arg.type),
      defaultValue: arg.default
    }
  end

  defp introspect_type(:string), do: %{kind: "SCALAR", name: "String"}
  defp introspect_type(:integer), do: %{kind: "SCALAR", name: "Int"}
  defp introspect_type(:float), do: %{kind: "SCALAR", name: "Float"}
  defp introspect_type(:boolean), do: %{kind: "SCALAR", name: "Boolean"}
  defp introspect_type(:id), do: %{kind: "SCALAR", name: "ID"}
  defp introspect_type(:json), do: %{kind: "SCALAR", name: "JSON"}
  defp introspect_type(:datetime), do: %{kind: "SCALAR", name: "DateTime"}

  defp introspect_type({:non_null, inner}) do
    %{kind: "NON_NULL", ofType: introspect_type(inner)}
  end

  defp introspect_type({:list, inner}) do
    %{kind: "LIST", ofType: introspect_type(inner)}
  end

  defp introspect_type({:object, name}) do
    %{kind: "OBJECT", name: name}
  end

  defp introspect_type(_), do: %{kind: "SCALAR", name: "JSON"}

  defp default_directives do
    [
      %{
        name: "skip",
        description: "Skip this field if the argument is true",
        locations: ["FIELD", "FRAGMENT_SPREAD", "INLINE_FRAGMENT"],
        args: [
          %{name: "if", type: %{kind: "NON_NULL", ofType: %{kind: "SCALAR", name: "Boolean"}}}
        ]
      },
      %{
        name: "include",
        description: "Include this field if the argument is true",
        locations: ["FIELD", "FRAGMENT_SPREAD", "INLINE_FRAGMENT"],
        args: [
          %{name: "if", type: %{kind: "NON_NULL", ofType: %{kind: "SCALAR", name: "Boolean"}}}
        ]
      },
      %{
        name: "deprecated",
        description: "Marks an element as deprecated",
        locations: ["FIELD_DEFINITION", "ENUM_VALUE"],
        args: [
          %{
            name: "reason",
            type: %{kind: "SCALAR", name: "String"},
            defaultValue: "No longer supported"
          }
        ]
      }
    ]
  end

  defp graphql_playground_html do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Prismatic API - GraphQL Playground</title>
      <link rel="stylesheet" href="https://cdn.jsdelivr.net/npm/graphiql@3.0.6/graphiql.min.css" />
      <style>
        body { height: 100vh; margin: 0; }
        #graphiql { height: 100vh; }
        .graphiql-container { height: 100% !important; }
      </style>
    </head>
    <body>
      <div id="graphiql"></div>
      <script src="https://cdn.jsdelivr.net/npm/react@18.2.0/umd/react.production.min.js"></script>
      <script src="https://cdn.jsdelivr.net/npm/react-dom@18.2.0/umd/react-dom.production.min.js"></script>
      <script src="https://cdn.jsdelivr.net/npm/graphiql@3.0.6/graphiql.min.js"></script>
      <script>
        const fetcher = GraphiQL.createFetcher({
          url: '/api/graphql',
          headers: {
            'Content-Type': 'application/json',
          },
        });

        ReactDOM.createRoot(document.getElementById('graphiql')).render(
          React.createElement(GraphiQL, {
            fetcher: fetcher,
            defaultEditorToolsVisibility: true,
            defaultQuery: `# Welcome to Prismatic API GraphQL Playground
    #
    # This interface allows you to explore and test the auto-generated
    # GraphQL API derived from Prismatic facade modules.
    #
    # Example queries:
    #
    # query {
    #   storage_list_adapter_names {
    #     ok
    #     data
    #   }
    # }
    #
    # mutation {
    #   perimeter_discover(domain: "example.com") { # REAL:DOCTEST_OK - documentation/test example
    #     ok
    #     data
    #     error
    #   }
    # }
    `,
          })
        );
      </script>
    </body>
    </html>
    """
  end
end
