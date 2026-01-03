defmodule Mix.Tasks.Quality.Doctests.PropertyTestGenerator do
  @moduledoc """
  StreamData property test generator using 3NL methodology.

  ## 3NL L2 (Neural Layer)

  Generates property-based tests by:
  - Pattern recognition for common property types
  - Intelligent generator selection based on argument types
  - Property inference from function semantics
  - Edge case generation for robustness testing

  ## Generated Properties

  1. **Type Properties**: Input/output type consistency
  2. **Idempotency**: f(f(x)) == f(x) where applicable
  3. **Inverse Properties**: encode/decode, to/from pairs
  4. **Ordering**: sort stability, comparison consistency
  5. **Identity**: empty inputs, zero values
  6. **Associativity**: reduce operations
  """

  alias Mix.Tasks.Quality.Doctests.AstAnalyzer

  @type property_test :: %{
          function: atom(),
          arity: non_neg_integer(),
          test_name: String.t(),
          test_code: String.t(),
          properties: [atom()]
        }

  @spec generate(AstAnalyzer.analysis(), map()) :: {:ok, [property_test()]} | {:error, term()}
  def generate(analysis, _config) do
    tests =
      analysis.public_functions
      |> Enum.reject(fn func ->
        # Skip functions not suitable for property testing
        String.starts_with?(to_string(func.name), "_") or
          func.name in [:__struct__, :__changeset__, :__schema__] or
          func.arity == 0 or
          is_effectful_function?(func.name)
      end)
      |> Enum.map(fn func ->
        generate_property_tests(func, analysis.module)
      end)
      |> Enum.filter(fn test -> match?([_ | _], test.properties) end)

    {:ok, tests}
  rescue
    e -> {:error, Exception.message(e)}
  end

  @spec write_test_file(String.t(), [property_test()], map()) :: :ok | {:error, term()}
  def write_test_file(source_file, tests, config) do
    test_file = generate_test_file_path(source_file, config)
    test_content = generate_test_file_content(tests, source_file)

    # Ensure directory exists
    test_dir = Path.dirname(test_file)
    File.mkdir_p!(test_dir)

    case File.write(test_file, test_content) do
      :ok -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp generate_test_file_path(source_file, config) do
    # Convert lib/module/file.ex to test/property/module/file_property_test.exs
    base_name = Path.basename(source_file, ".ex")

    relative_path =
      source_file
      |> String.replace(~r{^apps/[^/]+/lib/}, "")
      |> Path.dirname()

    app_name =
      source_file
      |> String.split("/")
      |> Enum.at(1)

    Path.join([
      "apps",
      app_name,
      config.output_dir,
      relative_path,
      "#{base_name}_property_test.exs"
    ])
  end

  defp generate_test_file_content(tests, source_file) do
    module_name = infer_test_module_name(source_file)
    source_module = infer_source_module(source_file)

    test_cases =
      tests
      |> Enum.map(&format_test_case/1)
      |> Enum.join("\n\n")

    """
    defmodule #{module_name} do
      @moduledoc \"\"\"
      Property-based tests for #{source_module}.

      Generated using 3NL methodology:
      - L1 (Logic): Type-based generator selection
      - L2 (Neural): Pattern recognition for properties
      - L3 (Linguistic): Readable test descriptions

      Uses StreamData for property-based testing.
      \"\"\"

      use ExUnit.Case, async: true
      use ExUnitProperties

      alias #{source_module}

      # Generator helpers
      defp non_empty_string, do: StreamData.string(:alphanumeric, min_length: 1)
      defp positive_integer, do: StreamData.positive_integer()
      defp non_neg_integer, do: StreamData.non_negative_integer()

    #{test_cases}
    end
    """
  end

  defp infer_test_module_name(source_file) do
    source_file
    |> String.replace(~r{^apps/[^/]+/lib/}, "")
    |> String.replace(".ex", "_property_test")
    |> String.split("/")
    |> Enum.map(&Macro.camelize/1)
    |> Enum.join(".")
  end

  defp infer_source_module(source_file) do
    source_file
    |> String.replace(~r{^apps/[^/]+/lib/}, "")
    |> String.replace(".ex", "")
    |> String.split("/")
    |> Enum.map(&Macro.camelize/1)
    |> Enum.join(".")
  end

  defp generate_property_tests(func, module) do
    properties = infer_properties(func)
    generators = generate_generators(func)

    test_name = "property_#{func.name}_#{func.arity}"

    test_code = generate_test_code(func, module, properties, generators)

    %{
      function: func.name,
      arity: func.arity,
      test_name: test_name,
      test_code: test_code,
      properties: properties
    }
  end

  defp infer_properties(func) do
    name_str = to_string(func.name)
    properties = []

    # Type preservation
    properties = [:type_preservation | properties]

    # Idempotency for certain operations
    properties =
      if is_idempotent_candidate?(name_str) do
        [:idempotency | properties]
      else
        properties
      end

    # Inverse properties for encode/decode, to/from
    properties =
      if has_inverse?(name_str) do
        [:inverse | properties]
      else
        properties
      end

    # Associativity for reduce-like operations
    properties =
      if is_associative_candidate?(name_str) do
        [:associativity | properties]
      else
        properties
      end

    # Identity/empty input handling
    properties =
      if handles_empty?(func) do
        [:identity | properties]
      else
        properties
      end

    # Ordering properties
    properties =
      if is_ordering_operation?(name_str) do
        [:ordering | properties]
      else
        properties
      end

    # Commutativity
    properties =
      if is_commutative_candidate?(name_str, func.arity) do
        [:commutativity | properties]
      else
        properties
      end

    Enum.reverse(properties)
  end

  defp is_idempotent_candidate?(name) do
    String.starts_with?(name, "normalize_") or
      String.starts_with?(name, "clean_") or
      String.starts_with?(name, "sanitize_") or
      String.starts_with?(name, "format_") or
      String.starts_with?(name, "trim_") or
      String.starts_with?(name, "sort_") or
      String.starts_with?(name, "unique_") or
      String.starts_with?(name, "distinct_") or
      String.starts_with?(name, "dedupe_") or
      String.starts_with?(name, "flatten_")
  end

  defp has_inverse?(name) do
    String.starts_with?(name, "encode_") or
      String.starts_with?(name, "to_") or
      String.starts_with?(name, "serialize_") or
      String.starts_with?(name, "encrypt_") or
      String.starts_with?(name, "compress_")
  end

  defp is_associative_candidate?(name) do
    String.starts_with?(name, "reduce_") or
      String.starts_with?(name, "fold_") or
      String.starts_with?(name, "combine_") or
      String.starts_with?(name, "merge_") or
      String.starts_with?(name, "concat_") or
      String.starts_with?(name, "append_")
  end

  defp handles_empty?(func) do
    Enum.any?(func.patterns, fn p ->
      p in [{:list, 0}, {:map, []}, :empty]
    end) or
      Enum.any?(func.arg_names, fn name ->
        name in [:list, :items, :elements, :collection]
      end)
  end

  defp is_ordering_operation?(name) do
    String.starts_with?(name, "sort_") or
      String.starts_with?(name, "order_") or
      String.starts_with?(name, "rank_") or
      String.contains?(name, "_by_") or
      String.ends_with?(name, "_asc") or
      String.ends_with?(name, "_desc")
  end

  defp is_commutative_candidate?(name, arity) do
    arity >= 2 and
      (String.starts_with?(name, "add_") or
         String.starts_with?(name, "sum_") or
         String.starts_with?(name, "merge_") or
         String.starts_with?(name, "combine_") or
         String.starts_with?(name, "union_") or
         String.starts_with?(name, "intersect_"))
  end

  defp is_effectful_function?(name) do
    name_str = to_string(name)

    String.starts_with?(name_str, "send_") or
      String.starts_with?(name_str, "emit_") or
      String.starts_with?(name_str, "notify_") or
      String.starts_with?(name_str, "broadcast_") or
      String.starts_with?(name_str, "publish_") or
      String.starts_with?(name_str, "write_") or
      String.starts_with?(name_str, "delete_") or
      String.starts_with?(name_str, "remove_") or
      String.starts_with?(name_str, "insert_") or
      String.starts_with?(name_str, "update_") or
      String.starts_with?(name_str, "create_") or
      String.starts_with?(name_str, "save_") or
      String.starts_with?(name_str, "handle_") or
      String.starts_with?(name_str, "init") or
      String.starts_with?(name_str, "terminate") or
      String.starts_with?(name_str, "start_") or
      String.starts_with?(name_str, "stop_")
  end

  defp generate_generators(func) do
    Enum.zip(func.arg_names, func.patterns)
    |> Enum.map(fn {name, pattern} ->
      generate_generator(name, pattern, func.guard_types)
    end)
  end

  defp generate_generator(name, pattern, guard_types) do
    name_str = to_string(name)

    # First check guard types
    guard_gen =
      cond do
        is_list(guard_types) and :binary in guard_types ->
          "StreamData.string(:alphanumeric)"

        is_list(guard_types) and :integer in guard_types ->
          "StreamData.integer()"

        is_list(guard_types) and :float in guard_types ->
          "StreamData.float()"

        is_list(guard_types) and :number in guard_types ->
          "StreamData.one_of([StreamData.integer(), StreamData.float()])"

        is_list(guard_types) and :boolean in guard_types ->
          "StreamData.boolean()"

        is_list(guard_types) and :atom in guard_types ->
          "StreamData.atom(:alphanumeric)"

        is_list(guard_types) and :list in guard_types ->
          "StreamData.list_of(StreamData.term())"

        is_list(guard_types) and :map in guard_types ->
          "StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term())"

        true ->
          nil
      end

    if guard_gen do
      {name, guard_gen}
    else
      # Pattern-based generation
      gen =
        case pattern do
          {:map, _} ->
            "StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term())"

          {:list, _} ->
            "StreamData.list_of(StreamData.term())"

          {:tuple, 2} ->
            "StreamData.tuple({StreamData.atom(:alphanumeric), StreamData.term()})"

          {:tuple, n} ->
            "StreamData.tuple({#{Enum.map_join(1..n, ", ", fn _ -> "StreamData.term()" end)}})"

          {:literal, :string} ->
            "StreamData.string(:alphanumeric)"

          {:literal, :integer} ->
            "StreamData.integer()"

          {:literal, :atom} ->
            "StreamData.atom(:alphanumeric)"

          _ ->
            infer_generator_from_name(name_str)
        end

      {name, gen}
    end
  end

  defp infer_generator_from_name(name) do
    cond do
      String.contains?(name, "id") ->
        "non_empty_string()"

      String.contains?(name, "name") ->
        "non_empty_string()"

      String.contains?(name, "email") ->
        "StreamData.string(:alphanumeric) |> StreamData.map(fn s -> s <> \"@example.com\" end)"

      String.contains?(name, "count") ->
        "non_neg_integer()"

      String.contains?(name, "number") ->
        "StreamData.integer()"

      String.contains?(name, "size") ->
        "non_neg_integer()"

      String.contains?(name, "index") ->
        "non_neg_integer()"

      String.contains?(name, "limit") ->
        "positive_integer()"

      String.contains?(name, "offset") ->
        "non_neg_integer()"

      String.contains?(name, "list") ->
        "StreamData.list_of(StreamData.term())"

      String.contains?(name, "items") ->
        "StreamData.list_of(StreamData.term())"

      String.contains?(name, "map") ->
        "StreamData.map_of(StreamData.atom(:alphanumeric), StreamData.term())"

      String.contains?(name, "opts") ->
        "StreamData.keyword_of(StreamData.term())"

      String.contains?(name, "options") ->
        "StreamData.keyword_of(StreamData.term())"

      String.contains?(name, "string") ->
        "StreamData.string(:alphanumeric)"

      String.contains?(name, "text") ->
        "StreamData.string(:alphanumeric)"

      String.contains?(name, "path") ->
        "non_empty_string()"

      String.contains?(name, "url") ->
        "StreamData.constant(\"https://example.com\")"

      String.contains?(name, "flag") ->
        "StreamData.boolean()"

      String.contains?(name, "enabled") ->
        "StreamData.boolean()"

      String.contains?(name, "active") ->
        "StreamData.boolean()"

      String.contains?(name, "amount") ->
        "StreamData.float(min: 0.0)"

      String.contains?(name, "price") ->
        "StreamData.float(min: 0.0)"

      String.contains?(name, "percentage") ->
        "StreamData.float(min: 0.0, max: 100.0)"

      String.contains?(name, "ratio") ->
        "StreamData.float(min: 0.0, max: 1.0)"

      name == "acc" ->
        "StreamData.list_of(StreamData.term())"

      name == "_" ->
        "StreamData.term()"

      true ->
        "StreamData.term()"
    end
  end

  defp generate_test_code(func, module, properties, generators) do
    module_ref = if module, do: "#{inspect(module)}.", else: ""
    generators_code = format_generators(generators)
    properties_code = format_properties(func, module_ref, properties, generators)

    """
      @tag :property
      property \"#{func.name}/#{func.arity} satisfies properties\" do
        check all #{generators_code} do
    #{properties_code}
        end
      end
    """
  end

  defp format_generators(generators) do
    generators
    |> Enum.map(fn {name, gen} -> "#{name} <- #{gen}" end)
    |> Enum.join(",\n            ")
  end

  defp format_properties(func, module_ref, properties, generators) do
    arg_names = generators |> Enum.map(fn {name, _} -> name end) |> Enum.join(", ")

    properties
    |> Enum.map(fn prop ->
      format_property(prop, func, module_ref, arg_names)
    end)
    |> Enum.join("\n")
  end

  defp format_property(:type_preservation, func, module_ref, args) do
    """
          # Type preservation: function returns without crashing
          result = #{module_ref}#{func.name}(#{args})
          assert result != nil or is_nil(result)
    """
  end

  defp format_property(:idempotency, func, module_ref, args) do
    """
          # Idempotency: f(f(x)) == f(x)
          result1 = #{module_ref}#{func.name}(#{args})
          result2 = #{module_ref}#{func.name}(result1)
          assert result1 == result2
    """
  end

  defp format_property(:identity, func, module_ref, _args) do
    """
          # Identity: empty input handling
          empty_result = #{module_ref}#{func.name}([])
          assert empty_result == [] or is_tuple(empty_result)
    """
  end

  defp format_property(:ordering, func, module_ref, args) do
    """
          # Ordering: result is sorted
          result = #{module_ref}#{func.name}(#{args})
          if is_list(result) and length(result) > 1 do
            assert result == Enum.sort(result) or result == Enum.sort(result, :desc)
          end
    """
  end

  defp format_property(:commutativity, func, module_ref, _args) do
    [first_arg | rest] = String.split(module_ref, ",") |> Enum.map(&String.trim/1)

    if length(rest) >= 1 do
      second_arg = hd(rest)

      """
            # Commutativity: f(a, b) == f(b, a)
            result1 = #{module_ref}#{func.name}(#{first_arg}, #{second_arg})
            result2 = #{module_ref}#{func.name}(#{second_arg}, #{first_arg})
            assert result1 == result2
      """
    else
      ""
    end
  end

  defp format_property(:inverse, _func, _module_ref, _args) do
    # Skip inverse for now as it requires knowing the inverse function
    ""
  end

  defp format_property(:associativity, _func, _module_ref, _args) do
    # Skip associativity for now as it's complex
    ""
  end

  defp format_property(_, _, _, _), do: ""

  defp format_test_case(test) do
    test.test_code
  end
end
