defmodule PrismaticWeb.GraphQL.Intelligence.Controller do
  @moduledoc """
  HTTP controller for the Intelligence GraphQL API.

  Serves the following endpoints:

  | Method | Path | Purpose |
  |--------|------|---------|
  | POST | `/graphql/intelligence` | Execute GraphQL queries |
  | GET | `/graphql/intelligence/schema` | Download SDL schema |
  | GET | `/graphql/intelligence/playground` | Interactive GraphQL IDE |
  | GET | `/graphql/intelligence/subscriptions` | List available subscriptions |

  ## Query Execution

  Accepts standard GraphQL POST bodies:

  ```json
  {
    "query": "{ intelligenceOverview { systemHealthScore activeAlertsCount } }",
    "variables": {},
    "operationName": null
  }
  ```

  ## Error Format

  Errors follow the GraphQL specification:

  ```json
  {
    "errors": [
      {
        "message": "Error description",
        "path": ["fieldName"],
        "extensions": { "code": "SYSTEM_UNAVAILABLE" }
      }
    ]
  }
  ```
  """

  use Phoenix.Controller, formats: [:json, :html]

  alias PrismaticWeb.GraphQL.Intelligence.Schema
  alias PrismaticWeb.GraphQL.Intelligence.Subscriptions

  require Logger

  @doc """
  Executes a GraphQL query against the Intelligence schema.
  """
  @spec execute(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def execute(conn, params) do
    query = Map.get(params, "query", "")
    variables = Map.get(params, "variables", %{}) || %{}
    operation_name = Map.get(params, "operationName")

    start_time = System.monotonic_time(:microsecond)

    context = build_context(conn)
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
  Returns the Intelligence GraphQL schema in SDL format.
  """
  @spec schema(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def schema(conn, _params) do
    sdl = Schema.to_sdl()

    conn
    |> put_resp_content_type("text/plain")
    |> send_resp(200, sdl)
  end

  @doc """
  Serves the GraphQL Playground for the Intelligence API.
  """
  @spec playground(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def playground(conn, _params) do
    html = playground_html()

    conn
    |> put_resp_content_type("text/html")
    |> send_resp(200, html)
  end

  @doc """
  Lists available subscription fields.
  """
  @spec subscriptions(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def subscriptions(conn, _params) do
    subs = Subscriptions.available_subscriptions()
    json(conn, %{subscriptions: subs})
  end

  # ==========================================================================
  # Private - Query Execution
  # ==========================================================================

  @spec execute_query(String.t(), map(), String.t() | nil, map()) ::
          {:ok, map()} | {:error, term()}
  defp execute_query(query, variables, _operation_name, context) do
    with {:ok, document} <- parse_query(query),
         {:ok, results} <- execute_selections(document.selections, variables, context) do
      {:ok, %{data: results}}
    else
      {:error, reason} when is_binary(reason) ->
        {:error, reason}

      {:error, reason} ->
        {:error, inspect(reason)}
    end
  end

  @spec parse_query(String.t()) :: {:ok, map()} | {:error, String.t()}
  defp parse_query(query) when is_binary(query) do
    trimmed = String.trim(query)

    cond do
      String.starts_with?(trimmed, "query") or String.starts_with?(trimmed, "{") ->
        selections = extract_field_selections(trimmed)
        {:ok, %{type: :query, selections: selections}}

      String.starts_with?(trimmed, "subscription") ->
        selections = extract_field_selections(trimmed)
        {:ok, %{type: :subscription, selections: selections}}

      true ->
        {:error, "Invalid query syntax. Expected query or subscription operation."}
    end
  end

  defp parse_query(_), do: {:error, "Query must be a string"}

  @spec extract_field_selections(String.t()) :: [map()]
  defp extract_field_selections(query) do
    # Extract top-level field selections with their arguments
    # Matches: fieldName or fieldName(arg: value) or fieldName { ... }
    ~r/\b([a-zA-Z_][a-zA-Z0-9_]*)\s*(?:\(([^)]*)\))?\s*(?:\{([^}]*)\})?/
    |> Regex.scan(query)
    |> Enum.map(fn
      [_, name] ->
        %{name: name, args: %{}, sub_fields: []}

      [_, name, args_str] ->
        %{name: name, args: parse_args(args_str), sub_fields: []}

      [_, name, args_str, fields_str] ->
        %{name: name, args: parse_args(args_str), sub_fields: extract_sub_fields(fields_str)}
    end)
    |> Enum.reject(fn sel ->
      # Remove operation keywords and common non-field names
      sel.name in ~w(query mutation subscription)
    end)
    |> Enum.uniq_by(& &1.name)
  end

  @spec execute_selections([map()], map(), map()) :: {:ok, map()} | {:error, String.t()}
  defp execute_selections(selections, variables, context) do
    resolution = %{context: context, variables: variables}

    results =
      Map.new(selections, fn selection ->
        args = merge_variables(selection.args, variables)

        case Schema.resolve_query(selection.name, args, resolution) do
          {:ok, data} ->
            {selection.name, data}

          {:error, reason} ->
            {selection.name, %{"__error" => reason}}
        end
      end)

    {:ok, results}
  end

  # ==========================================================================
  # Private - Parsing Helpers
  # ==========================================================================

  @spec parse_args(String.t() | nil) :: map()
  defp parse_args(nil), do: %{}
  defp parse_args(""), do: %{}

  defp parse_args(args_str) do
    args_str
    |> String.split(",")
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(String.length(&1) > 0))
    |> Enum.reduce(%{}, fn arg_pair, acc ->
      case String.split(arg_pair, ":", parts: 2) do
        [key, value] ->
          Map.put(acc, String.trim(key), parse_value(String.trim(value)))

        _ ->
          acc
      end
    end)
  end

  @spec parse_value(String.t()) :: term()
  defp parse_value("\"" <> rest) do
    String.trim_trailing(rest, "\"")
  end

  defp parse_value("true"), do: true
  defp parse_value("false"), do: false
  defp parse_value("null"), do: nil

  defp parse_value(str) do
    case Integer.parse(str) do
      {int, ""} ->
        int

      _ ->
        case Float.parse(str) do
          {float, ""} -> float
          _ -> str
        end
    end
  end

  @spec extract_sub_fields(String.t() | nil) :: [String.t()]
  defp extract_sub_fields(nil), do: []
  defp extract_sub_fields(""), do: []

  defp extract_sub_fields(fields_str) do
    fields_str
    |> String.split(~r/\s+/)
    |> Enum.map(&String.trim/1)
    |> Enum.filter(&(String.length(&1) > 0))
  end

  @spec merge_variables(map(), map()) :: map()
  defp merge_variables(args, variables) when map_size(variables) > 0 do
    Map.merge(args, variables)
  end

  defp merge_variables(args, _), do: args

  # ==========================================================================
  # Private - Context and Telemetry
  # ==========================================================================

  @spec build_context(Plug.Conn.t()) :: map()
  defp build_context(conn) do
    %{
      current_user: Map.get(conn.assigns, :current_user),
      request_id: conn |> Plug.Conn.get_req_header("x-request-id") |> List.first(),
      remote_ip: conn.remote_ip |> Tuple.to_list() |> Enum.join(".")
    }
  end

  @spec emit_telemetry({:ok, term()} | {:error, term()}, non_neg_integer(), String.t() | nil) ::
          :ok
  defp emit_telemetry(result, duration, operation_name) do
    success = match?({:ok, _}, result)

    :telemetry.execute(
      [:prismatic_web, :graphql, :intelligence, :execute],
      %{duration: duration},
      %{success: success, operation_name: operation_name}
    )
  end

  # ==========================================================================
  # Private - Error Formatting
  # ==========================================================================

  @spec format_errors(term()) :: [map()]
  defp format_errors(errors) when is_list(errors) do
    Enum.map(errors, &format_single_error/1)
  end

  defp format_errors(error), do: [format_single_error(error)]

  @spec format_single_error(term()) :: map()
  defp format_single_error(error) when is_binary(error) do
    %{message: error}
  end

  defp format_single_error(error) when is_map(error) do
    error
  end

  defp format_single_error(error) do
    %{message: inspect(error)}
  end

  # ==========================================================================
  # Private - Playground HTML
  # ==========================================================================

  @spec playground_html() :: String.t()
  defp playground_html do
    """
    <!DOCTYPE html>
    <html lang="en">
    <head>
      <meta charset="UTF-8">
      <meta name="viewport" content="width=device-width, initial-scale=1.0">
      <title>Prismatic Intelligence - GraphQL Playground</title>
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
          url: '/graphql/intelligence',
          headers: { 'Content-Type': 'application/json' },
        });

        ReactDOM.createRoot(document.getElementById('graphiql')).render(
          React.createElement(GraphiQL, {
            fetcher: fetcher,
            defaultEditorToolsVisibility: true,
            defaultQuery: `# Prismatic Intelligence GraphQL API
    #
    # Query all intelligence systems at once:
    #
    # query {
    #   intelligenceOverview {
    #     systemHealthScore
    #     activeAlertsCount
    #     qualityPrediction {
    #       currentAlertLevel
    #       predictions {
    #         horizon
    #         predictedScore
    #         alertLevel
    #         trend
    #       }
    #     }
    #     qualityGuardian {
    #       qualityScore
    #       enforcementLevel
    #       trendDirection
    #     }
    #     selfHealing {
    #       healthLevel
    #       healthScore
    #       healingMode
    #     }
    #     failureEngine {
    #       eventCount
    #       patternCount
    #     }
    #   }
    # }
    #
    # Or query individual systems:
    #
    query QualityPredictions {
      qualityPredictions {
        horizon
        predictedScore
        alertLevel
        trend
        confidenceIntervals {
          lower
          upper
          confidence
        }
        recommendations {
          type
          priority
          message
        }
      }
    }
    `,
          })
        );
      </script>
    </body>
    </html>
    """
  end
end
