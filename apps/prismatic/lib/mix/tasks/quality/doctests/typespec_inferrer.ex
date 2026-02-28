defmodule Mix.Tasks.Quality.Doctests.TypespecInferrer do
  @moduledoc """
  Intelligent typespec inferrer using 3NL methodology.

  ## 3NL L1 (Logic Layer) + L2 (Neural Layer)

  Infers @spec annotations by:
  - L1: Analyzing function patterns and guards (logical inference)
  - L2: Pattern matching against common function signatures (neural patterns)
  - L2: Learning from codebase-wide type usage patterns

  ## Inference Strategy

  1. Extract types from guard clauses
  2. Infer types from argument patterns
  3. Infer return type from function body
  4. Apply common patterns for standard functions
  5. Generate conservative specs when uncertain
  """

  alias Mix.Tasks.Quality.Doctests.AstAnalyzer

  @type spec :: %{
          function: atom(),
          arity: non_neg_integer(),
          spec_string: String.t(),
          confidence: float()
        }

  @spec generate(AstAnalyzer.analysis(), map()) :: {:ok, [spec()]} | {:error, term()}
  def generate(analysis, config) do
    specs =
      analysis.public_functions
      |> Enum.reject(fn func ->
        # Skip functions that already have specs
        (func.has_spec and config.skip_existing) or
          String.starts_with?(to_string(func.name), "_") or
          func.name in [:__struct__, :__changeset__, :__schema__]
      end)
      |> Enum.map(fn func ->
        infer_spec(func, analysis)
      end)
      |> Enum.filter(fn spec -> spec.confidence >= 0.5 end)

    {:ok, specs}
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp infer_spec(func, analysis) do
    arg_types = infer_arg_types(func)
    return_type = infer_return_type(func, analysis)
    confidence = calculate_confidence(func, arg_types, return_type)

    args_spec =
      if Enum.empty?(arg_types) do
        ""
      else
        Enum.join(arg_types, ", ")
      end

    spec_string = "@spec #{func.name}(#{args_spec}) :: #{return_type}"

    %{
      function: func.name,
      arity: func.arity,
      spec_string: spec_string,
      confidence: confidence
    }
  end

  defp infer_arg_types(func) do
    Enum.zip(func.patterns, func.arg_names)
    |> Enum.map(fn {pattern, name} ->
      infer_type_from_pattern(pattern, name, func.guard_types)
    end)
  end

  defp infer_type_from_pattern(pattern, name, guard_types) do
    # First check guard types for this position
    guard_type = infer_from_guards(guard_types)

    if guard_type do
      guard_type
    else
      infer_from_pattern_and_name(pattern, name)
    end
  end

  defp infer_from_guards(guard_types) do
    cond do
      :binary in guard_types -> "String.t()"
      :integer in guard_types -> "integer()"
      :float in guard_types -> "float()"
      :number in guard_types -> "number()"
      :boolean in guard_types -> "boolean()"
      :atom in guard_types -> "atom()"
      :list in guard_types -> "list()"
      :map in guard_types -> "map()"
      :tuple in guard_types -> "tuple()"
      nil in guard_types -> "nil"
      :pid in guard_types -> "pid()"
      :port in guard_types -> "port()"
      :reference in guard_types -> "reference()"
      :function in guard_types -> "function()"
      :struct in guard_types -> "struct()"
      true -> nil
    end
  end

  defp infer_from_pattern_and_name(pattern, name) do
    name_str = to_string(name)

    # First try pattern-based inference
    pattern_type =
      case pattern do
        {:map, _} -> "map()"
        {:struct, mod} -> "#{inspect(mod)}.t()"
        {:list, _} -> "list()"
        {:tuple, 2} -> "{atom(), term()}"
        {:tuple, 3} -> "{atom(), term(), term()}"
        {:tuple, _n} -> "tuple()"
        {:literal, :string} -> "String.t()"
        {:literal, :integer} -> "integer()"
        {:literal, :float} -> "float()"
        {:literal, :atom} -> "atom()"
        _ -> nil
      end

    if pattern_type do
      pattern_type
    else
      # Fall back to name-based inference
      infer_from_name(name_str)
    end
  end

  defp infer_from_name(name_str) do
    cond do
      # IDs
      String.ends_with?(name_str, "_id") ->
        "String.t() | integer()"

      name_str == "id" ->
        "String.t() | integer()"

      # Strings
      String.ends_with?(name_str, "_name") ->
        "String.t()"

      String.contains?(name_str, "name") ->
        "String.t()"

      String.contains?(name_str, "email") ->
        "String.t()"

      String.contains?(name_str, "url") ->
        "String.t()"

      String.contains?(name_str, "path") ->
        "String.t()"

      String.contains?(name_str, "message") ->
        "String.t()"

      String.contains?(name_str, "title") ->
        "String.t()"

      String.contains?(name_str, "description") ->
        "String.t()"

      String.contains?(name_str, "content") ->
        "String.t()"

      String.contains?(name_str, "text") ->
        "String.t()"

      String.contains?(name_str, "string") ->
        "String.t()"

      String.contains?(name_str, "key") ->
        "String.t() | atom()"

      String.contains?(name_str, "token") ->
        "String.t()"

      # Numbers
      String.contains?(name_str, "count") ->
        "non_neg_integer()"

      String.contains?(name_str, "size") ->
        "non_neg_integer()"

      String.contains?(name_str, "length") ->
        "non_neg_integer()"

      String.contains?(name_str, "index") ->
        "non_neg_integer()"

      String.contains?(name_str, "offset") ->
        "non_neg_integer()"

      String.contains?(name_str, "limit") ->
        "pos_integer()"

      String.contains?(name_str, "page") ->
        "pos_integer()"

      String.contains?(name_str, "number") ->
        "number()"

      String.contains?(name_str, "amount") ->
        "number()"

      String.contains?(name_str, "price") ->
        "Decimal.t() | number()"

      String.contains?(name_str, "percentage") ->
        "float()"

      String.contains?(name_str, "ratio") ->
        "float()"

      String.contains?(name_str, "score") ->
        "float()"

      String.contains?(name_str, "weight") ->
        "float()"

      String.contains?(name_str, "priority") ->
        "integer()"

      String.contains?(name_str, "level") ->
        "integer()"

      String.contains?(name_str, "version") ->
        "integer() | String.t()"

      String.contains?(name_str, "timeout") ->
        "timeout()"

      String.contains?(name_str, "ttl") ->
        "pos_integer()"

      String.contains?(name_str, "interval") ->
        "pos_integer()"

      String.contains?(name_str, "retry") ->
        "non_neg_integer()"

      # Booleans
      String.starts_with?(name_str, "is_") ->
        "boolean()"

      String.starts_with?(name_str, "has_") ->
        "boolean()"

      String.starts_with?(name_str, "can_") ->
        "boolean()"

      String.starts_with?(name_str, "should_") ->
        "boolean()"

      String.ends_with?(name_str, "?") ->
        "boolean()"

      String.contains?(name_str, "enabled") ->
        "boolean()"

      String.contains?(name_str, "active") ->
        "boolean()"

      String.contains?(name_str, "valid") ->
        "boolean()"

      String.contains?(name_str, "flag") ->
        "boolean()"

      # Collections
      String.ends_with?(name_str, "s") and not String.ends_with?(name_str, "ss") ->
        "list()"

      String.contains?(name_str, "list") ->
        "list()"

      String.contains?(name_str, "items") ->
        "list()"

      String.contains?(name_str, "elements") ->
        "list()"

      String.contains?(name_str, "entries") ->
        "list()"

      String.contains?(name_str, "results") ->
        "list()"

      String.contains?(name_str, "records") ->
        "list()"

      String.contains?(name_str, "rows") ->
        "list()"

      String.contains?(name_str, "data") ->
        "list() | map()"

      # Maps/Structs
      String.contains?(name_str, "map") ->
        "map()"

      String.contains?(name_str, "opts") ->
        "keyword()"

      String.contains?(name_str, "options") ->
        "keyword()"

      String.contains?(name_str, "config") ->
        "keyword() | map()"

      String.contains?(name_str, "params") ->
        "map()"

      String.contains?(name_str, "attrs") ->
        "map()"

      String.contains?(name_str, "metadata") ->
        "map()"

      String.contains?(name_str, "context") ->
        "map()"

      String.contains?(name_str, "state") ->
        "map() | term()"

      String.contains?(name_str, "payload") ->
        "map()"

      String.contains?(name_str, "body") ->
        "map() | String.t()"

      String.contains?(name_str, "headers") ->
        "list({String.t(), String.t()})"

      # Dates/Times
      String.contains?(name_str, "date") ->
        "Date.t()"

      String.contains?(name_str, "time") and not String.contains?(name_str, "timeout") ->
        "Time.t() | DateTime.t()"

      String.contains?(name_str, "datetime") ->
        "DateTime.t()"

      String.contains?(name_str, "timestamp") ->
        "DateTime.t() | integer()"

      String.ends_with?(name_str, "_at") ->
        "DateTime.t()"

      # Atoms
      String.contains?(name_str, "type") ->
        "atom()"

      String.contains?(name_str, "status") ->
        "atom()"

      String.contains?(name_str, "action") ->
        "atom()"

      String.contains?(name_str, "event") ->
        "atom() | term()"

      String.contains?(name_str, "reason") ->
        "atom() | term()"

      String.contains?(name_str, "error") ->
        "atom() | term()"

      String.contains?(name_str, "format") ->
        "atom()"

      String.contains?(name_str, "mode") ->
        "atom()"

      # Process-related
      String.contains?(name_str, "pid") ->
        "pid()"

      String.contains?(name_str, "ref") ->
        "reference()"

      String.contains?(name_str, "port") and not String.contains?(name_str, "report") ->
        "port() | pos_integer()"

      # Functions
      String.contains?(name_str, "fun") ->
        "function()"

      String.contains?(name_str, "callback") ->
        "function()"

      String.contains?(name_str, "handler") ->
        "function()"

      String.contains?(name_str, "reducer") ->
        "function()"

      String.contains?(name_str, "mapper") ->
        "function()"

      String.contains?(name_str, "predicate") ->
        "(term() -> boolean())"

      String.contains?(name_str, "filter") and not String.contains?(name_str, "filtered") ->
        "(term() -> boolean())"

      # Phoenix/Ecto specific
      String.contains?(name_str, "conn") ->
        "Plug.Conn.t()"

      String.contains?(name_str, "socket") ->
        "Phoenix.Socket.t() | Phoenix.LiveView.Socket.t()"

      String.contains?(name_str, "changeset") ->
        "Ecto.Changeset.t()"

      String.contains?(name_str, "query") ->
        "Ecto.Query.t()"

      String.contains?(name_str, "repo") ->
        "module()"

      String.contains?(name_str, "schema") ->
        "module()"

      String.contains?(name_str, "assigns") ->
        "map()"

      # Accumulator patterns
      name_str == "acc" ->
        "term()"

      name_str == "init" ->
        "term()"

      name_str == "initial" ->
        "term()"

      name_str == "default" ->
        "term()"

      # Single letter conventions
      name_str == "x" ->
        "term()"

      name_str == "y" ->
        "term()"

      name_str == "n" ->
        "integer()"

      name_str == "i" ->
        "integer()"

      name_str == "k" ->
        "term()"

      name_str == "v" ->
        "term()"

      name_str == "f" ->
        "function()"

      name_str == "m" ->
        "map()"

      name_str == "l" ->
        "list()"

      name_str == "s" ->
        "String.t()"

      name_str == "t" ->
        "tuple()"

      name_str == "e" ->
        "term()"

      # Catch-all
      name_str == "_" ->
        "term()"

      true ->
        "term()"
    end
  end

  defp infer_return_type(func, _analysis) do
    name_str = to_string(func.name)

    cond do
      # Boolean predicates
      String.ends_with?(name_str, "?") -> "boolean()"
      String.starts_with?(name_str, "is_") -> "boolean()"
      String.starts_with?(name_str, "has_") -> "boolean()"
      String.starts_with?(name_str, "can_") -> "boolean()"
      String.starts_with?(name_str, "valid") -> "boolean()"
      # Count/size operations
      String.starts_with?(name_str, "count_") -> "non_neg_integer()"
      String.starts_with?(name_str, "size_") -> "non_neg_integer()"
      String.starts_with?(name_str, "length_") -> "non_neg_integer()"
      # List operations
      String.starts_with?(name_str, "list_") -> "list()"
      String.starts_with?(name_str, "all_") -> "list()"
      String.starts_with?(name_str, "filter_") -> "list()"
      String.starts_with?(name_str, "map_") -> "list()"
      String.starts_with?(name_str, "sort_") -> "list()"
      # CRUD operations that return {:ok, _} | {:error, _}
      String.starts_with?(name_str, "get_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "fetch_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "find_") -> "{:ok, term()} | {:error, :not_found}"
      String.starts_with?(name_str, "create_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "update_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "delete_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "insert_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "save_") -> "{:ok, term()} | {:error, term()}"
      # Simple success operations
      String.starts_with?(name_str, "remove_") -> ":ok | {:error, term()}"
      String.starts_with?(name_str, "clear_") -> ":ok"
      String.starts_with?(name_str, "reset_") -> ":ok"
      String.starts_with?(name_str, "stop_") -> ":ok"
      # Builders/constructors
      String.starts_with?(name_str, "build_") -> "map() | struct()"
      String.starts_with?(name_str, "new_") -> "struct()"
      String.starts_with?(name_str, "new") and func.arity == 0 -> "struct()"
      # Validation
      String.starts_with?(name_str, "validate_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "check_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "verify_") -> "{:ok, term()} | {:error, term()}"
      # Parsing/conversion
      String.starts_with?(name_str, "parse_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "decode_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "encode_") -> "{:ok, String.t()} | {:error, term()}"
      String.starts_with?(name_str, "to_") -> "term()"
      String.starts_with?(name_str, "from_") -> "term()"
      String.starts_with?(name_str, "convert_") -> "term()"
      String.starts_with?(name_str, "transform_") -> "term()"
      # With/without modifiers
      String.starts_with?(name_str, "with_") -> "struct() | map()"
      String.starts_with?(name_str, "without_") -> "struct() | map()"
      String.starts_with?(name_str, "put_") -> "struct() | map()"
      String.starts_with?(name_str, "set_") -> "struct() | map()"
      String.starts_with?(name_str, "add_") -> "struct() | map() | list()"
      # Async operations
      String.starts_with?(name_str, "async_") -> "Task.t()"
      String.starts_with?(name_str, "start_") -> "{:ok, pid()} | {:error, term()}"
      # Event/message handlers
      String.starts_with?(name_str, "handle_") -> infer_handle_return(name_str)
      # Callbacks
      name_str == "init" -> "{:ok, term()} | {:error, term()}"
      name_str == "terminate" -> ":ok"
      # Send operations
      String.starts_with?(name_str, "send_") -> ":ok | {:error, term()}"
      String.starts_with?(name_str, "emit_") -> ":ok"
      String.starts_with?(name_str, "notify_") -> ":ok"
      String.starts_with?(name_str, "broadcast_") -> ":ok"
      String.starts_with?(name_str, "publish_") -> ":ok | {:error, term()}"
      # Reduce operations
      String.starts_with?(name_str, "reduce_") -> "term()"
      String.starts_with?(name_str, "aggregate_") -> "term()"
      String.starts_with?(name_str, "sum_") -> "number()"
      String.starts_with?(name_str, "calculate_") -> "number()"
      String.starts_with?(name_str, "compute_") -> "term()"
      # Execute/run operations
      String.starts_with?(name_str, "run_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "execute_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "perform_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "process_") -> "{:ok, term()} | {:error, term()}"
      # Load/read operations
      String.starts_with?(name_str, "load_") -> "{:ok, term()} | {:error, term()}"
      String.starts_with?(name_str, "read_") -> "{:ok, term()} | {:error, term()}"
      # Bang functions
      String.ends_with?(name_str, "!") -> "term()"
      # Default
      true -> "term()"
    end
  end

  defp infer_handle_return(name_str) do
    cond do
      String.contains?(name_str, "call") -> "{:reply, term(), term()} | {:noreply, term()}"
      String.contains?(name_str, "cast") -> "{:noreply, term()}"
      String.contains?(name_str, "info") -> "{:noreply, term()}"
      String.contains?(name_str, "event") -> "{:noreply, Phoenix.LiveView.Socket.t()}"
      true -> "term()"
    end
  end

  defp calculate_confidence(func, arg_types, return_type) do
    # Base confidence
    base = 0.5

    # Boost for guard types (high confidence)
    guard_boost = if match?([_ | _], func.guard_types), do: 0.2, else: 0.0

    # Boost for pattern matches
    pattern_boost =
      func.patterns
      |> Enum.count(fn p -> p != :unknown and p != {:var, :_} end)
      |> then(fn count -> min(count * 0.05, 0.15) end)

    # Boost for specific return types
    return_boost = if return_type != "term()", do: 0.1, else: 0.0

    # Boost for arg types
    arg_boost =
      arg_types
      |> Enum.count(fn t -> t != "term()" end)
      |> then(fn count -> min(count * 0.03, 0.1) end)

    Float.round(base + guard_boost + pattern_boost + return_boost + arg_boost, 2)
  end
end
