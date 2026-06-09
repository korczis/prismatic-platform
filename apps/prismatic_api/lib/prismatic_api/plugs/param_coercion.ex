# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticApi.Plugs.ParamCoercion do
  @moduledoc """
  Plug for extracting and coercing HTTP parameters based on EndpointDef param_specs.

  Handles:
  - Query parameters for GET requests
  - JSON body for POST requests
  - Type coercion from strings to appropriate Elixir types
  - Last parameter = opts \\\\ [] gets remaining params as keyword list
  """

  @behaviour Plug

  alias PrismaticApi.Discovery.{EndpointDef, Registry}

  require Logger

  @type coercion_result :: {:ok, [term()]} | {:error, String.t()}

  @impl true
  @spec init(keyword()) :: keyword()
  def init(opts), do: opts

  @impl true
  @spec call(Plug.Conn.t(), keyword()) :: Plug.Conn.t()
  def call(conn, _opts) do
    case extract_endpoint_info(conn) do
      {:ok, endpoint_def} ->
        case coerce_params(endpoint_def, conn) do
          {:ok, args} ->
            conn
            |> Plug.Conn.assign(:coerced_args, args)
            |> Plug.Conn.assign(:endpoint_def, endpoint_def)

          {:error, reason} ->
            conn
            |> Plug.Conn.put_status(422)
            |> Phoenix.Controller.json(%{ok: false, error: reason})
            |> Plug.Conn.halt()
        end

      {:error, :not_found} ->
        conn
    end
  end

  @doc """
  Coerce HTTP parameters to function arguments based on EndpointDef.

  ## Examples

      iex> coerce_params(endpoint_def, conn)
      {:ok, ["example.com", [depth: 3]]} # REAL:DOCTEST_OK - documentation/test example

  """
  @spec coerce_params(EndpointDef.t(), Plug.Conn.t()) :: coercion_result()
  def coerce_params(%EndpointDef{} = endpoint_def, conn) do
    raw_params = extract_raw_params(conn, endpoint_def.http_method)
    build_function_args(endpoint_def, raw_params)
  end

  @doc """
  Extract raw parameters from the connection based on HTTP method.
  """
  @spec extract_raw_params(Plug.Conn.t(), :get | :post) :: map()
  def extract_raw_params(conn, :get) do
    conn.query_params || %{}
  end

  def extract_raw_params(conn, :post) do
    body_params = conn.body_params || %{}
    query_params = conn.query_params || %{}
    Map.merge(query_params, body_params)
  end

  @doc """
  Build function arguments list from parameters based on EndpointDef.
  """
  @spec build_function_args(EndpointDef.t(), map()) :: coercion_result()
  def build_function_args(%EndpointDef{arity: 0}, _params), do: {:ok, []}

  def build_function_args(%EndpointDef{param_specs: []} = endpoint_def, params) do
    # No param_specs defined, fall back to arity-based inference
    build_args_from_arity(endpoint_def, params)
  end

  def build_function_args(
        %EndpointDef{param_specs: param_specs, has_opts_param: has_opts},
        params
      ) do
    {regular_params, opts_param} = split_params(param_specs, has_opts)

    with {:ok, regular_args} <- coerce_regular_params(regular_params, params),
         {:ok, opts_arg} <- build_opts_param(opts_param, params, regular_params) do
      if has_opts do
        {:ok, regular_args ++ [opts_arg]}
      else
        {:ok, regular_args}
      end
    end
  end

  # Private functions

  defp extract_endpoint_info(conn) do
    app = conn.path_params["app"] || conn.params["app"]
    action = conn.path_params["action"] || conn.params["action"]

    if app && action do
      Registry.lookup(app, action)
    else
      {:error, :not_found}
    end
  end

  defp split_params(param_specs, true) do
    {regular, [opts]} = Enum.split(param_specs, -1)
    {regular, opts}
  end

  defp split_params(param_specs, false) do
    {param_specs, nil}
  end

  defp coerce_regular_params(param_specs, params) do
    results =
      Enum.map(param_specs, fn spec ->
        param_name = Atom.to_string(spec.name)
        raw_value = Map.get(params, param_name) || Map.get(params, spec.name)
        coerce_value(raw_value, spec)
      end)

    errors = Enum.filter(results, &match?({:error, _}, &1))

    if Enum.empty?(errors) do
      {:ok, Enum.map(results, fn {:ok, v} -> v end)}
    else
      {:error, "Parameter coercion failed: #{inspect(errors)}"}
    end
  end

  defp build_opts_param(nil, _params, _regular_params), do: {:ok, []}

  defp build_opts_param(_opts_spec, params, regular_params) do
    used_keys =
      regular_params
      |> Enum.map(fn spec -> [Atom.to_string(spec.name), spec.name] end)
      |> List.flatten()
      |> MapSet.new()

    remaining_params =
      params
      |> Map.drop(["app", "action", "page", "page_size"])
      |> Enum.reject(fn {k, _v} -> MapSet.member?(used_keys, k) end)
      |> Enum.map(fn {k, v} -> {to_atom_safe(k), coerce_value_auto(v)} end)

    {:ok, remaining_params}
  end

  defp coerce_value(nil, %{required: true, name: name}) do
    {:error, "Missing required parameter: #{name}"}
  end

  defp coerce_value(nil, %{required: false, default: default}) do
    {:ok, default}
  end

  defp coerce_value(nil, _spec) do
    {:ok, nil}
  end

  defp coerce_value(value, %{type: type}) do
    coerce_to_type(value, type)
  end

  defp coerce_value(value, _spec) do
    {:ok, coerce_value_auto(value)}
  end

  @doc """
  Coerce a string value to a specific Elixir type.
  """
  @spec coerce_to_type(term(), atom()) :: {:ok, term()} | {:error, String.t()}
  def coerce_to_type(value, :string) when is_binary(value), do: {:ok, value}
  def coerce_to_type(value, :binary) when is_binary(value), do: {:ok, value}

  def coerce_to_type(value, :integer) when is_integer(value), do: {:ok, value}

  def coerce_to_type(value, :integer) when is_binary(value) do
    case Integer.parse(value) do
      {int, ""} -> {:ok, int}
      _ -> {:error, "Cannot parse '#{value}' as integer"}
    end
  end

  def coerce_to_type(value, :float) when is_float(value), do: {:ok, value}
  def coerce_to_type(value, :float) when is_integer(value), do: {:ok, value / 1.0}

  def coerce_to_type(value, :float) when is_binary(value) do
    case Float.parse(value) do
      {float, ""} -> {:ok, float}
      _ -> {:error, "Cannot parse '#{value}' as float"}
    end
  end

  def coerce_to_type(value, :boolean) when is_boolean(value), do: {:ok, value}

  def coerce_to_type(value, :boolean) when is_binary(value) do
    case String.downcase(value) do
      "true" -> {:ok, true}
      "false" -> {:ok, false}
      "1" -> {:ok, true}
      "0" -> {:ok, false}
      _ -> {:error, "Cannot parse '#{value}' as boolean"}
    end
  end

  def coerce_to_type(value, :atom) when is_atom(value), do: {:ok, value}

  def coerce_to_type(value, :atom) when is_binary(value) do
    {:ok, String.to_existing_atom(value)}
  rescue
    # Unknown atom strings used to crash the plug with ArgumentError -> 500.
    # Return a typed error tuple to align with the other coerce_to_type/2
    # clauses (#1425, ZERO). The echoed value is sanitized first — it is
    # attacker-controlled and must not enable log injection or reflect
    # control characters verbatim into logs/responses (SEAL).
    ArgumentError -> {:error, "Cannot coerce '#{sanitize_echo(value)}' to existing atom"}
  end

  def coerce_to_type(value, :list) when is_list(value), do: {:ok, value}

  def coerce_to_type(value, :list) when is_binary(value) do
    {:ok, String.split(value, ",")}
  end

  def coerce_to_type(value, :map) when is_map(value), do: {:ok, value}
  def coerce_to_type(value, :keyword) when is_list(value), do: {:ok, value}

  def coerce_to_type(value, :datetime) when is_binary(value) do
    case DateTime.from_iso8601(value) do
      {:ok, dt, _} -> {:ok, dt}
      {:error, _} -> {:error, "Cannot parse '#{value}' as datetime"}
    end
  end

  def coerce_to_type(value, _type), do: {:ok, value}

  # Truncate attacker-controlled input and strip control characters before it
  # is echoed back in an error message (SEAL — no log injection / reflection).
  defp sanitize_echo(value) when is_binary(value) do
    value
    |> String.slice(0, 64)
    |> String.replace(~r/[[:cntrl:]]/, "")
  end

  @doc """
  Auto-coerce a value based on its content.
  """
  @spec coerce_value_auto(term()) :: term()
  def coerce_value_auto(value) when is_binary(value) do
    cond do
      value == "true" -> true
      value == "false" -> false
      integer?(value) -> String.to_integer(value)
      float?(value) -> String.to_float(value)
      true -> value
    end
  end

  def coerce_value_auto(value), do: value

  defp integer?(str) do
    case Integer.parse(str) do
      {_, ""} -> true
      _ -> false
    end
  end

  defp float?(str) do
    case Float.parse(str) do
      {_, ""} -> true
      _ -> false
    end
  end

  defp to_atom_safe(key) when is_atom(key), do: key

  defp to_atom_safe(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    ArgumentError ->
      # CRITICAL SECURITY FIX: NEVER create atoms from user input
      # User input CAN reach this code path through malicious API requests
      # Return safe default to prevent atom table exhaustion attacks
      Logger.warning("Rejected unknown parameter atom creation (security): #{inspect(key)}")
      :invalid_parameter
  end

  # Fallback for arity-based argument building when param_specs is empty
  defp build_args_from_arity(%EndpointDef{arity: arity}, params) when arity > 0 do
    # Drop routing params
    user_params = Map.drop(params, ["app", "action"])

    args =
      case arity do
        1 ->
          # Single param: pass the first value or entire map
          case Map.keys(user_params) do
            [] -> [user_params]
            [key | _] -> [coerce_value_auto(Map.get(user_params, key))]
          end

        2 ->
          # Two params: look for common patterns
          first_key = find_first_param_key(user_params)
          first_value = coerce_value_auto(Map.get(user_params, first_key, ""))
          remaining = Map.delete(user_params, first_key)
          second_arg = if map_size(remaining) > 0, do: map_to_keyword(remaining), else: []
          [first_value, second_arg]

        _ ->
          # Multiple params: convert to positional based on order or as keyword list
          ordered_keys = Map.keys(user_params) |> Enum.sort()

          positional =
            ordered_keys
            |> Enum.take(arity - 1)
            |> Enum.map(fn k -> coerce_value_auto(Map.get(user_params, k)) end)

          remaining_keys = Enum.drop(ordered_keys, arity - 1)
          remaining = Map.take(user_params, remaining_keys)
          opts = if map_size(remaining) > 0, do: map_to_keyword(remaining), else: []

          positional ++ [opts]
      end

    {:ok, args}
  end

  defp find_first_param_key(params) do
    # Look for common first parameter names
    priority_keys = ["id", "key", "name", "domain", "adapter", "arg1"]
    Enum.find(priority_keys, fn k -> Map.has_key?(params, k) end) || hd(Map.keys(params) ++ [""])
  end

  defp map_to_keyword(map) when is_map(map) do
    Enum.map(map, fn {k, v} -> {to_atom_safe(k), coerce_value_auto(v)} end)
  end
end
