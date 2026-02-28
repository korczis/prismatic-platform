defmodule PrismaticSafety.TestGeneration.AstAnalyzer do
  @moduledoc """
  AST analysis for automated test generation.

  Extracts public functions, specs, guards, and documentation
  from Elixir source files to enable intelligent test generation.

  ## Features

  - **Function Extraction**: Identifies all public functions with arities
  - **Spec Analysis**: Parses @spec annotations for type-aware test generation
  - **Guard Detection**: Extracts guard clauses for edge case generation
  - **Purity Detection**: Identifies pure functions suitable for property testing
  - **Documentation Parsing**: Uses @doc to inform test descriptions

  ## Usage

      {:ok, analysis} = AstAnalyzer.analyze_file("lib/my_module.ex")

      analysis.public_functions
      # => [%{name: :calculate, arity: 2, spec: {...}, guards: [...]}]

  ## Architecture

  ```
  Source File -> Lexer/Parser -> AST -> AstAnalyzer -> Analysis Result
                                          |
                                          +-> Functions
                                          +-> Specs
                                          +-> Guards
                                          +-> Docs
  ```
  """

  @type function_info :: %{
          name: atom(),
          arity: non_neg_integer(),
          spec: spec_info() | nil,
          guards: [guard_info()],
          doc: String.t() | nil,
          line: pos_integer(),
          pure: boolean(),
          clauses: non_neg_integer()
        }

  @type spec_info :: %{
          params: [type_info()],
          return: type_info(),
          raw: String.t()
        }

  @type type_info :: %{
          type: atom(),
          params: [type_info()],
          raw: String.t()
        }

  @type guard_info :: %{
          variable: atom(),
          guard: atom(),
          args: [term()]
        }

  @type analysis_result :: %{
          module: atom(),
          file: String.t(),
          public_functions: [function_info()],
          private_functions: [function_info()],
          specs: %{optional({atom(), non_neg_integer()}) => spec_info()},
          callbacks: [function_info()],
          macros: [function_info()],
          behaviours: [atom()],
          uses: [atom()],
          imports: [atom()],
          aliases: [{atom(), atom()}]
        }

  # Patterns that indicate impure/side-effecting code
  @impure_patterns [
    # IO operations
    :IO,
    :File,
    :Path,
    # Process operations
    :spawn,
    :spawn_link,
    :spawn_monitor,
    :send,
    :receive,
    # State operations
    :Agent,
    :GenServer,
    :GenStage,
    :Task,
    :Registry,
    # Database
    :Repo,
    :Ecto,
    :Mnesia,
    # ETS/DETS
    :ets,
    :dets,
    # HTTP
    :HTTPoison,
    :Req,
    :Finch,
    :Tesla,
    :Mint,
    # Logging (sometimes acceptable)
    :Logger
  ]

  @doc """
  Analyzes an Elixir source file and extracts comprehensive metadata.

  ## Parameters

  - `file_path` - Path to the .ex or .exs file to analyze

  ## Returns

  - `{:ok, analysis_result()}` on success
  - `{:error, reason}` on failure

  ## Example

      {:ok, analysis} = AstAnalyzer.analyze_file("lib/my_module.ex")
      Enum.each(analysis.public_functions, fn func ->
        IO.puts("Found function: \#{func.name}/\#{func.arity}")
      end)
  """
  @spec analyze_file(String.t()) :: {:ok, analysis_result()} | {:error, term()}
  def analyze_file(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, ast} <- Code.string_to_quoted(content, file: file_path, columns: true) do
      {:ok, analyze_ast(ast, file_path)}
    end
  end

  @doc """
  Analyzes an already-parsed AST and extracts metadata.

  Useful when you already have the AST from compilation or other sources.
  """
  @spec analyze_ast(Macro.t(), String.t()) :: analysis_result()
  def analyze_ast(ast, file_path \\ "nofile") do
    initial_state = %{
      module: nil,
      file: file_path,
      public_functions: [],
      private_functions: [],
      specs: %{},
      callbacks: [],
      macros: [],
      behaviours: [],
      uses: [],
      imports: [],
      aliases: [],
      current_doc: nil
    }

    state = traverse_ast(ast, initial_state)

    # Convert specs map keys to match function signatures
    %{
      module: state.module,
      file: file_path,
      public_functions: enrich_functions_with_specs(state.public_functions, state.specs),
      private_functions: state.private_functions,
      specs: state.specs,
      callbacks: state.callbacks,
      macros: state.macros,
      behaviours: state.behaviours,
      uses: state.uses,
      imports: state.imports,
      aliases: state.aliases
    }
  end

  @doc """
  Extracts public functions from a module.

  ## Parameters

  - `module_path` - Path to the module file

  ## Returns

  List of function info maps with name, arity, and metadata.
  """
  @spec extract_public_functions(String.t()) :: {:ok, [function_info()]} | {:error, term()}
  def extract_public_functions(module_path) do
    case analyze_file(module_path) do
      {:ok, analysis} -> {:ok, analysis.public_functions}
      error -> error
    end
  end

  @doc """
  Extracts @spec annotations from a module.

  ## Parameters

  - `module_path` - Path to the module file

  ## Returns

  Map from {function_name, arity} to spec info.
  """
  @spec extract_specs(String.t()) ::
          {:ok, %{optional({atom(), non_neg_integer()}) => spec_info()}} | {:error, term()}
  def extract_specs(module_path) do
    case analyze_file(module_path) do
      {:ok, analysis} -> {:ok, analysis.specs}
      error -> error
    end
  end

  @doc """
  Extracts guard clauses from function definitions.

  Analyzes `when` clauses in function heads to understand
  constraints on parameters.
  """
  @spec extract_guards(Macro.t()) :: [guard_info()]
  def extract_guards(function_ast) do
    case function_ast do
      {:when, _, [_head, guards]} ->
        parse_guards(guards)

      _ ->
        []
    end
  end

  @doc """
  Infers test cases from a typespec.

  Generates representative values for each parameter type
  and expected return type patterns.

  ## Example

      spec = %{
        params: [%{type: :integer}, %{type: :binary}],
        return: %{type: :tuple, params: [:ok, :term]}
      }

      cases = AstAnalyzer.infer_test_cases_from_spec(spec)
      # => [
      #   %{inputs: [0, ""], expected: {:ok, _}},
      #   %{inputs: [-1, "test"], expected: {:ok, _}},
      #   %{inputs: [1_000_000, "unicode"], expected: {:ok, _}}
      # ]
  """
  @spec infer_test_cases_from_spec(spec_info()) :: [map()]
  def infer_test_cases_from_spec(nil), do: []

  def infer_test_cases_from_spec(%{params: params, return: return_type}) do
    # Generate representative values for each parameter type
    param_values = Enum.map(params, &generate_test_values_for_type/1)

    # Create combinations (with limits to avoid explosion)
    combinations = cartesian_product_limited(param_values, 5)

    Enum.map(combinations, fn inputs ->
      %{
        inputs: inputs,
        expected: infer_expected_from_return_type(return_type)
      }
    end)
  end

  @doc """
  Detects if a function is likely pure (no side effects).

  Analyzes the function body for:
  - IO operations
  - Process spawning/messaging
  - ETS/DETS operations
  - Database calls
  - File operations
  - External HTTP calls
  - State mutations via Agent/GenServer

  ## Returns

  - `true` if function appears to be pure
  - `false` if side effects detected
  """
  @spec detect_pure_functions(String.t()) :: {:ok, [function_info()]} | {:error, term()}
  def detect_pure_functions(module_path) do
    case analyze_file(module_path) do
      {:ok, analysis} ->
        pure_functions =
          Enum.filter(analysis.public_functions, fn func ->
            func.pure
          end)

        {:ok, pure_functions}

      error ->
        error
    end
  end

  @doc """
  Parses a typespec AST into structured type information.
  """
  @spec parse_typespec(Macro.t()) :: type_info()
  def parse_typespec(typespec_ast) do
    do_parse_typespec(typespec_ast)
  end

  # Private Functions

  defp traverse_ast({:defmodule, _, [{:__aliases__, _, module_parts}, [do: body]]}, state) do
    module_name = Module.concat(module_parts)
    traverse_ast(body, %{state | module: module_name})
  end

  defp traverse_ast({:__block__, _, statements}, state) do
    Enum.reduce(statements, state, &traverse_ast/2)
  end

  defp traverse_ast({:@, _, [{:doc, _, [doc_string]}]}, state) when is_binary(doc_string) do
    %{state | current_doc: doc_string}
  end

  defp traverse_ast({:@, _, [{:doc, _, [false]}]}, state) do
    %{state | current_doc: :hidden}
  end

  defp traverse_ast({:@, _, [{:spec, meta, [spec_ast]}]}, state) do
    spec_info = parse_spec_ast(spec_ast)

    case extract_function_signature(spec_ast) do
      {name, arity} ->
        %{
          state
          | specs:
              Map.put(
                state.specs,
                {name, arity},
                Map.put(spec_info, :line, Keyword.get(meta, :line, 0))
              )
        }

      _ ->
        state
    end
  end

  defp traverse_ast({:@, _, [{:behaviour, _, [behaviour]}]}, state) do
    behaviour_name = extract_module_name(behaviour)
    %{state | behaviours: [behaviour_name | state.behaviours]}
  end

  defp traverse_ast({:@, _, [{:callback, _, [callback_ast]}]}, state) do
    callback_info = parse_callback_ast(callback_ast)
    %{state | callbacks: [callback_info | state.callbacks]}
  end

  defp traverse_ast({:use, _, [module | _opts]}, state) do
    module_name = extract_module_name(module)
    %{state | uses: [module_name | state.uses]}
  end

  defp traverse_ast({:import, _, [module | _opts]}, state) do
    module_name = extract_module_name(module)
    %{state | imports: [module_name | state.imports]}
  end

  defp traverse_ast({:alias, _, [{:__aliases__, _, module_parts}]}, state) do
    module_name = Module.concat(module_parts)
    short_name = List.last(module_parts)
    %{state | aliases: [{short_name, module_name} | state.aliases]}
  end

  defp traverse_ast({:def, meta, [head | body]}, state) do
    func_info = parse_function_def(head, body, meta, state.current_doc)
    %{state | public_functions: [func_info | state.public_functions], current_doc: nil}
  end

  defp traverse_ast({:defp, meta, [head | body]}, state) do
    func_info = parse_function_def(head, body, meta, state.current_doc)
    %{state | private_functions: [func_info | state.private_functions], current_doc: nil}
  end

  defp traverse_ast({:defmacro, meta, [head | body]}, state) do
    macro_info = parse_function_def(head, body, meta, state.current_doc)
    %{state | macros: [macro_info | state.macros], current_doc: nil}
  end

  defp traverse_ast(_other, state), do: state

  defp parse_function_def(head, body, meta, doc) do
    {name, args, guards} = extract_function_head(head)
    arity = length(args)
    line = Keyword.get(meta, :line, 0)

    # Detect if function is pure by analyzing body
    pure = is_pure_function?(body)

    %{
      name: name,
      arity: arity,
      spec: nil,
      guards: guards,
      doc: if(doc == :hidden, do: nil, else: doc),
      line: line,
      pure: pure,
      clauses: 1
    }
  end

  defp extract_function_head({:when, _, [name_and_args, guards]}) do
    {name, args} = extract_name_and_args(name_and_args)
    guard_info = parse_guards(guards)
    {name, args, guard_info}
  end

  defp extract_function_head(name_and_args) do
    {name, args} = extract_name_and_args(name_and_args)
    {name, args, []}
  end

  defp extract_name_and_args({name, _, args}) when is_atom(name) and is_list(args) do
    {name, args}
  end

  defp extract_name_and_args({name, _, nil}) when is_atom(name) do
    {name, []}
  end

  defp extract_name_and_args(other) do
    {:unknown, [other]}
  end

  defp parse_guards({:and, _, [left, right]}) do
    parse_guards(left) ++ parse_guards(right)
  end

  defp parse_guards({guard_name, _, args}) when is_atom(guard_name) and is_list(args) do
    case args do
      [{var, _, _} | rest] when is_atom(var) ->
        [%{variable: var, guard: guard_name, args: rest}]

      _ ->
        [%{variable: nil, guard: guard_name, args: args}]
    end
  end

  defp parse_guards(_other), do: []

  defp parse_spec_ast({:"::", _, [func_signature, return_type]}) do
    params = extract_param_types(func_signature)
    return_info = do_parse_typespec(return_type)

    %{
      params: params,
      return: return_info,
      raw: Macro.to_string({:"::", [], [func_signature, return_type]})
    }
  end

  defp parse_spec_ast(other) do
    %{params: [], return: %{type: :any, params: [], raw: ""}, raw: Macro.to_string(other)}
  end

  defp extract_function_signature({:"::", _, [{name, _, args}, _return]}) when is_atom(name) do
    arity = if is_list(args), do: length(args), else: 0
    {name, arity}
  end

  defp extract_function_signature({:when, _, [spec, _guards]}) do
    extract_function_signature(spec)
  end

  defp extract_function_signature(_), do: nil

  defp extract_param_types({_name, _, nil}), do: []

  defp extract_param_types({_name, _, args}) when is_list(args) do
    Enum.map(args, &do_parse_typespec/1)
  end

  defp extract_param_types(_), do: []

  defp do_parse_typespec({:|, _, types}) do
    parsed_types = Enum.map(types, &do_parse_typespec/1)
    %{type: :union, params: parsed_types, raw: Macro.to_string({:|, [], types})}
  end

  defp do_parse_typespec({:"::", _, [_name, type]}) do
    do_parse_typespec(type)
  end

  defp do_parse_typespec({:{}, _, elements}) do
    element_types = Enum.map(elements, &do_parse_typespec/1)
    %{type: :tuple, params: element_types, raw: Macro.to_string({:{}, [], elements})}
  end

  defp do_parse_typespec({:%{}, _, pairs}) do
    pair_types =
      Enum.map(pairs, fn {key, value} ->
        {do_parse_typespec(key), do_parse_typespec(value)}
      end)

    %{type: :map, params: pair_types, raw: Macro.to_string({:%{}, [], pairs})}
  end

  defp do_parse_typespec([{:->, _, [[input], output]}]) do
    %{
      type: :function,
      params: [do_parse_typespec(input), do_parse_typespec(output)],
      raw: Macro.to_string([{:->, [], [[input], output]}])
    }
  end

  defp do_parse_typespec([type]) do
    %{type: :list, params: [do_parse_typespec(type)], raw: Macro.to_string([type])}
  end

  defp do_parse_typespec([]) do
    %{type: :list, params: [], raw: "[]"}
  end

  defp do_parse_typespec({type_name, _, nil}) when is_atom(type_name) do
    %{type: type_name, params: [], raw: Atom.to_string(type_name)}
  end

  defp do_parse_typespec({type_name, _, args}) when is_atom(type_name) and is_list(args) do
    parsed_args = Enum.map(args, &do_parse_typespec/1)
    %{type: type_name, params: parsed_args, raw: Macro.to_string({type_name, [], args})}
  end

  defp do_parse_typespec(literal) when is_atom(literal) do
    %{type: :literal, params: [literal], raw: inspect(literal)}
  end

  defp do_parse_typespec(literal) when is_integer(literal) do
    %{type: :literal, params: [literal], raw: Integer.to_string(literal)}
  end

  defp do_parse_typespec(literal) when is_binary(literal) do
    %{type: :literal, params: [literal], raw: inspect(literal)}
  end

  defp do_parse_typespec(other) do
    %{type: :unknown, params: [], raw: Macro.to_string(other)}
  end

  defp parse_callback_ast(callback_ast) do
    spec_info = parse_spec_ast(callback_ast)

    case extract_function_signature(callback_ast) do
      {name, arity} ->
        %{name: name, arity: arity, spec: spec_info}

      _ ->
        %{name: :unknown, arity: 0, spec: spec_info}
    end
  end

  defp extract_module_name({:__aliases__, _, parts}) do
    Module.concat(parts)
  end

  defp extract_module_name(atom) when is_atom(atom), do: atom
  defp extract_module_name(_), do: nil

  defp enrich_functions_with_specs(functions, specs) do
    Enum.map(functions, fn func ->
      spec = Map.get(specs, {func.name, func.arity})
      %{func | spec: spec}
    end)
  end

  defp is_pure_function?(body) do
    # Flatten body to list of statements
    statements =
      case body do
        [[do: {:__block__, _, stmts}]] -> stmts
        [[do: stmt]] -> [stmt]
        _ -> [body]
      end

    # Check for impure patterns
    not Enum.any?(statements, &has_side_effect?/1)
  end

  defp has_side_effect?(ast) do
    case ast do
      # Direct call to impure function
      {func_name, _, _} when func_name in @impure_patterns ->
        true

      # Module.function call pattern (e.g., IO.puts)
      {{:., _, [{:__aliases__, _, module_parts}, _func]}, _, _args} ->
        module_name = Module.concat(module_parts)
        is_impure_module?(module_name)

      # Atom module call (e.g., :ets.lookup)
      {{:., _, [module, _func]}, _, _args} when is_atom(module) ->
        module in @impure_patterns

      # Alias reference in function call
      {:., _, [{:__aliases__, _, module_parts}, _func]} ->
        module_name = Module.concat(module_parts)
        is_impure_module?(module_name)

      # Recursive check for nested tuples
      tuple when is_tuple(tuple) ->
        tuple
        |> Tuple.to_list()
        |> Enum.any?(&has_side_effect?/1)

      # Recursive check for lists
      list when is_list(list) ->
        Enum.any?(list, &has_side_effect?/1)

      _ ->
        false
    end
  end

  # Check if a module is known to have side effects
  defp is_impure_module?(module) do
    # Check exact match
    if module in @impure_patterns do
      true
    else
      # Check if module starts with known impure prefix
      module_string = Atom.to_string(module)

      Enum.any?(@impure_patterns, fn pattern ->
        pattern_string = Atom.to_string(pattern)
        String.starts_with?(module_string, pattern_string)
      end)
    end
  end

  defp generate_test_values_for_type(%{type: :integer}), do: [0, 1, -1, 42, 1_000_000]
  defp generate_test_values_for_type(%{type: :non_neg_integer}), do: [0, 1, 42, 1_000_000]
  defp generate_test_values_for_type(%{type: :pos_integer}), do: [1, 42, 1_000_000]
  defp generate_test_values_for_type(%{type: :float}), do: [0.0, 1.0, -1.0, 3.14159]
  defp generate_test_values_for_type(%{type: :number}), do: [0, 1, -1, 3.14]
  defp generate_test_values_for_type(%{type: :binary}), do: ["", "test", "hello world"]

  defp generate_test_values_for_type(%{type: :String, params: [{:type, :t}]}),
    do: ["", "test", "hello"]

  defp generate_test_values_for_type(%{type: :atom}), do: [:ok, :error, :test]
  defp generate_test_values_for_type(%{type: :boolean}), do: [true, false]
  defp generate_test_values_for_type(%{type: nil}), do: [nil]

  defp generate_test_values_for_type(%{type: :list, params: [inner]}),
    do: [[], generate_test_values_for_type(inner)]

  defp generate_test_values_for_type(%{type: :map}), do: [%{}, %{key: "value"}]
  defp generate_test_values_for_type(%{type: :keyword}), do: [[], [key: "value"]]
  defp generate_test_values_for_type(%{type: :term}), do: [nil, 42, "test", %{}]
  defp generate_test_values_for_type(%{type: :any}), do: [nil, 42, "test", %{}]
  defp generate_test_values_for_type(%{type: :literal, params: [val]}), do: [val]

  defp generate_test_values_for_type(%{type: :union, params: types}) do
    Enum.flat_map(types, fn type -> List.wrap(generate_test_values_for_type(type)) end)
    |> Enum.take(5)
  end

  defp generate_test_values_for_type(%{type: :tuple, params: element_types}) do
    elements =
      Enum.map(element_types, fn type ->
        generate_test_values_for_type(type) |> List.first()
      end)

    [List.to_tuple(elements)]
  end

  defp generate_test_values_for_type(_), do: [nil]

  defp infer_expected_from_return_type(%{type: :literal, params: [val]}), do: {:exact, val}
  defp infer_expected_from_return_type(%{type: :ok}), do: {:exact, :ok}
  defp infer_expected_from_return_type(%{type: :error}), do: {:exact, :error}

  defp infer_expected_from_return_type(%{
         type: :tuple,
         params: [%{type: :literal, params: [:ok]} | _rest]
       }) do
    {:pattern, {:ok, :_}}
  end

  defp infer_expected_from_return_type(%{
         type: :tuple,
         params: [%{type: :literal, params: [:error]} | _rest]
       }) do
    {:pattern, {:error, :_}}
  end

  defp infer_expected_from_return_type(%{type: :union, params: types}) do
    {:union, Enum.map(types, &infer_expected_from_return_type/1)}
  end

  defp infer_expected_from_return_type(%{type: type}), do: {:type, type}
  defp infer_expected_from_return_type(_), do: {:any, nil}

  defp cartesian_product_limited(lists, max_results) do
    do_cartesian_product(lists, max_results, [[]])
    |> Enum.map(&Enum.reverse/1)
  end

  defp do_cartesian_product([], _max, acc), do: acc
  defp do_cartesian_product(_lists, max, acc) when length(acc) >= max, do: Enum.take(acc, max)

  defp do_cartesian_product([list | rest], max, acc) do
    new_acc =
      for existing <- acc,
          item <- List.wrap(list),
          length(acc) < max * 2 do
        [item | existing]
      end
      |> Enum.take(max * 2)

    do_cartesian_product(rest, max, new_acc)
  end
end
