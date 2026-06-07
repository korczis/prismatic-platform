defmodule PrismaticApi.GraphQL.ResolverBuilder do
  @moduledoc """
  Dynamically generates GraphQL resolvers from discovered facade functions.

  Creates resolver functions that:
  - Extract and validate arguments from GraphQL context
  - Invoke the underlying facade module function
  - Transform results to GraphQL-compatible format
  - Handle errors with proper GraphQL error formatting

  ## Architecture

  Resolvers are generated dynamically at schema build time:

  ```
  EndpointDef -> ResolverBuilder.build/1 -> resolver_fn/3
  ```

  The generated resolver function follows Absinthe conventions:
  - `resolver_fn(parent, args, resolution) :: {:ok, result} | {:error, reason}`

  ## Error Handling

  - Business errors ({:error, reason}) -> {:error, formatted_message}
  - Exceptions -> {:error, "Internal error: ..."}
  - Validation errors -> {:error, %{validation: errors}}
  """

  alias PrismaticApi.Discovery.EndpointDef
  alias PrismaticApi.Plugs.Serializer

  require Logger

  @type resolver_fn :: (map(), map(), map() -> {:ok, term()} | {:error, term()})

  @type resolver_config :: %{
          module: module(),
          function: atom(),
          arity: non_neg_integer(),
          param_specs: [EndpointDef.param_spec()],
          middleware: [atom()]
        }

  @doc """
  Builds a resolver function for a given endpoint definition.

  The returned function can be used directly with Absinthe's resolve/1 macro
  or as a module resolver.

  ## Examples

      iex> endpoint = %EndpointDef{module: PrismaticStorage, function: :list_adapter_names, arity: 0}
      iex> resolver = ResolverBuilder.build(endpoint)
      iex> {:ok, names} = resolver.(nil, %{}, %{})
  """
  @spec build(EndpointDef.t()) :: resolver_fn()
  def build(%EndpointDef{} = endpoint) do
    fn _parent, args, resolution ->
      with {:ok, validated_args} <- validate_args(args, endpoint),
           {:ok, function_args} <- build_function_args(validated_args, endpoint),
           {:ok, result} <- invoke_function(endpoint, function_args, resolution) do
        {:ok, serialize_result(result)}
      else
        {:error, %{validation: _} = errors} ->
          {:error, errors}

        {:error, reason} when is_binary(reason) ->
          {:error, reason}

        {:error, reason} when is_atom(reason) ->
          {:error, Atom.to_string(reason)}

        {:error, reason} ->
          {:error, inspect(reason)}
      end
    end
  end

  @doc """
  Builds a resolver function with custom middleware.

  Middleware functions are applied in order before the main resolver.
  Each middleware receives (args, resolution) and returns {:ok, args} | {:error, reason}.
  """
  @spec build_with_middleware(EndpointDef.t(), [resolver_fn()]) :: resolver_fn()
  def build_with_middleware(%EndpointDef{} = endpoint, middleware) when is_list(middleware) do
    base_resolver = build(endpoint)

    fn parent, args, resolution ->
      with {:ok, processed_args} <- apply_middleware(middleware, args, resolution) do
        base_resolver.(parent, processed_args, resolution)
      end
    end
  end

  @doc """
  Creates a batch resolver for DataLoader integration.

  Batch resolvers are useful for N+1 query prevention.
  """
  @spec build_batch(EndpointDef.t(), atom()) :: resolver_fn()
  def build_batch(%EndpointDef{} = endpoint, batch_key) do
    fn parent, args, resolution ->
      batch_fn = fn batch_args ->
        batch_args
        |> Enum.map(fn single_args ->
          invoke_function(endpoint, [Map.get(single_args, batch_key)], resolution)
        end)
        |> Enum.map(fn
          {:ok, result} -> serialize_result(result)
          {:error, _} = error -> error
        end)
      end

      batch_args = Map.put(args, :_parent, parent)
      {:middleware, Absinthe.Resolution, {:batch, batch_fn, batch_args}}
    end
  end

  @doc """
  Generates a subscription resolver for real-time updates.

  Returns a config map suitable for Absinthe subscriptions.
  """
  @spec build_subscription(EndpointDef.t(), String.t()) :: map()
  def build_subscription(%EndpointDef{} = endpoint, topic_prefix) do
    %{
      config: fn args, _resolution ->
        topic = "#{topic_prefix}:#{endpoint.app_name}:#{endpoint.action_name}"

        topic =
          if Map.has_key?(args, :id) do
            "#{topic}:#{args.id}"
          else
            topic
          end

        {:ok, topic: topic}
      end,
      trigger: [
        endpoint.action_name |> String.to_existing_atom()
      ],
      resolve: fn payload, _args, _resolution ->
        {:ok, payload}
      end
    }
  end

  @doc """
  Generates resolver module code as a string.

  Useful for code generation and inspection.
  """
  @spec generate_resolver_code(EndpointDef.t()) :: String.t()
  def generate_resolver_code(%EndpointDef{} = endpoint) do
    module_name = resolver_module_name(endpoint)
    function_name = endpoint.function

    args_code = generate_args_code(endpoint)
    call_code = generate_call_code(endpoint)

    """
    defmodule #{module_name} do
      @moduledoc \"\"\"
      Auto-generated resolver for #{endpoint.app_name}/#{endpoint.action_name}
      \"\"\"

      alias PrismaticApi.Plugs.Serializer

      @doc \"\"\"
      Resolves #{endpoint.action_name} query/mutation.

      Invokes #{inspect(endpoint.module)}.#{function_name}/#{endpoint.arity}
      \"\"\"
      def resolve(_parent, args, _resolution) do
        #{args_code}

        case #{call_code} do
          {:ok, result} -> {:ok, Serializer.serialize(result)}
          {:error, reason} -> {:error, format_error(reason)}
          :ok -> {:ok, %{status: "ok"}}
          result -> {:ok, Serializer.serialize(result)}
        end
      rescue
        e in [RuntimeError, ArgumentError, Ecto.QueryError] -> {:error, "Internal error: " <> Exception.message(e)}
      end

      defp format_error(reason) when is_binary(reason), do: reason
      defp format_error(reason) when is_atom(reason), do: Atom.to_string(reason)
      defp format_error(reason), do: inspect(reason)
    end
    """
  end

  @doc """
  Returns the expected resolver module name for an endpoint.
  """
  @spec resolver_module_name(EndpointDef.t()) :: String.t()
  def resolver_module_name(%EndpointDef{app_name: app, action_name: action}) do
    app_pascal = Macro.camelize(app)
    action_pascal = Macro.camelize(action)
    "PrismaticApi.GraphQL.Resolvers.#{app_pascal}.#{action_pascal}Resolver"
  end

  # Private functions

  defp validate_args(args, %EndpointDef{param_specs: []}) do
    {:ok, args}
  end

  defp validate_args(args, %EndpointDef{param_specs: param_specs}) do
    errors =
      param_specs
      |> Enum.filter(& &1.required)
      |> Enum.reject(fn spec -> Map.has_key?(args, spec.name) end)
      |> Enum.map(fn spec -> {spec.name, "is required"} end)

    if Enum.empty?(errors) do
      {:ok, args}
    else
      {:error, %{validation: Map.new(errors)}}
    end
  end

  defp build_function_args(_args, %EndpointDef{arity: 0}), do: {:ok, []}

  defp build_function_args(args, %EndpointDef{
         param_specs: param_specs,
         arity: arity,
         has_opts_param: has_opts
       }) do
    if Enum.empty?(param_specs) do
      # No param specs - use positional args
      positional = Enum.take(Map.values(args), arity)
      {:ok, positional}
    else
      # Build args from param specs
      positional_specs = if has_opts, do: Enum.take(param_specs, arity - 1), else: param_specs

      positional =
        positional_specs
        |> Enum.map(fn spec ->
          Map.get(args, spec.name, spec.default)
        end)

      if has_opts do
        # Remaining args become opts keyword list
        used_keys = Enum.map(positional_specs, & &1.name)
        opts_map = Map.drop(args, used_keys)
        opts = Enum.map(opts_map, fn {k, v} -> {to_atom(k), v} end)
        {:ok, positional ++ [opts]}
      else
        {:ok, positional}
      end
    end
  end

  defp invoke_function(%EndpointDef{module: module, function: function}, args, resolution) do
    # Add context from resolution if available
    _context = get_in(resolution, [:context]) || %{}

    # Execute with telemetry
    start_time = System.monotonic_time(:microsecond)

    result =
      try do
        apply(module, function, args)
      rescue
        e in [FunctionClauseError, ArgumentError] ->
          {:error, "Invalid arguments: #{Exception.message(e)}"}

        e ->
          Logger.error("GraphQL resolver error: #{Exception.message(e)}")
          {:error, "Internal error"}
      catch
        :exit, reason ->
          {:error, "Process exit: #{inspect(reason)}"}

        :throw, value ->
          {:error, "Thrown value: #{inspect(value)}"}
      end

    duration = System.monotonic_time(:microsecond) - start_time

    :telemetry.execute(
      [:prismatic_api, :graphql, :resolve],
      %{duration: duration},
      %{
        module: module,
        function: function,
        success: match?({:ok, _}, result) or not match?({:error, _}, result)
      }
    )

    normalize_result(result)
  end

  defp normalize_result({:ok, _} = result), do: result
  defp normalize_result({:error, _} = result), do: result
  defp normalize_result(:ok), do: {:ok, %{status: "ok"}}
  defp normalize_result(value) when is_list(value), do: {:ok, value}
  defp normalize_result(value) when is_map(value), do: {:ok, value}
  defp normalize_result(value), do: {:ok, value}

  defp serialize_result(result) do
    Serializer.serialize(result)
  end

  defp apply_middleware([], args, _resolution), do: {:ok, args}

  defp apply_middleware([middleware | rest], args, resolution) do
    case middleware.(args, resolution) do
      {:ok, new_args} -> apply_middleware(rest, new_args, resolution)
      {:error, _} = error -> error
    end
  end

  defp generate_args_code(%EndpointDef{arity: 0}), do: "function_args = []"

  defp generate_args_code(%EndpointDef{param_specs: [], arity: arity}) do
    arg_names = Enum.map(1..arity, &"arg#{&1}")

    extracts =
      Enum.map_join(arg_names, "\n    ", fn name -> "#{name} = Map.get(args, :#{name})" end)

    list = Enum.join(arg_names, ", ")
    "#{extracts}\n    function_args = [#{list}]"
  end

  defp generate_args_code(%EndpointDef{param_specs: specs, has_opts_param: has_opts}) do
    extracts =
      specs
      |> Enum.map_join("\n    ", fn spec ->
        "#{spec.name} = Map.get(args, :#{spec.name}#{if spec.default, do: ", #{inspect(spec.default)}", else: ""})"
      end)

    param_names = Enum.map(specs, & &1.name)

    list =
      if has_opts do
        positional = Enum.take(param_names, length(param_names) - 1) |> Enum.join(", ")
        "#{positional}, [#{List.last(param_names)}: #{List.last(param_names)}]"
      else
        Enum.join(param_names, ", ")
      end

    "#{extracts}\n    function_args = [#{list}]"
  end

  defp generate_call_code(%EndpointDef{module: module, function: function}) do
    "apply(#{inspect(module)}, :#{function}, function_args)"
  end

  # Exposed (`@doc false`) so AtomSafetyRegressionTest can exercise the
  # atom-safety contract at runtime instead of asserting on source text.
  @doc false
  def to_atom(key) when is_atom(key), do: key

  def to_atom(key) when is_binary(key) do
    String.to_existing_atom(key)
  rescue
    # Client-supplied GraphQL arg keys that never existed as atoms used to
    # crash the resolver with ArgumentError -> 500. Return the original
    # string key; downstream apply/3 will either tolerate it in opts or
    # surface a clean FunctionClauseError instead of a 500 in the resolver
    # itself (#1425, ZERO).
    ArgumentError -> key
  end
end
