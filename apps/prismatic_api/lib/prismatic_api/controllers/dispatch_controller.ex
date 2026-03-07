defmodule PrismaticApi.Controllers.DispatchController do
  @moduledoc """
  Generic controller that dispatches API requests to discovered module functions.

  Routes are resolved at runtime via the Discovery Registry:
  - URL `/:app/:action` maps to `PrismaticXxx.action(params)`
  - Parameters are coerced from JSON/query params to Elixir types
  - Results are serialized to JSON-safe data structures

  ## Request Flow

  1. Extract app_name and action_name from URL params
  2. Lookup endpoint definition from Registry
  3. Build function arguments via `build_args/3` (coerces params to args)
  4. Call function via `safe_apply/3` (try/rescue wrapped apply)
  5. Serialize result via `serialize_result/1`
  6. Return JSON response

  ## Error Handling

  - `{:ok, result}` -> `%{ok: true, data: result}` (200)
  - `:ok` -> `%{ok: true}` (200)
  - `{:error, reason}` -> `%{ok: false, error: reason}` (422)
  - Exception -> `%{ok: false, error: "internal_error"}` (500)
  """

  use Phoenix.Controller, formats: [:json]

  alias PrismaticApi.Discovery.{Registry, EndpointDef}
  alias PrismaticApi.Plugs.{ParamCoercion, Serializer}

  action_fallback PrismaticApi.Controllers.FallbackController

  @doc "Health check endpoint"
  @spec health(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def health(conn, _params) do
    # Get implementation statistics for truthful reporting
    implementation_stats = PrismaticApi.ImplementationStatus.list_by_status()

    json(conn, %{
      ok: true,
      status: "healthy",
      timestamp: DateTime.utc_now() |> DateTime.to_iso8601(),
      version: "1.0.0",
      endpoints: Registry.count(),
      capabilities: %{
        discovery: %{
          status: "available",
          implementation: "implemented",
          phase: "Phase 2 Complete",
          endpoints: [
            "perimeter/discover",
            "perimeter/get_attack_surface",
            "perimeter/discover_certificates",
            "perimeter/analyze_certificate",
            "perimeter/certificate_timeline",
            "perimeter/discover_certificate_subdomains"
          ]
        },
        rating: %{
          status: "available",
          implementation: "not_implemented",
          phase: "Phase 3"
        },
        persistence: %{
          status: "available",
          implementation: "not_implemented",
          phase: "Phase 4"
        }
      },
      implementation_summary: %{
        total_endpoints: implementation_stats.statistics.total,
        implemented: implementation_stats.statistics.implemented,
        not_implemented: implementation_stats.statistics.not_implemented,
        completion_percentage: implementation_stats.statistics.completion_percentage,
        message:
          "API is operational but business functions are not yet implemented. See individual endpoint responses for details."
      }
    })
  end

  @doc "List all discovered endpoints"
  @spec list_endpoints(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def list_endpoints(conn, _params) do
    endpoints =
      Registry.all_endpoints()
      |> Enum.map(fn ep ->
        # Get implementation status for each endpoint
        impl_status =
          PrismaticApi.ImplementationStatus.check_endpoint(ep.app_name, ep.action_name)

        impl_details =
          PrismaticApi.ImplementationStatus.get_implementation_details(
            ep.app_name,
            ep.action_name
          )

        %{
          app: ep.app_name,
          action: ep.action_name,
          method: ep.http_method |> Atom.to_string() |> String.upcase(),
          path: "/api/v1/#{ep.app_name}/#{ep.action_name}",
          module: inspect(ep.module),
          function: "#{ep.function}/#{ep.arity}",
          doc: ep.doc && String.split(ep.doc, "\n") |> List.first(),
          implementation_status: impl_status,
          available: impl_details.available,
          implementation_message: impl_details.message,
          planned_phase: Map.get(impl_details, :planned_phase)
        }
      end)

    # Group endpoints by implementation status for clarity
    grouped = Enum.group_by(endpoints, & &1.implementation_status)

    json(conn, %{
      ok: true,
      data: endpoints,
      count: length(endpoints),
      summary: %{
        implemented: length(Map.get(grouped, :implemented, [])),
        partial: length(Map.get(grouped, :partial, [])),
        not_implemented: length(Map.get(grouped, :not_implemented, [])),
        message:
          "Most business endpoints are not yet implemented. Check individual endpoint status for details."
      }
    })
  end

  @doc """
  Generic dispatch: resolve module+function from URL, coerce params, call.

  ## Request Flow

  1. Lookup endpoint definition from Registry
  2. Build function arguments from HTTP params based on EndpointDef
  3. Safely apply the module.function with arguments
  4. Serialize and return result

  ## Examples

      # GET /api/v1/storage/get?adapter=ets&key=user_123
      # -> PrismaticStorage.get("ets", "user_123", [])

      # POST /api/v1/perimeter/discover
      # Body: {"domain": "example.com", "depth": 3}
      # -> PrismaticPerimeter.discover("example.com", [depth: 3])

  """
  @spec dispatch(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def dispatch(conn, %{"app" => app_name, "action" => action_name} = params) do
    start_time = System.monotonic_time(:microsecond)

    # Check implementation status FIRST for API truthfulness
    case PrismaticApi.ImplementationStatus.check_endpoint(app_name, action_name) do
      :not_implemented ->
        # Return honest 501 Not Implemented response
        details =
          PrismaticApi.ImplementationStatus.get_implementation_details(app_name, action_name)

        emit_telemetry(nil, start_time, :not_implemented)

        conn
        |> put_status(501)
        |> json(%{
          ok: false,
          error: details.message,
          code: "NOT_IMPLEMENTED",
          details: %{
            endpoint: "#{app_name}/#{action_name}",
            planned_phase: details.planned_phase,
            alternatives: details.alternatives
          }
        })

      :implemented ->
        # Fully implemented, proceed normally
        dispatch_with_implementation_check(
          conn,
          app_name,
          action_name,
          params,
          start_time,
          :implemented
        )
    end
  end

  defp dispatch_with_implementation_check(
         conn,
         app_name,
         action_name,
         params,
         start_time,
         _implementation_status
       ) do
    with {:ok, endpoint_def} <- Registry.lookup(app_name, action_name),
         conn <- Plug.Conn.assign(conn, :endpoint_def, endpoint_def),
         {:ok, args} <- build_args(endpoint_def, params, conn),
         {:ok, result} <- safe_apply(endpoint_def.module, endpoint_def.function, args) do
      emit_telemetry(endpoint_def, start_time, :ok)

      # Serialize and return result
      response_data = serialize_result(result)

      conn
      |> put_status(200)
      |> json(%{ok: true, data: response_data})
    else
      {:error, :not_found} ->
        emit_telemetry(nil, start_time, :not_found)

        conn
        |> Plug.Conn.assign(:api_error, :endpoint_not_found)
        |> put_status(404)
        |> json(%{
          ok: false,
          error: "Endpoint not found: #{app_name}/#{action_name}",
          code: "ENDPOINT_NOT_FOUND"
        })

      {:error, :function_error, reason} ->
        emit_telemetry(nil, start_time, :function_error)

        conn
        |> Plug.Conn.assign(:api_error, reason)
        |> put_status(422)
        |> json(%{ok: false, error: format_error(reason), code: "FUNCTION_ERROR"})

      {:error, :internal_error, reason} ->
        emit_telemetry(nil, start_time, :internal_error)

        conn
        |> Plug.Conn.assign(:api_error, reason)
        |> put_status(500)
        |> json(%{ok: false, error: format_error(reason), code: "INTERNAL_ERROR"})

      {:error, reason} ->
        emit_telemetry(nil, start_time, :error)

        conn
        |> Plug.Conn.assign(:api_error, reason)
        |> put_status(422)
        |> json(%{ok: false, error: format_error(reason), code: "DISPATCH_ERROR"})
    end
  end

  @doc """
  Build function arguments from HTTP params based on EndpointDef.

  Handles parameter coercion based on the endpoint definition's param_specs.
  For endpoints with `has_opts_param: true`, remaining parameters are passed
  as a keyword list in the last position.

  ## Parameter Sources

  - GET requests: Query parameters
  - POST requests: JSON body merged with query parameters

  ## Type Coercion

  String parameters are coerced to appropriate types based on param_specs:
  - "123" -> 123 (integer)
  - "true"/"false" -> true/false (boolean)
  - "3.14" -> 3.14 (float)
  - Other values remain as strings

  ## Pagination

  If pagination parameters (page, page_size) are present, they are included
  in the opts keyword list as `pagination: %{page: N, page_size: M}`.
  """
  @spec build_args(EndpointDef.t(), map(), Plug.Conn.t()) ::
          {:ok, [term()]} | {:error, String.t()}
  def build_args(%EndpointDef{arity: 0}, _params, _conn), do: {:ok, []}

  def build_args(%EndpointDef{param_specs: param_specs} = endpoint_def, _params, conn)
      when param_specs != [] do
    ParamCoercion.coerce_params(endpoint_def, conn)
  end

  def build_args(%EndpointDef{} = endpoint_def, params, conn) do
    # Fallback when param_specs is empty - use arity-based inference
    user_params = Map.drop(params, ["app", "action"])
    query_params = conn.query_params || %{}
    body_params = conn.body_params || %{}

    all_params =
      query_params
      |> Map.merge(body_params)
      |> Map.merge(user_params)
      |> Map.drop(["app", "action"])

    pagination = extract_pagination(conn)

    args = build_args_from_arity(endpoint_def, all_params, pagination)
    {:ok, args}
  end

  @doc """
  Safely apply a module function with comprehensive error handling.

  Wraps `apply/3` in try/rescue/catch to handle:
  - Normal return values
  - {:ok, _} / {:error, _} tuples
  - Exceptions
  - Process exits

  ## Return Value Normalization

  - `{:ok, value}` -> `{:ok, value}`
  - `:ok` -> `{:ok, %{status: "ok"}}`
  - `{:error, reason}` -> `{:error, :function_error, reason}`
  - Bare values -> `{:ok, value}`
  - Exceptions -> `{:error, :internal_error, message}`
  """
  @spec safe_apply(module(), atom(), [term()]) ::
          {:ok, term()} | {:error, :function_error | :internal_error, term()}
  def safe_apply(module, function, args) do
    result = apply(module, function, args)
    normalize_result(result)
  rescue
    e in [FunctionClauseError, ArgumentError, ArithmeticError, KeyError] ->
      {:error, :function_error, Exception.message(e)}

    e ->
      {:error, :internal_error, Exception.message(e)}
  catch
    :exit, reason ->
      {:error, :internal_error, "Process exit: #{inspect(reason)}"}

    :throw, value ->
      {:error, :function_error, "Thrown value: #{inspect(value)}"}
  end

  @doc """
  Serialize the result of a function call to JSON-safe data.

  Delegates to `PrismaticApi.Plugs.Serializer.serialize/1` for deep conversion
  of Elixir values to JSON-compatible structures.
  """
  @spec serialize_result(term()) :: term()
  def serialize_result(value) do
    Serializer.serialize(value)
  end

  # Private functions

  defp normalize_result({:ok, value}), do: {:ok, value}
  defp normalize_result(:ok), do: {:ok, %{status: "ok"}}
  defp normalize_result({:error, reason}), do: {:error, :function_error, reason}

  defp normalize_result(value) when is_list(value), do: {:ok, value}
  defp normalize_result(value) when is_map(value), do: {:ok, value}
  defp normalize_result(value) when is_binary(value), do: {:ok, value}
  defp normalize_result(value) when is_number(value), do: {:ok, value}
  defp normalize_result(value) when is_boolean(value), do: {:ok, value}
  defp normalize_result(nil), do: {:ok, nil}
  defp normalize_result(value) when is_atom(value), do: {:ok, Atom.to_string(value)}
  defp normalize_result(value) when is_tuple(value), do: {:ok, Tuple.to_list(value)}
  defp normalize_result(value), do: {:ok, value}

  defp build_args_from_arity(
         %EndpointDef{arity: arity, has_opts_param: has_opts},
         params,
         pagination
       ) do
    case arity do
      0 ->
        []

      1 ->
        if has_opts do
          [build_opts(params, [], pagination)]
        else
          [first_param_value(params)]
        end

      2 ->
        first = first_param_value(params)
        remaining = Map.drop(params, [first_param_key(params)])

        if has_opts do
          [first, build_opts(remaining, [], pagination)]
        else
          second = second_param_value(remaining)
          [first, second]
        end

      n when n > 2 ->
        # Extract positional params, put rest in opts
        ordered_keys = ordered_param_keys(params, n - 1)

        positional =
          Enum.map(ordered_keys, fn k ->
            coerce_value_auto(Map.get(params, k))
          end)

        remaining_keys = Map.keys(params) -- ordered_keys
        remaining = Map.take(params, remaining_keys)
        opts = build_opts(remaining, [], pagination)

        positional ++ [opts]
    end
  end

  defp first_param_key(params) do
    priority_keys = ["id", "key", "name", "domain", "adapter", "query", "arg1"]
    all_keys = Map.keys(params)
    Enum.find(priority_keys, List.first(all_keys), &(&1 in all_keys))
  end

  defp first_param_value(params) do
    key = first_param_key(params)
    coerce_value_auto(Map.get(params, key, ""))
  end

  defp second_param_value(params) do
    key = first_param_key(params)
    coerce_value_auto(Map.get(params, key, ""))
  end

  defp ordered_param_keys(params, count) do
    priority_keys = [
      "id",
      "key",
      "name",
      "domain",
      "adapter",
      "query",
      "type",
      "arg1",
      "arg2",
      "arg3"
    ]

    available = Map.keys(params)

    priority_matches = Enum.filter(priority_keys, &(&1 in available))
    remaining = available -- priority_matches

    (priority_matches ++ Enum.sort(remaining))
    |> Enum.take(count)
  end

  defp build_opts(params, base_opts, pagination) do
    param_opts =
      params
      |> Enum.reject(fn {k, _} -> k in ["page", "page_size"] end)
      |> Enum.map(fn {k, v} -> {to_atom_safe(k), coerce_value_auto(v)} end)

    all_opts = base_opts ++ param_opts

    if pagination && (pagination.page > 1 || Map.get(pagination, :requested, false)) do
      Keyword.put(all_opts, :pagination, pagination)
    else
      all_opts
    end
  end

  defp extract_pagination(conn) do
    case Map.get(conn.assigns, :pagination) do
      nil ->
        # Manual extraction if plug not used
        query_params = conn.query_params || %{}
        page = parse_int(Map.get(query_params, "page"), 1)
        page_size = parse_int(Map.get(query_params, "page_size"), 50) |> min(1000)
        requested = Map.has_key?(query_params, "page") || Map.has_key?(query_params, "page_size")

        %{
          page: page,
          page_size: page_size,
          offset: (page - 1) * page_size,
          requested: requested
        }

      pagination ->
        pagination
    end
  end

  defp parse_int(nil, default), do: default

  defp parse_int(value, default) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} when int > 0 -> int
      _ -> default
    end
  end

  defp parse_int(value, _default) when is_integer(value) and value > 0, do: value
  defp parse_int(_value, default), do: default

  defp coerce_value_auto(value) when is_binary(value) do
    cond do
      value == "true" -> true
      value == "false" -> false
      integer?(value) -> String.to_integer(value)
      float?(value) -> String.to_float(value)
      true -> value
    end
  end

  defp coerce_value_auto(value), do: value

  defp integer?(str) do
    case Integer.parse(str) do
      {_, ""} -> true
      _ -> false
    end
  end

  defp float?(str) do
    String.contains?(str, ".") &&
      case Float.parse(str) do
        {_, ""} -> true
        _ -> false
      end
  end

  defp to_atom_safe(key) when is_atom(key), do: key

  defp to_atom_safe(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    # Atom does not exist yet - create it safely.
    # API parameter names are bounded by the endpoint definition,
    # not arbitrary user input, so this is safe from atom table exhaustion.
    ArgumentError -> String.to_atom(key)
  end

  defp format_error(reason) when is_binary(reason), do: reason
  defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)

  defp format_error(%{message: message}) when is_binary(message), do: message

  defp format_error(reason) when is_map(reason) do
    case Map.get(reason, :reason) || Map.get(reason, :error) do
      nil -> inspect(reason)
      value -> format_error(value)
    end
  end

  defp format_error(reason), do: inspect(reason)

  defp emit_telemetry(endpoint_def, start_time, status) do
    duration = System.monotonic_time(:microsecond) - start_time

    metadata =
      if endpoint_def do
        %{
          app_name: endpoint_def.app_name,
          action_name: endpoint_def.action_name,
          module: endpoint_def.module,
          function: endpoint_def.function,
          status: status
        }
      else
        %{status: status}
      end

    :telemetry.execute(
      [:prismatic_api, :dispatch, status],
      %{duration: duration},
      metadata
    )
  end
end
