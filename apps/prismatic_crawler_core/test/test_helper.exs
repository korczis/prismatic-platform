ExUnit.start()

# Load support files if they exist
Code.require_file("support/crawler_helpers.ex", __DIR__)

# Ensure required applications are started for crawler tests
Application.ensure_all_started(:httpoison)
Application.ensure_all_started(:floki)

defmodule PrismaticCrawlerCoreASTHelper do
  @moduledoc """
  AST (Abstract Syntax Tree) helper patterns for Prismatic Crawler Core testing.

  Propagated from Enhanced Test Suite Template - provides:
  - Dynamic parser generation and code evaluation
  - AST-based pattern extraction utilities
  - HTML/data structure validation and transformation
  - Dynamic selector and extraction rule creation
  - Code analysis and inspection for scraped content
  - Runtime code generation for adaptive crawling

  Based on AIAD Enhanced AST Helper Template (mycelial propagation).
  Specialized for web crawler and data extraction use cases.
  """

  import ExUnit.Assertions

  @doc """
  Evaluates crawler code and returns both result and AST for analysis.

  Useful for testing dynamic extraction rules and parsing logic.
  """
  def eval_and_analyze(code_string, bindings \\ [], opts \\ []) do
    file = Keyword.get(opts, :file, "crawler_code.ex")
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
  Creates a test extraction module with the given parser code.

  Useful for testing dynamic parser generation from scraped content.
  """
  def create_extraction_module(module_name, parser_code, opts \\ []) when is_atom(module_name) do
    full_code = """
    defmodule #{module_name} do
      #{parser_code}
    end
    """

    case eval_and_analyze(full_code, [], opts) do
      {:ok, %{result: {result, _}}} ->
        # Verify module was created
        case Code.ensure_loaded(module_name) do
          {:module, ^module_name} -> {:ok, module_name, result}
          {:error, reason} -> {:error, {:module_not_loaded, reason}}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Traverses AST and finds extraction patterns matching the given criteria.

  Useful for analyzing dynamic selector generation and parser patterns.
  """
  def find_extraction_patterns(ast, pattern_fn) when is_function(pattern_fn, 1) do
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
  Asserts that crawler code generates expected extraction pattern.

  Validates that dynamically generated parsers follow expected patterns.
  """
  def assert_extraction_pattern(code, expected_pattern_fn)
      when is_function(expected_pattern_fn, 1) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        if expected_pattern_fn.(ast) do
          ast
        else
          flunk("Extraction pattern mismatch for code: #{code}\nAST: #{inspect(ast)}")
        end

      {:error, reason} ->
        flunk("Failed to parse crawler code to AST: #{inspect(reason)}")
    end
  end

  @doc """
  Validates dynamic selector function definition in extraction AST.

  Ensures generated selector functions have correct arity and structure.
  """
  def assert_selector_function(code, expected_function_name, expected_arity \\ nil) do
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

    case assert_extraction_pattern(code, fn ast ->
           find_extraction_patterns(ast, pattern_fn) |> length() > 0
         end) do
      ast ->
        found_functions = find_extraction_patterns(ast, pattern_fn)

        assert length(found_functions) > 0,
               "Selector function #{expected_function_name}/#{expected_arity || "?"} not found in AST"

        found_functions

      error ->
        error
    end
  end

  @doc """
  Validates CSS selector or XPath expression definition in AST.

  Ensures dynamically generated selectors are properly structured.
  """
  def assert_selector_definition(code, selector_name) when is_atom(selector_name) do
    pattern_fn = fn
      {:@, _meta, [{^selector_name, _ctx, _value}]} -> true
      {:def, _meta, [{^selector_name, _ctx, _args}, _body]} -> true
      _ -> false
    end

    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        found_selectors = find_extraction_patterns(ast, pattern_fn)

        assert length(found_selectors) > 0,
               "Selector definition #{selector_name} not found in code"

        found_selectors

      {:error, reason} ->
        flunk("Failed to parse code: #{inspect(reason)}")
    end
  end

  @doc """
  Transforms crawler AST using the given transformation function.

  Useful for modifying dynamically generated extraction rules.
  """
  def transform_extraction_ast(code, transform_fn) when is_function(transform_fn, 1) do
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
  Validates that extraction code compiles for crawler runtime.

  Ensures dynamically generated parser code is syntactically valid.
  """
  def assert_extraction_compiles(code, opts \\ []) do
    file = Keyword.get(opts, :file, "extraction_code.ex")

    case Code.string_to_quoted(code, file: file) do
      {:ok, ast} ->
        # Additional compilation validation for crawler-specific patterns
        try do
          # Try to format the AST back to ensure it's valid
          _formatted = Macro.to_string(ast)
          {:ok, ast}
        rescue
          e -> flunk("Extraction code compiles to AST but AST is malformed: #{inspect(e)}")
        end

      {:error, {line, error, token}} ->
        flunk("Extraction code compilation failed at line #{line}: #{error} #{token}")

      {:error, reason} ->
        flunk("Extraction code compilation failed: #{inspect(reason)}")
    end
  end

  @doc """
  Extracts all field names from extraction code for validation.

  Useful for analyzing dynamically generated field extraction patterns.
  """
  def extract_field_names(code) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        pattern_fn = fn
          {field_name, _meta, context} when is_atom(field_name) and is_atom(context) ->
            # This could be a field variable (context is non-nil atom)
            String.starts_with?(Atom.to_string(field_name), "field_") or
              String.ends_with?(Atom.to_string(field_name), "_field")

          _ ->
            false
        end

        field_vars = find_extraction_patterns(ast, pattern_fn)
        field_names = Enum.map(field_vars, fn {name, _meta, _context} -> name end)
        {:ok, Enum.uniq(field_names)}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates extraction code follows expected parser expansion patterns.

  Ensures generated parser macros expand correctly for crawler runtime.
  """
  def assert_parser_expansion(code, expected_expanded_pattern_fn) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        try do
          # Expand macros
          expanded_ast = Macro.expand(ast, __ENV__)

          if expected_expanded_pattern_fn.(expanded_ast) do
            expanded_ast
          else
            flunk(
              "Parser macro expansion result doesn't match expected pattern.\nExpanded: #{inspect(expanded_ast)}"
            )
          end
        rescue
          e -> flunk("Parser macro expansion failed: #{inspect(e)}")
        end

      {:error, reason} ->
        flunk("Failed to parse extraction code: #{inspect(reason)}")
    end
  end

  @doc """
  Validates HTML/data structure parsing patterns in AST.

  Ensures generated parsers correctly handle target data structures.
  """
  def assert_data_structure_parser(code, expected_structure_type) do
    structure_patterns = %{
      html: fn ast ->
        find_extraction_patterns(ast, fn
          {:call, _meta, [{:atom, _meta2, :Floki}, {:atom, _meta3, _}], _args} -> true
          _ -> false
        end)
        |> length() > 0
      end,
      json: fn ast ->
        find_extraction_patterns(ast, fn
          {:call, _meta, [{:atom, _meta2, :Jason}, {:atom, _meta3, _}], _args} -> true
          _ -> false
        end)
        |> length() > 0
      end,
      css: fn ast ->
        find_extraction_patterns(ast, fn
          {:binary, _meta, _value} -> true
          _ -> false
        end)
        |> length() > 0
      end
    }

    pattern_fn = Map.get(structure_patterns, expected_structure_type)

    if pattern_fn do
      assert_extraction_pattern(code, pattern_fn)
    else
      flunk("Unknown data structure type: #{expected_structure_type}")
    end
  end

  @doc """
  Helper for cleaning up dynamically created extraction modules during tests.

  Prevents memory leaks from temporary parser modules.
  """
  def cleanup_extraction_modules(module_names) when is_list(module_names) do
    Enum.each(module_names, fn module_name ->
      if Code.ensure_loaded?(module_name) do
        # Remove module from code server (best effort)
        :code.delete(module_name)
        :code.purge(module_name)
      end
    end)
  end

  @doc """
  Creates test extraction rules from HTML content for validation.

  Generates dynamic parsing rules based on sample HTML structure.
  """
  def generate_extraction_rules(html_content, field_mappings) do
    rules =
      Enum.map(field_mappings, fn {field_name, css_selector} ->
        """
        def extract_#{field_name}(html) do
          Floki.find(html, "#{css_selector}")
          |> Floki.text()
          |> String.trim()
        end
        """
      end)

    joined_rules = Enum.join(rules, "\n\n")

    module_code = """
    @moduledoc "Dynamic extraction rules generated from HTML analysis"

    import Floki

    #{joined_rules}

    def extract_all(html) do
      %{
    #{Enum.map(field_mappings, fn {field_name, _} -> "    #{field_name}: extract_#{field_name}(html)" end) |> Enum.join(",\n")}
      }
    end
    """

    {:ok, module_code}
  end
end
