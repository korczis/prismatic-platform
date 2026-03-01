ExUnit.start(exclude: [:requires_platform, :external])

# Support files in test/support/ are auto-compiled via elixirc_paths(:test)
# No need to manually load them with Code.require_file

# Ensure required applications for OSINT operations.
# Guard against missing optional dependencies gracefully.
for app <- [:httpoison, :telemetry, :phoenix_pubsub] do
  case Application.ensure_all_started(app) do
    {:ok, _} -> :ok
    {:error, _} -> :ok
  end
end

defmodule PrismaticOsintCoreASTHelper do
  @moduledoc """
  AST (Abstract Syntax Tree) helper patterns for Prismatic OSINT Core testing.

  Propagated from Enhanced Test Suite Template - provides:
  - Dynamic investigation rule generation and code evaluation
  - AST-based pattern extraction for intelligence analysis
  - Provider/source behavior validation and transformation
  - Dynamic finding schema creation and validation
  - Code analysis for OSINT data structures
  - Runtime code generation for adaptive investigations

  Based on AIAD Enhanced AST Helper Template (mycelial propagation).
  Specialized for OSINT intelligence gathering and analysis use cases.
  """

  import ExUnit.Assertions
  # Finding alias kept for generate_investigation_rules and assert_valid_finding_creation
  alias PrismaticOsintCore.Schemas.Finding
  _ = Finding

  @doc """
  Evaluates OSINT investigation code and returns both result and AST.

  Useful for testing dynamic investigation rules and provider logic.
  """
  def eval_and_analyze(code_string, bindings \\ [], opts \\ []) do
    file = Keyword.get(opts, :file, "osint_code.ex")
    line = Keyword.get(opts, :line, 1)

    try do
      # Parse to AST first
      {:ok, ast} = Code.string_to_quoted(code_string, file: file, line: line)

      # Evaluate the code
      {result, new_bindings} = Code.eval_string(code_string, bindings, file: file, line: line)

      {:ok,
       %{
         result: result,
         bindings: new_bindings,
         ast: ast,
         code: code_string
       }}
    rescue
      e -> {:error, {:evaluation_failed, e}}
    end
  end

  @doc """
  Creates a test OSINT provider module with the given behavior implementation.

  Useful for testing dynamic provider generation from investigation specs.
  """
  def create_provider_module(module_name, provider_code, opts \\ []) when is_atom(module_name) do
    full_code = """
    defmodule #{module_name} do
      @behaviour PrismaticOsintCore.Behaviours.Provider

      #{provider_code}
    end
    """

    case eval_and_analyze(full_code, [], opts) do
      {:ok, %{result: {result, _}}} ->
        # Verify module was created and implements behavior
        case Code.ensure_loaded(module_name) do
          {:module, ^module_name} ->
            validate_provider_behavior(module_name)
            {:ok, module_name, result}

          {:error, reason} ->
            {:error, {:module_not_loaded, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Creates a test OSINT source module with the given behavior implementation.

  Useful for testing dynamic source generation from intelligence specs.
  """
  def create_source_module(module_name, source_code, opts \\ []) when is_atom(module_name) do
    full_code = """
    defmodule #{module_name} do
      @behaviour PrismaticOsintCore.Behaviours.Source

      #{source_code}
    end
    """

    case eval_and_analyze(full_code, [], opts) do
      {:ok, %{result: {result, _}}} ->
        case Code.ensure_loaded(module_name) do
          {:module, ^module_name} ->
            validate_source_behavior(module_name)
            {:ok, module_name, result}

          {:error, reason} ->
            {:error, {:module_not_loaded, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Traverses AST and finds OSINT investigation patterns.

  Useful for analyzing dynamic investigation rule generation.
  """
  def find_investigation_patterns(ast, pattern_fn) when is_function(pattern_fn, 1) do
    found_patterns = []

    traverse_result =
      Macro.prewalk(ast, found_patterns, fn node, acc ->
        if pattern_fn.(node) do
          {node, [node | acc]}
        else
          {node, acc}
        end
      end)

    case traverse_result do
      {_ast, patterns} -> Enum.reverse(patterns)
      error -> {:error, {:traversal_failed, error}}
    end
  end

  @doc """
  Asserts that OSINT code generates expected investigation pattern.

  Validates that dynamically generated investigation rules follow patterns.
  """
  def assert_investigation_pattern(code, expected_pattern_fn)
      when is_function(expected_pattern_fn, 1) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        if expected_pattern_fn.(ast) do
          ast
        else
          flunk("Investigation pattern mismatch for code: #{code}\nAST: #{inspect(ast)}")
        end

      {:error, reason} ->
        flunk("Failed to parse OSINT code to AST: #{inspect(reason)}")
    end
  end

  @doc """
  Validates provider behavior function definition in OSINT AST.

  Ensures generated provider functions have correct arity and structure.
  """
  def assert_provider_function(code, expected_function_name, expected_arity \\ nil) do
    pattern_fn = fn
      {:def, _meta, [{^expected_function_name, _ctx, args}, _body]} when is_list(args) ->
        if expected_arity == nil or length(args) == expected_arity do
          true
        else
          false
        end

      {:def, _meta, [{^expected_function_name, _ctx, _}, _body]} when expected_arity == 0 ->
        true

      _ ->
        false
    end

    # assert_investigation_pattern always returns AST on success or calls flunk() on failure
    ast =
      assert_investigation_pattern(code, fn ast ->
        find_investigation_patterns(ast, pattern_fn) |> length() > 0
      end)

    found_functions = find_investigation_patterns(ast, pattern_fn)

    assert found_functions != [],
           "Provider function #{expected_function_name}/#{expected_arity || "?"} not found in AST"

    found_functions
  end

  @doc """
  Validates Finding schema definition in AST.

  Ensures dynamically generated findings are properly structured.
  """
  def assert_finding_definition(code, finding_field) when is_atom(finding_field) do
    pattern_fn = fn
      {:@, _meta, [{^finding_field, _ctx, _value}]} -> true
      {:def, _meta, [{^finding_field, _ctx, _args}, _body]} -> true
      {^finding_field, _meta, _value} -> true
      _ -> false
    end

    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        found_fields = find_investigation_patterns(ast, pattern_fn)

        assert found_fields != [],
               "Finding field #{finding_field} not found in code"

        found_fields

      {:error, reason} ->
        flunk("Failed to parse code: #{inspect(reason)}")
    end
  end

  @doc """
  Transforms OSINT AST using the given transformation function.

  Useful for modifying dynamically generated investigation rules.
  """
  def transform_investigation_ast(code, transform_fn) when is_function(transform_fn, 1) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        try do
          transformed_ast = transform_fn.(ast)
          transformed_code = Macro.to_string(transformed_ast)

          {:ok,
           %{
             original_ast: ast,
             transformed_ast: transformed_ast,
             original_code: code,
             transformed_code: transformed_code
           }}
        rescue
          e -> {:error, {:transformation_failed, e}}
        end

      {:error, reason} ->
        {:error, {:parse_failed, reason}}
    end
  end

  @doc """
  Validates that OSINT investigation code compiles for runtime.

  Ensures dynamically generated provider/source code is valid.
  """
  def assert_investigation_compiles(code, opts \\ []) do
    file = Keyword.get(opts, :file, "investigation_code.ex")

    case Code.string_to_quoted(code, file: file) do
      {:ok, ast} ->
        # Additional validation for OSINT-specific patterns
        try do
          _formatted = Macro.to_string(ast)
          {:ok, ast}
        rescue
          e -> flunk("Investigation code compiles to AST but AST is malformed: #{inspect(e)}")
        end

      {:error, {line, error, token}} ->
        flunk("Investigation code compilation failed at line #{line}: #{error} #{token}")

      {:error, reason} ->
        flunk("Investigation code compilation failed: #{inspect(reason)}")
    end
  end

  @doc """
  Extracts all source names from investigation code.

  Useful for analyzing dynamically generated source patterns.
  """
  def extract_source_names(code) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        pattern_fn = fn
          {source_name, _meta, context} when is_atom(source_name) and is_atom(context) ->
            source_str = Atom.to_string(source_name)

            String.contains?(source_str, "source") or
              String.contains?(source_str, "provider") or
              String.ends_with?(source_str, "_api")

          _ ->
            false
        end

        source_vars = find_investigation_patterns(ast, pattern_fn)
        source_names = Enum.map(source_vars, fn {name, _meta, _context} -> name end)
        {:ok, Enum.uniq(source_names)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates investigation code follows expected behavior expansion.

  Ensures generated OSINT behaviors expand correctly.
  """
  def assert_behavior_expansion(code, expected_expanded_pattern_fn) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        try do
          # Expand macros
          expanded_ast = Macro.expand(ast, __ENV__)

          if expected_expanded_pattern_fn.(expanded_ast) do
            expanded_ast
          else
            flunk(
              "OSINT behavior expansion doesn't match expected pattern.\nExpanded: #{inspect(expanded_ast)}"
            )
          end
        rescue
          e -> flunk("OSINT behavior expansion failed: #{inspect(e)}")
        end

      {:error, reason} ->
        flunk("Failed to parse investigation code: #{inspect(reason)}")
    end
  end

  @doc """
  Validates intelligence data structure patterns in AST.

  Ensures generated parsers handle OSINT data structures correctly.
  """
  def assert_intelligence_data_parser(code, expected_data_type) do
    data_patterns = %{
      finding: fn ast ->
        find_investigation_patterns(ast, fn
          {:%, _meta, [{:__aliases__, _meta2, [:Finding]}, _data]} -> true
          {:Finding, _meta, _args} -> true
          _ -> false
        end)
        |> length() > 0
      end,
      provider_result: fn ast ->
        find_investigation_patterns(ast, fn
          {:def, _meta, [{:run, _ctx, [_subject, _state]}, _body]} -> true
          _ -> false
        end)
        |> length() > 0
      end,
      source_result: fn ast ->
        find_investigation_patterns(ast, fn
          {:def, _meta, [{:search, _ctx, [_query | _]}, _body]} -> true
          _ -> false
        end)
        |> length() > 0
      end
    }

    pattern_fn = Map.get(data_patterns, expected_data_type)

    if pattern_fn do
      assert_investigation_pattern(code, pattern_fn)
    else
      flunk("Unknown OSINT data type: #{expected_data_type}")
    end
  end

  @doc """
  Helper for cleaning up dynamically created OSINT modules during tests.

  Prevents memory leaks from temporary provider/source modules.
  """
  def cleanup_investigation_modules(module_names) when is_list(module_names) do
    Enum.each(module_names, fn module_name ->
      if Code.ensure_loaded?(module_name) do
        # Remove module from code server (best effort)
        :code.delete(module_name)
        :code.purge(module_name)
      end
    end)
  end

  @doc """
  Creates test investigation rules from intelligence spec.

  Generates dynamic investigation rules based on intelligence requirements.
  """
  def generate_investigation_rules(target_spec, source_mappings) do
    rules =
      Enum.map(source_mappings, fn {source_name, query_template} ->
        """
        def investigate_#{source_name}(target) do
          query = #{inspect(query_template)}
          |> String.replace("{{target}}", target)

          case #{String.to_atom("#{source_name}_source")}.search(query) do
            {:ok, results} ->
              findings = Enum.map(results, fn result ->
                Finding.new(
                  title: result.title,
                  snippet: result.snippet,
                  source_ref: result.url,
                  category: :#{target_spec.category || :identity},
                  risk_level: :#{target_spec.risk_level || :low},
                  confidence: result.confidence || 0.5,
                  source_type: :#{target_spec.source_type || :registry},
                  metadata: %{source: "#{source_name}", target: target}
                )
              end)
              {:ok, findings}
            {:error, reason} ->
              {:error, reason}
          end
        end
        """
      end)

    joined_rules = Enum.join(rules, "\n\n")

    module_code = """
    @moduledoc "Dynamic investigation rules for #{target_spec.subject_type}"

    alias PrismaticOsintCore.Schemas.Finding

    #{joined_rules}

    def run_full_investigation(target) do
      results = [
    #{Enum.map(source_mappings, fn {source_name, _} -> "    investigate_#{source_name}(target)" end) |> Enum.join(",\n")}
      ]

      findings = results
      |> Enum.flat_map(fn
        {:ok, findings} -> findings
        {:error, _} -> []
      end)

      {:ok, findings}
    end
    """

    {:ok, module_code}
  end

  @doc """
  Validates Finding struct creation in code.

  Ensures dynamically generated Finding structs are valid.
  """
  def assert_valid_finding_creation(code) do
    pattern_fn = fn ast ->
      find_investigation_patterns(ast, fn
        {:%, _meta, [{:__aliases__, _meta2, [:Finding]}, {:%{}, _meta3, fields}]} ->
          # Check if required Finding fields are present
          field_keys = Enum.map(fields, fn {key, _value} -> key end)
          required_fields = [:title, :category, :risk_level, :confidence]
          Enum.all?(required_fields, fn field -> field in field_keys end)

        _ ->
          false
      end)
      |> length() > 0
    end

    assert_investigation_pattern(code, pattern_fn)
  end

  # Private helper functions

  defp validate_provider_behavior(module_name) do
    provider_callbacks = [:init, :run, :name]

    Enum.each(provider_callbacks, fn callback ->
      unless function_exported?(module_name, callback, callback_arity(callback)) do
        flunk("Provider module #{module_name} missing callback: #{callback}")
      end
    end)
  end

  defp validate_source_behavior(module_name) do
    source_callbacks = [:search, :get_details, :health_check, :rate_limit_info]

    Enum.each(source_callbacks, fn callback ->
      unless function_exported?(module_name, callback, callback_arity(callback)) do
        flunk("Source module #{module_name} missing callback: #{callback}")
      end
    end)
  end

  defp callback_arity(:init), do: 1
  defp callback_arity(:run), do: 2
  defp callback_arity(:name), do: 0
  defp callback_arity(:search), do: 2
  defp callback_arity(:get_details), do: 2
  defp callback_arity(:health_check), do: 0
  defp callback_arity(:rate_limit_info), do: 0
end
