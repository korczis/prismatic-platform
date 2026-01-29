defmodule Mix.Tasks.Quality.Doctests.DoctestGenerator do
  @moduledoc """
  Intelligent doctest generator using 3NL methodology.

  ## 3NL L3 (Linguistic Layer)

  Generates natural, readable doctests by:
  - Analyzing function names for semantic meaning
  - Creating realistic example inputs
  - Generating expected outputs based on patterns
  - Writing clear descriptions

  ## Generation Strategy

  1. Analyze function name → infer purpose
  2. Analyze arguments → determine input types
  3. Analyze guards → constrain input ranges
  4. Analyze return patterns → predict outputs
  5. Generate N examples with edge cases
  """

  alias Mix.Tasks.Quality.Doctests.AstAnalyzer

  @type doctest :: %{
          function: atom(),
          arity: non_neg_integer(),
          doctest_string: String.t(),
          examples: [String.t()]
        }

  @spec generate(AstAnalyzer.analysis(), map()) :: {:ok, [doctest()]} | {:error, term()}
  def generate(analysis, config) do
    doctests =
      analysis.public_functions
      |> Enum.reject(fn func ->
        # Skip functions that already have docs or are callbacks
        (func.has_doc and config.skip_existing) or
          String.starts_with?(to_string(func.name), "_") or
          func.name in [:__struct__, :__changeset__, :__schema__]
      end)
      |> Enum.map(fn func ->
        generate_doctest(func, analysis.module, config)
      end)

    {:ok, doctests}
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp generate_doctest(func, module, config) do
    examples = generate_examples(func, module, config.doctests_count)
    description = generate_description(func)

    doctest_string =
      [description | examples]
      |> Enum.join("\n\n")

    %{
      function: func.name,
      arity: func.arity,
      doctest_string: doctest_string,
      examples: examples
    }
  end

  defp generate_description(func) do
    verb = infer_verb(func.name)
    noun = infer_noun(func.name)
    args_desc = describe_args(func.arg_names, func.patterns)

    case {verb, noun, args_desc} do
      {nil, nil, _} ->
        "Executes #{humanize(func.name)}."

      {nil, noun, args} ->
        "Processes #{noun} #{args}."

      {verb, nil, ""} ->
        "#{String.capitalize(verb)}."

      {verb, noun, ""} when not is_nil(verb) ->
        "#{String.capitalize(verb)} #{noun}."


      {verb, noun, args} ->
        "#{String.capitalize(verb)} #{noun} #{args}."
    end
  end

  defp infer_verb(name) do
    name_str = to_string(name)

    cond do
      String.starts_with?(name_str, "get_") -> "gets"
      String.starts_with?(name_str, "fetch_") -> "fetches"
      String.starts_with?(name_str, "find_") -> "finds"
      String.starts_with?(name_str, "list_") -> "lists"
      String.starts_with?(name_str, "create_") -> "creates"
      String.starts_with?(name_str, "build_") -> "builds"
      String.starts_with?(name_str, "new_") -> "creates new"
      String.starts_with?(name_str, "update_") -> "updates"
      String.starts_with?(name_str, "delete_") -> "deletes"
      String.starts_with?(name_str, "remove_") -> "removes"
      String.starts_with?(name_str, "add_") -> "adds"
      String.starts_with?(name_str, "insert_") -> "inserts"
      String.starts_with?(name_str, "put_") -> "puts"
      String.starts_with?(name_str, "set_") -> "sets"
      String.starts_with?(name_str, "validate_") -> "validates"
      String.starts_with?(name_str, "check_") -> "checks"
      String.starts_with?(name_str, "verify_") -> "verifies"
      String.starts_with?(name_str, "parse_") -> "parses"
      String.starts_with?(name_str, "encode_") -> "encodes"
      String.starts_with?(name_str, "decode_") -> "decodes"
      String.starts_with?(name_str, "serialize_") -> "serializes"
      String.starts_with?(name_str, "deserialize_") -> "deserializes"
      String.starts_with?(name_str, "transform_") -> "transforms"
      String.starts_with?(name_str, "convert_") -> "converts"
      String.starts_with?(name_str, "map_") -> "maps"
      String.starts_with?(name_str, "filter_") -> "filters"
      String.starts_with?(name_str, "reduce_") -> "reduces"
      String.starts_with?(name_str, "sort_") -> "sorts"
      String.starts_with?(name_str, "count_") -> "counts"
      String.starts_with?(name_str, "calculate_") -> "calculates"
      String.starts_with?(name_str, "compute_") -> "computes"
      String.starts_with?(name_str, "is_") -> "checks if"
      String.starts_with?(name_str, "has_") -> "checks if has"
      String.starts_with?(name_str, "can_") -> "checks if can"
      String.starts_with?(name_str, "should_") -> "determines if should"
      String.starts_with?(name_str, "to_") -> "converts to"
      String.starts_with?(name_str, "from_") -> "creates from"
      String.starts_with?(name_str, "with_") -> "returns with"
      String.starts_with?(name_str, "without_") -> "returns without"
      String.starts_with?(name_str, "handle_") -> "handles"
      String.starts_with?(name_str, "process_") -> "processes"
      String.starts_with?(name_str, "run_") -> "runs"
      String.starts_with?(name_str, "execute_") -> "executes"
      String.starts_with?(name_str, "start_") -> "starts"
      String.starts_with?(name_str, "stop_") -> "stops"
      String.starts_with?(name_str, "init") -> "initializes"
      String.starts_with?(name_str, "load_") -> "loads"
      String.starts_with?(name_str, "save_") -> "saves"
      String.starts_with?(name_str, "read_") -> "reads"
      String.starts_with?(name_str, "write_") -> "writes"
      String.starts_with?(name_str, "open_") -> "opens"
      String.starts_with?(name_str, "close_") -> "closes"
      String.starts_with?(name_str, "connect_") -> "connects"
      String.starts_with?(name_str, "disconnect_") -> "disconnects"
      String.starts_with?(name_str, "send_") -> "sends"
      String.starts_with?(name_str, "receive_") -> "receives"
      String.starts_with?(name_str, "publish_") -> "publishes"
      String.starts_with?(name_str, "subscribe_") -> "subscribes"
      String.starts_with?(name_str, "emit_") -> "emits"
      String.starts_with?(name_str, "notify_") -> "notifies"
      String.ends_with?(name_str, "!") -> "#{String.slice(name_str, 0..-2//1)}s (raises on error)"
      String.ends_with?(name_str, "?") -> "checks"
      true -> nil
    end
  end

  defp infer_noun(name) do
    name_str = to_string(name)

    # Remove common prefixes to get the noun
    noun =
      name_str
      |> String.replace(
        ~r/^(get_|fetch_|find_|list_|create_|build_|new_|update_|delete_|remove_|add_|insert_|put_|set_|validate_|check_|verify_|parse_|encode_|decode_|serialize_|deserialize_|transform_|convert_|map_|filter_|reduce_|sort_|count_|calculate_|compute_|is_|has_|can_|should_|to_|from_|with_|without_|handle_|process_|run_|execute_|start_|stop_|init_|load_|save_|read_|write_|open_|close_|connect_|disconnect_|send_|receive_|publish_|subscribe_|emit_|notify_)/,
        ""
      )
      |> String.replace(~r/[!?]$/, "")

    if noun == name_str or noun == "" do
      nil
    else
      humanize(noun)
    end
  end

  defp describe_args([], _patterns), do: ""

  defp describe_args(arg_names, patterns) do
    args =
      Enum.zip(arg_names, patterns)
      |> Enum.map(fn {name, pattern} ->
        case pattern do
          {:var, _} -> "given #{humanize(name)}"
          {:map, _} -> "from the map"
          {:struct, mod} -> "from #{inspect(mod)} struct"
          {:list, _} -> "from the list"
          {:tuple, n} -> "from #{n}-element tuple"
          {:literal, :string} -> "for the string"
          {:literal, :integer} -> "for the number"
          _ -> ""
        end
      end)
      |> Enum.reject(&(&1 == ""))
      |> Enum.join(" and ")

    if args == "", do: "", else: args
  end

  defp humanize(name) when is_atom(name), do: humanize(to_string(name))

  defp humanize(name) when is_binary(name) do
    name
    |> String.replace("_", " ")
    |> String.downcase()
  end

  defp generate_examples(func, module, count) do
    # Generate diverse examples including edge cases
    base_examples =
      for i <- 1..min(count, 10) do
        generate_example(func, module, i)
      end

    # Add edge case examples if count allows
    edge_cases = generate_edge_case_examples(func, module, count - length(base_examples))

    (base_examples ++ edge_cases)
    |> Enum.take(count)
    |> Enum.with_index(1)
    |> Enum.map(fn {example, _idx} -> example end)
  end

  defp generate_example(func, module, variant) do
    args = generate_args(func.patterns, func.guard_types, variant)
    args_str = Enum.join(args, ", ")

    module_prefix =
      if module do
        "#{inspect(module)}."
      else
        ""
      end

    expected = infer_expected_output(func, variant)

    """
        iex> #{module_prefix}#{func.name}(#{args_str})
        #{expected}
    """
    |> String.trim()
  end

  defp generate_edge_case_examples(_func, _module, remaining) when remaining <= 0, do: []

  defp generate_edge_case_examples(func, module, remaining) do
    edge_cases = [
      :empty,
      nil,
      :negative,
      :zero,
      :large
    ]

    edge_cases
    |> Enum.take(remaining)
    |> Enum.map(fn edge_type ->
      generate_edge_case_example(func, module, edge_type)
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp generate_edge_case_example(func, module, edge_type) do
    args = generate_edge_case_args(func.patterns, edge_type)

    if args do
      args_str = Enum.join(args, ", ")
      module_prefix = if module, do: "#{inspect(module)}.", else: ""
      expected = infer_edge_case_output(func, edge_type)

      """
          iex> #{module_prefix}#{func.name}(#{args_str})
          #{expected}
      """
      |> String.trim()
    else
      nil
    end
  end

  defp generate_args(patterns, guard_types, variant) do
    Enum.map(patterns, fn pattern ->
      generate_arg_value(pattern, guard_types, variant)
    end)
  end

  defp generate_arg_value(pattern, guard_types, variant) do
    cond do
      :integer in guard_types -> Integer.to_string(variant * 10)
      :float in guard_types -> Float.to_string(variant * 1.5)
      :binary in guard_types -> "\"example_#{variant}\""
      :boolean in guard_types -> if(rem(variant, 2) == 0, do: "true", else: "false")
      :list in guard_types -> "[#{variant}, #{variant + 1}, #{variant + 2}]"
      :map in guard_types -> "%{key: #{variant}}"
      :atom in guard_types -> ":value_#{variant}"
      true -> generate_arg_from_pattern(pattern, variant)
    end
  end

  defp generate_arg_from_pattern({:var, name}, variant) do
    name_str = to_string(name)

    cond do
      String.contains?(name_str, "id") -> "\"id_#{variant}\""
      String.contains?(name_str, "name") -> "\"name_#{variant}\""
      String.contains?(name_str, "count") -> Integer.to_string(variant)
      String.contains?(name_str, "number") -> Integer.to_string(variant * 10)
      String.contains?(name_str, "list") -> "[#{variant}]"
      String.contains?(name_str, "map") -> "%{}"
      String.contains?(name_str, "opts") -> "[]"
      String.contains?(name_str, "options") -> "[]"
      String.contains?(name_str, "config") -> "%{}"
      String.contains?(name_str, "path") -> "\"/path/to/file_#{variant}\""
      String.contains?(name_str, "url") -> "\"https://example.com/#{variant}\""
      String.contains?(name_str, "email") -> "\"user#{variant}@example.com\""
      String.contains?(name_str, "date") -> "~D[2024-01-0#{min(variant, 9)}]"
      String.contains?(name_str, "time") -> "~T[12:00:0#{min(variant, 9)}]"
      String.contains?(name_str, "datetime") -> "~U[2024-01-0#{min(variant, 9)} 12:00:00Z]"
      String.contains?(name_str, "pid") -> "self()"
      String.contains?(name_str, "ref") -> "make_ref()"
      String.contains?(name_str, "fun") -> "fn x -> x end"
      String.contains?(name_str, "callback") -> "fn x -> x end"
      String.contains?(name_str, "acc") -> "[]"
      String.contains?(name_str, "state") -> "%{}"
      String.contains?(name_str, "socket") -> "socket"
      String.contains?(name_str, "conn") -> "conn"
      String.contains?(name_str, "params") -> "%{}"
      String.contains?(name_str, "attrs") -> "%{}"
      String.contains?(name_str, "changeset") -> "changeset"
      name == :_ -> "_"
      true -> "arg_#{variant}"
    end
  end

  defp generate_arg_from_pattern({:map, _}, _variant), do: "%{key: \"value\"}"
  defp generate_arg_from_pattern({:struct, mod}, _variant), do: "%#{inspect(mod)}{}"
  defp generate_arg_from_pattern({:list, n}, _variant), do: inspect(Enum.to_list(1..n))
  defp generate_arg_from_pattern({:tuple, 2}, variant), do: "{:ok, #{variant}}"
  defp generate_arg_from_pattern({:tuple, 3}, variant), do: "{:ok, #{variant}, []}"

  defp generate_arg_from_pattern({:tuple, n}, variant),
    do: "{#{Enum.map_join(1..n, ", ", fn _ -> variant end)}}"

  defp generate_arg_from_pattern({:literal, :string}, variant), do: "\"literal_#{variant}\""
  defp generate_arg_from_pattern({:literal, :integer}, _variant), do: "42"
  defp generate_arg_from_pattern({:literal, :float}, _variant), do: "3.14"
  defp generate_arg_from_pattern({:literal, :atom}, _variant), do: ":value"
  defp generate_arg_from_pattern({:match, _pattern}, variant), do: "match_#{variant}"
  defp generate_arg_from_pattern(:unknown, variant), do: "arg_#{variant}"

  defp generate_edge_case_args(patterns, edge_type) do
    args =
      Enum.map(patterns, fn pattern ->
        case {pattern, edge_type} do
          {{:list, _}, :empty} -> "[]"
          {{:map, _}, :empty} -> "%{}"
          {{:var, name}, :empty} when name in [:list, :items, :elements] -> "[]"
          {{:var, _name}, nil} -> "nil"
          {{:var, name}, :zero} when name in [:count, :number, :n, :size] -> "0"
          {{:var, name}, :negative} when name in [:count, :number, :n] -> "-1"
          {{:var, name}, :large} when name in [:count, :number, :n] -> "1_000_000"
          _ -> nil
        end
      end)

    if Enum.all?(args, &is_nil/1), do: nil, else: args
  end

  defp infer_expected_output(func, variant) do
    name_str = to_string(func.name)

    cond do
      String.ends_with?(name_str, "?") -> if(rem(variant, 2) == 0, do: "true", else: "false")
      String.starts_with?(name_str, "is_") -> "true"
      String.starts_with?(name_str, "has_") -> "true"
      String.starts_with?(name_str, "can_") -> "true"
      String.starts_with?(name_str, "count_") -> "#{variant}"
      String.starts_with?(name_str, "list_") -> "[...]"
      String.starts_with?(name_str, "get_") -> "{:ok, result}"
      String.starts_with?(name_str, "fetch_") -> "{:ok, result}"
      String.starts_with?(name_str, "find_") -> "{:ok, result}"
      String.starts_with?(name_str, "create_") -> "{:ok, struct}"
      String.starts_with?(name_str, "build_") -> "%{...}"
      String.starts_with?(name_str, "new_") -> "%{...}"
      String.starts_with?(name_str, "update_") -> "{:ok, updated}"
      String.starts_with?(name_str, "delete_") -> ":ok"
      String.starts_with?(name_str, "validate_") -> "{:ok, validated}"
      String.starts_with?(name_str, "parse_") -> "{:ok, parsed}"
      String.starts_with?(name_str, "to_") -> "converted_value"
      String.starts_with?(name_str, "from_") -> "created_value"
      func.arity == 0 -> ":ok"
      true -> "result"
    end
  end

  defp infer_edge_case_output(_func, edge_type) do
    case edge_type do
      :empty -> "[]"
      nil -> "{:error, :nil_input}"
      :zero -> "0"
      :negative -> "{:error, :negative_value}"
      :large -> "{:ok, result}"
    end
  end
end
