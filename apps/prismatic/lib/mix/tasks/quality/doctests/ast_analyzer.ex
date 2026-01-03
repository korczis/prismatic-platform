defmodule Mix.Tasks.Quality.Doctests.AstAnalyzer do
  @moduledoc """
  AST-based analyzer for Elixir source files.

  ## 3NL L1 (Logic Layer)

  Performs deep AST analysis to extract:
  - Public function definitions with full signatures
  - Existing @doc and @spec annotations
  - Function parameter patterns and guards
  - Module attributes and behaviours
  - Callback implementations

  ## Analysis Output

  Returns a structured analysis containing:
  - Module name
  - Public functions with metadata
  - Existing documentation coverage
  - Type information from specs/guards
  """

  @type function_info :: %{
          name: atom(),
          arity: non_neg_integer(),
          args: [term()],
          guards: [term()],
          body: term(),
          line: pos_integer(),
          has_doc: boolean(),
          has_spec: boolean(),
          is_callback: boolean(),
          patterns: [term()]
        }

  @type analysis :: %{
          file: String.t(),
          module: atom() | nil,
          public_functions: [function_info()],
          private_functions: [function_info()],
          existing_docs: MapSet.t(),
          existing_specs: MapSet.t(),
          behaviours: [atom()],
          callbacks: [atom()],
          module_doc: boolean()
        }

  @spec analyze(String.t()) :: {:ok, analysis()} | {:error, term()}
  def analyze(file_path) do
    with {:ok, content} <- File.read(file_path),
         {:ok, ast} <- parse_code(content) do
      {:ok, analyze_ast(file_path, ast, content)}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp parse_code(content) do
    case Code.string_to_quoted(content, columns: true, token_metadata: true) do
      {:ok, ast} -> {:ok, ast}
      {:error, {_line, message, _token}} -> {:error, "Parse error: #{message}"}
    end
  rescue
    e -> {:error, Exception.message(e)}
  end

  defp analyze_ast(file_path, ast, content) do
    state = %{
      file: file_path,
      module: nil,
      public_functions: [],
      private_functions: [],
      existing_docs: MapSet.new(),
      existing_specs: MapSet.new(),
      behaviours: [],
      callbacks: [],
      module_doc: false,
      current_doc: nil,
      current_spec: nil,
      impl_for: nil,
      lines: String.split(content, "\n")
    }

    result = traverse(ast, state)

    %{
      file: result.file,
      module: result.module,
      public_functions: Enum.reverse(result.public_functions),
      private_functions: Enum.reverse(result.private_functions),
      existing_docs: result.existing_docs,
      existing_specs: result.existing_specs,
      behaviours: result.behaviours,
      callbacks: result.callbacks,
      module_doc: result.module_doc
    }
  end

  defp traverse({:defmodule, _meta, [module_alias, [do: body]]}, state) do
    module_name = extract_module_name(module_alias)
    new_state = %{state | module: module_name}
    traverse(body, new_state)
  end

  defp traverse({:__block__, _meta, children}, state) do
    Enum.reduce(children, state, &traverse/2)
  end

  # @moduledoc
  defp traverse({:@, _meta, [{:moduledoc, _, [doc]}]}, state) when doc != false do
    %{state | module_doc: true}
  end

  # @doc
  defp traverse({:@, _meta, [{:doc, _, [doc]}]}, state) when doc != false do
    %{state | current_doc: doc}
  end

  # @doc false
  defp traverse({:@, _meta, [{:doc, _, [false]}]}, state) do
    %{state | current_doc: false}
  end

  # @spec
  defp traverse({:@, _meta, [{:spec, _, [{:"::", _, [{name, _, args}, _return]}]}]}, state) do
    arity = if is_list(args), do: length(args), else: 0

    %{
      state
      | current_spec: {name, arity},
        existing_specs: MapSet.put(state.existing_specs, {name, arity})
    }
  end

  # @impl
  defp traverse({:@, _meta, [{:impl, _, [impl_value]}]}, state) do
    %{state | impl_for: impl_value}
  end

  # @behaviour
  defp traverse({:@, _meta, [{:behaviour, _, [behaviour]}]}, state) do
    behaviour_name = extract_module_name(behaviour)
    %{state | behaviours: [behaviour_name | state.behaviours]}
  end

  # @callback - for behaviour definitions
  defp traverse({:@, _meta, [{:callback, _, _}]}, state) do
    state
  end

  # def - public function
  defp traverse({:def, meta, [{:when, _, [{name, _, args}, guards]}, body]}, state) do
    add_function(state, :public, name, args, meta, guards, body)
  end

  defp traverse({:def, meta, [{name, _, args}, body]}, state) when is_atom(name) do
    add_function(state, :public, name, args, meta, [], body)
  end

  defp traverse({:def, meta, [{name, _, args}]}, state) when is_atom(name) do
    # Function without body (just declaration)
    add_function(state, :public, name, args, meta, [], nil)
  end

  # defp - private function
  defp traverse({:defp, meta, [{:when, _, [{name, _, args}, guards]}, body]}, state) do
    add_function(state, :private, name, args, meta, guards, body)
  end

  defp traverse({:defp, meta, [{name, _, args}, body]}, state) when is_atom(name) do
    add_function(state, :private, name, args, meta, [], body)
  end

  # defmacro - public macro
  defp traverse({:defmacro, meta, [{name, _, args}, body]}, state) when is_atom(name) do
    add_function(state, :public, name, args, meta, [], body)
  end

  # defmacrop - private macro
  defp traverse({:defmacrop, meta, [{name, _, args}, body]}, state) when is_atom(name) do
    add_function(state, :private, name, args, meta, [], body)
  end

  # Catch-all for other expressions
  defp traverse(_ast, state), do: state

  defp add_function(state, visibility, name, args, meta, guards, body) do
    args = args || []
    arity = length(args)
    line = Keyword.get(meta, :line, 0)

    func_info = %{
      name: name,
      arity: arity,
      args: args,
      guards: List.wrap(guards),
      body: body,
      line: line,
      has_doc: state.current_doc != nil and state.current_doc != false,
      has_spec: MapSet.member?(state.existing_specs, {name, arity}),
      is_callback: state.impl_for != nil,
      patterns: extract_patterns(args),
      arg_names: extract_arg_names(args),
      guard_types: extract_guard_types(guards)
    }

    new_state =
      case visibility do
        :public ->
          existing_docs =
            if func_info.has_doc do
              MapSet.put(state.existing_docs, {name, arity})
            else
              state.existing_docs
            end

          %{
            state
            | public_functions: [func_info | state.public_functions],
              existing_docs: existing_docs
          }

        :private ->
          %{state | private_functions: [func_info | state.private_functions]}
      end

    # Reset doc/spec/impl tracking for next function
    %{new_state | current_doc: nil, current_spec: nil, impl_for: nil}
  end

  defp extract_module_name({:__aliases__, _, parts}) do
    Module.concat(parts)
  end

  defp extract_module_name(atom) when is_atom(atom), do: atom
  defp extract_module_name(_), do: nil

  defp extract_patterns(args) when is_list(args) do
    Enum.map(args, &extract_pattern/1)
  end

  defp extract_patterns(_), do: []

  defp extract_pattern({:=, _, [pattern, _var]}), do: {:match, pattern}
  defp extract_pattern({:%{}, _, pairs}), do: {:map, pairs}
  defp extract_pattern({:%, _, [struct, _]}), do: {:struct, extract_module_name(struct)}
  defp extract_pattern({:{}, _, elements}), do: {:tuple, length(elements)}
  defp extract_pattern([_ | _] = list), do: {:list, length(list)}
  defp extract_pattern({var, _, nil}) when is_atom(var), do: {:var, var}
  defp extract_pattern(literal) when is_binary(literal), do: {:literal, :string}
  defp extract_pattern(literal) when is_integer(literal), do: {:literal, :integer}
  defp extract_pattern(literal) when is_float(literal), do: {:literal, :float}
  defp extract_pattern(literal) when is_atom(literal), do: {:literal, :atom}
  defp extract_pattern(_), do: :unknown

  defp extract_arg_names(args) when is_list(args) do
    Enum.map(args, &extract_arg_name/1)
  end

  defp extract_arg_names(_), do: []

  defp extract_arg_name({:=, _, [_pattern, {var, _, nil}]}) when is_atom(var), do: var
  defp extract_arg_name({var, _, nil}) when is_atom(var), do: var
  defp extract_arg_name({:%, _, [{:__aliases__, _, _}, {:%{}, _, _}]}), do: :struct
  defp extract_arg_name({:%{}, _, _}), do: :map
  defp extract_arg_name({:\\, _, [{var, _, nil}, _default]}) when is_atom(var), do: var
  defp extract_arg_name(_), do: :arg

  defp extract_guard_types(guards) when is_list(guards) do
    guards
    |> List.flatten()
    |> Enum.flat_map(&extract_guard_type/1)
    |> Enum.uniq()
  end

  defp extract_guard_types(_), do: []

  defp extract_guard_type({:is_binary, _, _}), do: [:binary]
  defp extract_guard_type({:is_bitstring, _, _}), do: [:bitstring]
  defp extract_guard_type({:is_integer, _, _}), do: [:integer]
  defp extract_guard_type({:is_float, _, _}), do: [:float]
  defp extract_guard_type({:is_number, _, _}), do: [:number]
  defp extract_guard_type({:is_atom, _, _}), do: [:atom]
  defp extract_guard_type({:is_boolean, _, _}), do: [:boolean]
  defp extract_guard_type({:is_list, _, _}), do: [:list]
  defp extract_guard_type({:is_map, _, _}), do: [:map]
  defp extract_guard_type({:is_tuple, _, _}), do: [:tuple]
  defp extract_guard_type({:is_nil, _, _}), do: [nil]
  defp extract_guard_type({:is_pid, _, _}), do: [:pid]
  defp extract_guard_type({:is_port, _, _}), do: [:port]
  defp extract_guard_type({:is_reference, _, _}), do: [:reference]
  defp extract_guard_type({:is_function, _, _}), do: [:function]
  defp extract_guard_type({:is_struct, _, _}), do: [:struct]

  defp extract_guard_type({:and, _, [left, right]}),
    do: extract_guard_type(left) ++ extract_guard_type(right)

  defp extract_guard_type({:or, _, [left, right]}),
    do: extract_guard_type(left) ++ extract_guard_type(right)

  defp extract_guard_type(_), do: []

  @doc """
  Get a summary of the analysis for quick inspection.

  ## Examples

      iex> {:ok, analysis} = AstAnalyzer.analyze("lib/example.ex")
      iex> AstAnalyzer.summary(analysis)
      %{
        module: Example,
        public_count: 5,
        with_docs: 3,
        with_specs: 4,
        coverage: %{docs: 60.0, specs: 80.0}
      }
  """
  @spec summary(analysis()) :: map()
  def summary(analysis) do
    public_count = length(analysis.public_functions)
    with_docs = Enum.count(analysis.public_functions, & &1.has_doc)
    with_specs = Enum.count(analysis.public_functions, & &1.has_spec)

    %{
      module: analysis.module,
      public_count: public_count,
      with_docs: with_docs,
      with_specs: with_specs,
      coverage: %{
        docs:
          if(public_count > 0, do: Float.round(with_docs / public_count * 100, 1), else: 100.0),
        specs:
          if(public_count > 0, do: Float.round(with_specs / public_count * 100, 1), else: 100.0)
      }
    }
  end

  @doc """
  Filter functions that need documentation or specs.

  ## Examples

      iex> {:ok, analysis} = AstAnalyzer.analyze("lib/example.ex")
      iex> AstAnalyzer.needs_work(analysis)
      [%{name: :undocumented_func, needs: [:doc, :spec]}, ...]
  """
  @spec needs_work(analysis()) :: [map()]
  def needs_work(analysis) do
    analysis.public_functions
    |> Enum.map(fn func ->
      needs = []
      needs = if not func.has_doc, do: [:doc | needs], else: needs
      needs = if not func.has_spec, do: [:spec | needs], else: needs

      %{
        name: func.name,
        arity: func.arity,
        line: func.line,
        needs: needs
      }
    end)
    |> Enum.filter(fn %{needs: needs} -> match?([_ | _], needs) end)
  end
end
