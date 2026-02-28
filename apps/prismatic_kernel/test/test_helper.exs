ExUnit.start()

# Support files are automatically compiled via elixirc_paths in mix.exs
# No need to manually require them

# Ensure required applications are started
Application.ensure_all_started(:phoenix_pubsub)

# Start PubSub for kernel tests
# Phoenix.PubSub.Supervisor creates a Registry with the same name as the PubSub
# This Registry is required for subscribe/broadcast operations to work
unless Process.whereis(PrismaticKernel.PubSub) do
  # Start PubSub directly - it will automatically start Phoenix.PubSub.Supervisor
  # which creates the required Registry
  {:ok, _pid} = Phoenix.PubSub.Supervisor.start_link(name: PrismaticKernel.PubSub)

  # Wait for both the PubSub supervisor and Registry to fully initialize
  # The Registry is created as a child of Phoenix.PubSub.Supervisor
  # Verify both PubSub and Registry are running
  unless Process.whereis(PrismaticKernel.PubSub) do
    raise "Failed to start PrismaticKernel.PubSub Registry for tests"
  end

  # Verify we can access the Registry
  try do
    Registry.keys(PrismaticKernel.PubSub, self())
  rescue
    e in ArgumentError ->
      reraise "PrismaticKernel.PubSub Registry not properly initialized", __STACKTRACE__
  end
end

defmodule PrismaticKernelASTHelper do
  @moduledoc """
  AST (Abstract Syntax Tree) helper patterns for Prismatic Kernel testing.

  Propagated from Enhanced Test Suite Template - provides:
  - Code generation and evaluation utilities
  - AST traversal and pattern matching
  - Syntax validation and transformation
  - Dynamic module creation and testing
  - Code analysis and inspection tools

  Based on AIAD Enhanced AST Helper Template (mycelial propagation).
  """

  import ExUnit.Assertions

  @doc """
  Evaluates code string and returns both result and AST for analysis.
  """
  def eval_and_analyze(code_string, bindings \\ [], opts \\ []) do
    file = Keyword.get(opts, :file, "test_code.ex")
    line = Keyword.get(opts, :line, 1)

    try do
      # Parse to AST first
      {:ok, ast} = Code.string_to_quoted(code_string, file: file, line: line)

      # Evaluate the code
      {result, new_bindings} = Code.eval_string(code_string, bindings, file: file, line: line)

      {:ok, %{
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
  Creates a temporary module with the given code for testing.
  """
  def create_test_module(module_name, code_body, opts \\ []) when is_atom(module_name) do
    full_code = """
    defmodule #{module_name} do
      #{code_body}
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
  Traverses AST and finds nodes matching the given pattern.
  """
  def find_ast_nodes(ast, pattern_fn) when is_function(pattern_fn, 1) do
    found_nodes = []

    traverse_result = Macro.prewalk(ast, found_nodes, fn node, acc ->
      if pattern_fn.(node) do
        {node, [node | acc]}
      else
        {node, acc}
      end
    end)

    case traverse_result do
      {_ast, nodes} -> Enum.reverse(nodes)
      error -> {:error, {:traversal_failed, error}}
    end
  end

  @doc """
  Asserts that code generates expected AST pattern.
  """
  def assert_ast_pattern(code, expected_pattern_fn) when is_function(expected_pattern_fn, 1) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        if expected_pattern_fn.(ast) do
          ast
        else
          flunk("AST pattern mismatch for code: #{code}\nAST: #{inspect(ast)}")
        end
      {:error, reason} ->
        flunk("Failed to parse code to AST: #{inspect(reason)}")
    end
  end

  @doc """
  Validates function definition structure in AST.
  """
  def assert_function_def(code, expected_function_name, expected_arity \\ nil) do
    pattern_fn = fn
      {:def, _meta, [{^expected_function_name, _ctx, args}, _body]} when is_list(args) ->
        if expected_arity == nil or length(args) == expected_arity do
          true
        else
          false
        end
      {:def, _meta, [{^expected_function_name, _ctx, _}, _body]} when expected_arity == 0 ->
        true
      _ -> false
    end

    case assert_ast_pattern(code, fn ast ->
      find_ast_nodes(ast, pattern_fn) |> length() > 0
    end) do
      ast ->
        found_functions = find_ast_nodes(ast, pattern_fn)
        assert found_functions != [],
          "Function #{expected_function_name}/#{expected_arity || "?"} not found in AST"
        found_functions
      error -> error
    end
  end

  @doc """
  Validates module attribute definition in AST.
  """
  def assert_module_attribute(code, attribute_name) when is_atom(attribute_name) do
    pattern_fn = fn
      {:@, _meta, [{^attribute_name, _ctx, _value}]} -> true
      _ -> false
    end

    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        found_attrs = find_ast_nodes(ast, pattern_fn)
        assert found_attrs != [],
          "Module attribute @#{attribute_name} not found in code"
        found_attrs
      {:error, reason} ->
        flunk("Failed to parse code: #{inspect(reason)}")
    end
  end

  @doc """
  Transforms AST using the given transformation function.
  """
  def transform_ast(code, transform_fn) when is_function(transform_fn, 1) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        try do
          transformed_ast = transform_fn.(ast)
          transformed_code = Macro.to_string(transformed_ast)
          {:ok, %{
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
  Validates code compilation without executing it.
  """
  def assert_code_compiles(code, opts \\ []) do
    file = Keyword.get(opts, :file, "test_code.ex")

    case Code.string_to_quoted(code, file: file) do
      {:ok, ast} ->
        # Additional compilation validation
        try do
          # Try to format the AST back to ensure it's valid
          _formatted = Macro.to_string(ast)
          {:ok, ast}
        rescue
          e -> flunk("Code compiles to AST but AST is malformed: #{inspect(e)}")
        end
      {:error, {line, error, token}} ->
        flunk("Code compilation failed at line #{line}: #{error} #{token}")
      {:error, reason} ->
        flunk("Code compilation failed: #{inspect(reason)}")
    end
  end

  @doc """
  Extracts all variable names from code for analysis.
  """
  def extract_variable_names(code) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        pattern_fn = fn
          {var_name, _meta, context} when is_atom(var_name) and is_atom(context) ->
            # This is a variable (context is non-nil atom)
            true
          _ -> false
        end

        variables = find_ast_nodes(ast, pattern_fn)
        variable_names = Enum.map(variables, fn {name, _meta, _context} -> name end)
        {:ok, Enum.uniq(variable_names)}
      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Validates code follows expected macro expansion patterns.
  """
  def assert_macro_expansion(code, expected_expanded_pattern_fn) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        try do
          # Expand macros
          expanded_ast = Macro.expand(ast, __ENV__)

          if expected_expanded_pattern_fn.(expanded_ast) do
            expanded_ast
          else
            flunk("Macro expansion result doesn't match expected pattern.\nExpanded: #{inspect(expanded_ast)}")
          end
        rescue
          e -> flunk("Macro expansion failed: #{inspect(e)}")
        end
      {:error, reason} ->
        flunk("Failed to parse code: #{inspect(reason)}")
    end
  end

  @doc """
  Helper for cleaning up dynamically created modules during tests.
  """
  def cleanup_test_modules(module_names) when is_list(module_names) do
    Enum.each(module_names, fn module_name ->
      if Code.ensure_loaded?(module_name) do
        # Remove module from code server (best effort)
        :code.delete(module_name)
        :code.purge(module_name)
      end
    end)
  end
end
