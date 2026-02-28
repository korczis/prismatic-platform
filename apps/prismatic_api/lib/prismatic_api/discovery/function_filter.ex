defmodule PrismaticApi.Discovery.FunctionFilter do
  @moduledoc """
  Determines which functions within a facade module should be exposed.

  Filters out callbacks, internal functions, and functions with
  parameters that cannot be serialized over HTTP (e.g., pid, reference, port).

  ## Exclusion Categories

  1. **Compiler-generated functions**: `__struct__`, `__changeset__`, etc.
  2. **OTP callbacks**: `child_spec/1`, `module_info/*`, `behaviour_info/1`
  3. **Private by convention**: underscore-prefixed functions
  4. **Excessive arity**: functions with more than 10 parameters
  5. **Unserializable params**: functions with pid(), reference(), port() parameters
  6. **Hidden docs**: functions with `@doc false`
  7. **No spec**: functions without @spec (cannot generate OpenAPI schema)
  """

  # Functions to always skip (compiler-generated, OTP callbacks)
  @skip_names [
    # Struct/schema internals
    :__struct__,
    :__changeset__,
    :__schema__,
    :__fields__,
    :__meta__,

    # Protocol internals
    :__protocol__,
    :__impl__,
    :__derive__,

    # OTP/BEAM internals
    :child_spec,
    :module_info,
    :behaviour_info,

    # GenServer callbacks
    :init,
    :handle_call,
    :handle_cast,
    :handle_info,
    :handle_continue,
    :terminate,
    :code_change,

    # Supervisor callbacks
    :start_link,
    :start_child,

    # GenStage callbacks
    :handle_subscribe,
    :handle_cancel,
    :handle_demand,
    :handle_events,

    # Phoenix callbacks
    :action,
    :call,
    :plug_init_mode,

    # Ecto callbacks
    :autogenerate,
    :embed_as,
    :type,
    :cast,
    :dump,
    :load,
    :equal?
  ]

  # Types that cannot be serialized over HTTP
  @unserializable_types [:pid, :reference, :port, :fun, :function, :mfa]

  # Maximum allowed arity (parameters beyond this are impractical for REST)
  @max_arity 10

  @doc """
  Returns true if the function should be exposed as an API endpoint.

  Applies all exclusion rules and returns true only if:
  - Function name is not in skip list
  - Function is not underscore-prefixed
  - Arity is <= 10
  - Function has no unserializable parameters (pid, reference, port)
  - Function is not marked with `@doc false`
  - Function has a @spec (required for OpenAPI generation)
  """
  @spec should_expose?(atom(), non_neg_integer(), list(), list()) :: boolean()
  def should_expose?(fun_name, arity, specs, docs) do
    not skip_by_name?(fun_name) and
      not underscore_prefixed?(fun_name) and
      arity <= @max_arity and
      not has_unserializable_param?(specs, fun_name, arity) and
      not doc_hidden?(docs, fun_name, arity) and
      has_spec?(specs, fun_name, arity)
  end

  @doc """
  Returns the reason why a function should not be exposed, or :allowed if it passes.

  Useful for debugging and transparency.
  """
  @spec filter_reason(atom(), non_neg_integer(), list(), list()) ::
          :allowed | {:rejected, atom()}
  def filter_reason(fun_name, arity, specs, docs) do
    cond do
      skip_by_name?(fun_name) ->
        {:rejected, :skip_name}

      underscore_prefixed?(fun_name) ->
        {:rejected, :underscore_prefixed}

      arity > @max_arity ->
        {:rejected, :excessive_arity}

      has_unserializable_param?(specs, fun_name, arity) ->
        {:rejected, :unserializable_param}

      doc_hidden?(docs, fun_name, arity) ->
        {:rejected, :doc_hidden}

      not has_spec?(specs, fun_name, arity) ->
        {:rejected, :no_spec}

      true ->
        :allowed
    end
  end

  @doc """
  Returns the list of function names that are always skipped.
  """
  @spec skip_names() :: [atom()]
  def skip_names, do: @skip_names

  @doc """
  Returns the list of unserializable types.
  """
  @spec unserializable_types() :: [atom()]
  def unserializable_types, do: @unserializable_types

  @doc """
  Returns the maximum allowed arity.
  """
  @spec max_arity() :: non_neg_integer()
  def max_arity, do: @max_arity

  # Private functions

  defp skip_by_name?(fun_name), do: fun_name in @skip_names

  defp underscore_prefixed?(fun_name) do
    fun_name
    |> Atom.to_string()
    |> String.starts_with?("_")
  end

  defp has_spec?(specs, fun_name, arity) do
    Enum.any?(specs, fn {{f, a}, _} -> f == fun_name and a == arity end)
  end

  defp has_unserializable_param?(specs, fun_name, arity) do
    case Enum.find(specs, fn {{f, a}, _} -> f == fun_name and a == arity end) do
      {_, [spec | _]} -> spec_params_contain_unserializable?(spec)
      _ -> false
    end
  end

  # Extract parameter types from a function spec and check only those
  defp spec_params_contain_unserializable?(
         {:type, _, :fun, [{:type, _, :product, param_types}, _return]}
       ) do
    Enum.any?(param_types, &type_contains_unserializable?/1)
  end

  defp spec_params_contain_unserializable?({:type, _, :fun, []}) do
    false
  end

  defp spec_params_contain_unserializable?(_) do
    false
  end

  defp type_contains_unserializable?(ast) when is_tuple(ast) do
    case ast do
      {:type, _, type_name, []} when type_name in @unserializable_types ->
        true

      {:type, _, :fun, _} ->
        true

      _ ->
        ast |> Tuple.to_list() |> Enum.any?(&type_contains_unserializable?/1)
    end
  end

  defp type_contains_unserializable?(list) when is_list(list) do
    Enum.any?(list, &type_contains_unserializable?/1)
  end

  defp type_contains_unserializable?(_), do: false

  defp doc_hidden?(docs, fun_name, arity) do
    case find_doc(docs, fun_name, arity) do
      # Explicitly hidden
      {:ok, :hidden} -> true
      # @doc false
      {:ok, false} -> true
      # No doc entry at all (different from @doc false)
      :not_found -> false
      # Has documentation
      _ -> false
    end
  end

  defp find_doc(docs, fun_name, arity) do
    case Enum.find(docs, fn
           {{:function, f, a}, _, _, _, _} -> f == fun_name and a == arity
           _ -> false
         end) do
      nil -> :not_found
      {_, _, _, doc, _} -> {:ok, doc}
    end
  end

  @doc """
  Analyzes a module and returns statistics about function filtering.

  Useful for monitoring and debugging.
  """
  @spec analyze_module(module()) :: map()
  def analyze_module(module) do
    functions = module.__info__(:functions)
    specs = fetch_specs_safe(module)
    docs = fetch_docs_safe(module)

    analysis =
      Enum.map(functions, fn {fun, arity} ->
        reason = filter_reason(fun, arity, specs, docs)
        {fun, arity, reason}
      end)

    exposed =
      Enum.filter(analysis, fn {_, _, reason} -> reason == :allowed end)
      |> Enum.map(fn {fun, arity, _} -> {fun, arity} end)

    rejected =
      Enum.reject(analysis, fn {_, _, reason} -> reason == :allowed end)
      |> Enum.group_by(fn {_, _, reason} -> reason end, fn {fun, arity, _} -> {fun, arity} end)

    %{
      module: module,
      total_functions: length(functions),
      exposed_count: length(exposed),
      rejected_count: length(functions) - length(exposed),
      exposed: exposed,
      rejected_by_reason: rejected
    }
  end

  defp fetch_specs_safe(module) do
    case Code.Typespec.fetch_specs(module) do
      {:ok, specs} -> specs
      :error -> []
    end
  end

  defp fetch_docs_safe(module) do
    case Code.fetch_docs(module) do
      {:docs_v1, _anno, _lang, _format, _moduledoc, _meta, docs} -> docs
      {:error, _} -> []
    end
  end
end
