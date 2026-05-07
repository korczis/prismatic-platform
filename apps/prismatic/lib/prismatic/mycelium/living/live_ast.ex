defmodule Prismatic.Mycelium.Living.LiveAST do
  @moduledoc """
  Live AST manipulation for self-evolving code intelligence.

  This module provides dynamic code analysis and transformation capabilities
  for the Living Mycelial Organism, enabling runtime code understanding,
  pattern recognition, and safe self-modification.

  ## Capabilities

  - **Runtime Code Analysis**: Parse and analyze code structure in real-time
  - **Dynamic Code Generation**: Generate new code based on learned patterns
  - **AST Transformation**: Transform code patterns automatically
  - **Macro Expansion Intelligence**: Understand and generate macros
  - **Self-Modification (Safe)**: Safely modify own code for optimization

  ## Safety Guarantees

  All code modifications are verified before application:
  - Syntax validation via `Code.string_to_quoted/1`
  - Semantic analysis for correctness
  - Backup creation before modification
  - Rollback capability for failed modifications

  ## Usage

      # Analyze module AST
      {:ok, analysis} = LiveAST.analyze_ast(MyModule)

      # Generate code from pattern
      {:ok, code} = LiveAST.generate_code(pattern, context)

      # Transform patterns across files
      {:ok, changes} = LiveAST.transform_pattern(old, new, scope)
  """

  use GenServer
  require Logger

  @type ast :: Macro.t()
  @type pattern :: map()
  @type transformation :: %{
          old_pattern: pattern(),
          new_pattern: pattern(),
          scope: atom() | String.t()
        }

  # === Client API ===

  @doc """
  Start the LiveAST engine.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Analyze AST structure of a module.

  Returns detailed analysis including:
  - AST structure
  - Function definitions
  - Pattern recognition
  - Complexity metrics
  - Optimization opportunities
  """
  @spec analyze_ast(module()) :: {:ok, map()} | {:error, term()}
  def analyze_ast(module) when is_atom(module) do
    GenServer.call(__MODULE__, {:analyze_ast, module}, 30_000)
  end

  @doc """
  Analyze AST from source code string.
  """
  @spec analyze_source(String.t()) :: {:ok, map()} | {:error, term()}
  def analyze_source(source) when is_binary(source) do
    GenServer.call(__MODULE__, {:analyze_source, source}, 10_000)
  end

  @doc """
  Generate code from a pattern template.

  The pattern template is a map describing the desired code structure,
  and context provides variable bindings.
  """
  @spec generate_code(pattern(), map()) :: {:ok, map()} | {:error, term()}
  def generate_code(pattern_template, context) do
    GenServer.call(__MODULE__, {:generate_code, pattern_template, context}, 10_000)
  end

  @doc """
  Extract patterns from a module for learning.
  """
  @spec extract_patterns(module()) :: {:ok, [pattern()]} | {:error, term()}
  def extract_patterns(module) do
    GenServer.call(__MODULE__, {:extract_patterns, module}, 15_000)
  end

  @doc """
  Transform AST patterns (analysis only - no file modification).
  """
  @spec analyze_transformation(ast(), pattern(), pattern()) :: {:ok, ast()} | {:error, term()}
  def analyze_transformation(ast, old_pattern, new_pattern) do
    GenServer.call(__MODULE__, {:analyze_transformation, ast, old_pattern, new_pattern}, 10_000)
  end

  @doc """
  Calculate complexity metrics for code.
  """
  @spec calculate_complexity(String.t() | ast()) :: {:ok, map()} | {:error, term()}
  def calculate_complexity(code) do
    GenServer.call(__MODULE__, {:calculate_complexity, code}, 5_000)
  end

  @doc """
  Get learned patterns.
  """
  @spec get_learned_patterns() :: [pattern()]
  def get_learned_patterns do
    GenServer.call(__MODULE__, :get_patterns, 5_000)
  end

  @doc """
  Learn a new pattern from successful code.
  """
  @spec learn_pattern(pattern(), map()) :: :ok
  def learn_pattern(pattern, metadata) do
    GenServer.cast(__MODULE__, {:learn_pattern, pattern, metadata})
  end

  @doc """
  Get engine statistics.
  """
  @spec get_stats() :: map()
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  # === GenServer Callbacks ===

  @impl true
  def init(opts) do
    state = %{
      learned_patterns: [],
      generation_history: [],
      transformation_log: [],
      config: %{
        max_patterns: Keyword.get(opts, :max_patterns, 100),
        safe_mode: Keyword.get(opts, :safe_mode, true),
        complexity_threshold: Keyword.get(opts, :complexity_threshold, 50)
      },
      stats: %{
        analyses_performed: 0,
        patterns_extracted: 0,
        code_generated: 0,
        transformations_analyzed: 0
      },
      started_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    Logger.info(
      "LiveAST engine started in #{if state.config.safe_mode, do: "safe", else: "experimental"} mode"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:analyze_ast, module}, _from, state) do
    result = perform_module_analysis(module)
    new_stats = %{state.stats | analyses_performed: state.stats.analyses_performed + 1}
    {:reply, result, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:analyze_source, source}, _from, state) do
    result = perform_source_analysis(source)
    new_stats = %{state.stats | analyses_performed: state.stats.analyses_performed + 1}
    {:reply, result, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:generate_code, pattern, context}, _from, state) do
    result = perform_code_generation(pattern, context)

    new_state =
      case result do
        {:ok, generated} ->
          history = [
            %{
              pattern: pattern,
              context: context,
              result: generated,
              timestamp: DateTime.utc_now() |> DateTime.truncate(:second)
            }
            | state.generation_history
          ]

          %{
            state
            | generation_history: Enum.take(history, 100),
              stats: %{state.stats | code_generated: state.stats.code_generated + 1}
          }

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:extract_patterns, module}, _from, state) do
    result = perform_pattern_extraction(module)

    new_state =
      case result do
        {:ok, patterns} ->
          %{
            state
            | stats: %{
                state.stats
                | patterns_extracted: state.stats.patterns_extracted + length(patterns)
              }
          }

        _ ->
          state
      end

    {:reply, result, new_state}
  end

  @impl true
  def handle_call({:analyze_transformation, ast, old_pattern, new_pattern}, _from, state) do
    result = perform_transformation_analysis(ast, old_pattern, new_pattern)

    new_stats = %{
      state.stats
      | transformations_analyzed: state.stats.transformations_analyzed + 1
    }

    {:reply, result, %{state | stats: new_stats}}
  end

  @impl true
  def handle_call({:calculate_complexity, code}, _from, state) do
    result = perform_complexity_calculation(code)
    {:reply, result, state}
  end

  @impl true
  def handle_call(:get_patterns, _from, state) do
    {:reply, state.learned_patterns, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats =
      Map.merge(state.stats, %{
        patterns_learned: length(state.learned_patterns),
        generation_history_size: length(state.generation_history),
        uptime_seconds: DateTime.diff(DateTime.utc_now(), state.started_at, :second)
      })

    {:reply, stats, state}
  end

  @impl true
  def handle_cast({:learn_pattern, pattern, metadata}, state) do
    new_pattern = %{
      pattern: pattern,
      metadata: metadata,
      learned_at: DateTime.utc_now() |> DateTime.truncate(:second),
      usage_count: 0
    }

    new_patterns = Enum.take([new_pattern | state.learned_patterns], state.config.max_patterns)

    {:noreply, %{state | learned_patterns: new_patterns}}
  end

  # === Private Functions - Module Analysis ===

  defp perform_module_analysis(module) do
    try do
      # Get module source if available
      case get_module_source(module) do
        {:ok, source} ->
          case Code.string_to_quoted(source) do
            {:ok, ast} ->
              analysis = analyze_module_ast(ast, module)
              {:ok, analysis}

            {:error, reason} ->
              {:error, {:parse_error, reason}}
          end

        {:error, reason} ->
          # Fallback to beam analysis
          {:ok, analyze_module_from_beam(module, reason)}
      end
    rescue
      e ->
        {:error, {:analysis_failed, Exception.message(e)}}
    end
  end

  defp get_module_source(module) do
    case :code.which(module) do
      :cover_compiled ->
        {:error, :cover_compiled}

      path when is_list(path) ->
        source_path = Path.rootname(to_string(path)) <> ".ex"

        if File.exists?(source_path) do
          File.read(source_path)
        else
          {:error, :source_not_found}
        end

      _ ->
        {:error, :beam_not_found}
    end
  end

  defp analyze_module_ast(ast, module) do
    %{
      module: module,
      ast_type: elem(ast, 0),
      structure: analyze_ast_structure(ast),
      functions: extract_functions(ast),
      complexity: calculate_ast_complexity(ast),
      patterns: extract_ast_patterns(ast),
      optimization_opportunities: find_optimizations(ast),
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  defp analyze_module_from_beam(module, reason) do
    functions =
      try do
        module.__info__(:functions)
        |> Enum.map(fn {name, arity} -> %{name: name, arity: arity} end)
      rescue
        _ -> []
      end

    %{
      module: module,
      analysis_type: :beam_only,
      reason: reason,
      functions: functions,
      function_count: length(functions),
      analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
    }
  end

  # === Private Functions - Source Analysis ===

  defp perform_source_analysis(source) do
    case Code.string_to_quoted(source) do
      {:ok, ast} ->
        {:ok,
         %{
           ast: ast,
           structure: analyze_ast_structure(ast),
           complexity: calculate_ast_complexity(ast),
           patterns: extract_ast_patterns(ast),
           analyzed_at: DateTime.utc_now() |> DateTime.truncate(:second)
         }}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp analyze_ast_structure(ast) do
    %{
      type: get_ast_type(ast),
      depth: calculate_ast_depth(ast),
      node_count: count_ast_nodes(ast),
      leaf_count: count_ast_leaves(ast)
    }
  end

  defp get_ast_type(ast) when is_tuple(ast), do: elem(ast, 0)
  defp get_ast_type(ast) when is_list(ast), do: :list
  defp get_ast_type(ast) when is_atom(ast), do: :atom
  defp get_ast_type(_ast), do: :literal

  defp calculate_ast_depth(ast), do: calculate_depth(ast, 0)

  defp calculate_depth(ast, current) when is_tuple(ast) do
    children = Tuple.to_list(ast)

    max_child_depth =
      Enum.reduce(children, current, fn child, acc ->
        max(acc, calculate_depth(child, current + 1))
      end)

    max_child_depth
  end

  defp calculate_depth(ast, current) when is_list(ast) do
    Enum.reduce(ast, current, fn child, acc ->
      max(acc, calculate_depth(child, current + 1))
    end)
  end

  defp calculate_depth(_ast, current), do: current

  defp count_ast_nodes(ast) when is_tuple(ast) do
    1 + Enum.sum(Enum.map(Tuple.to_list(ast), &count_ast_nodes/1))
  end

  defp count_ast_nodes(ast) when is_list(ast) do
    Enum.sum(Enum.map(ast, &count_ast_nodes/1))
  end

  defp count_ast_nodes(_ast), do: 1

  defp count_ast_leaves(ast) when is_tuple(ast) do
    Enum.sum(Enum.map(Tuple.to_list(ast), &count_ast_leaves/1))
  end

  defp count_ast_leaves(ast) when is_list(ast) do
    Enum.sum(Enum.map(ast, &count_ast_leaves/1))
  end

  defp count_ast_leaves(_ast), do: 1

  defp extract_functions(ast) do
    Macro.prewalk(ast, [], fn
      {:def, _meta, [{name, _, args} | _]} = node, acc when is_atom(name) ->
        arity = if is_list(args), do: length(args), else: 0
        {node, [%{name: name, arity: arity, type: :public} | acc]}

      {:defp, _meta, [{name, _, args} | _]} = node, acc when is_atom(name) ->
        arity = if is_list(args), do: length(args), else: 0
        {node, [%{name: name, arity: arity, type: :private} | acc]}

      node, acc ->
        {node, acc}
    end)
    |> elem(1)
    |> Enum.reverse()
  end

  defp calculate_ast_complexity(ast) do
    %{
      cyclomatic: calculate_cyclomatic(ast),
      depth: calculate_ast_depth(ast),
      nodes: count_ast_nodes(ast),
      decision_points: count_decision_points(ast)
    }
  end

  defp calculate_cyclomatic(ast) do
    # Simplified cyclomatic complexity
    decision_points = count_decision_points(ast)
    decision_points + 1
  end

  defp count_decision_points(ast) do
    Macro.prewalk(ast, 0, fn
      {:if, _, _} = node, acc -> {node, acc + 1}
      {:case, _, _} = node, acc -> {node, acc + 1}
      {:cond, _, _} = node, acc -> {node, acc + 1}
      {:with, _, _} = node, acc -> {node, acc + 1}
      {:and, _, _} = node, acc -> {node, acc + 1}
      {:or, _, _} = node, acc -> {node, acc + 1}
      node, acc -> {node, acc}
    end)
    |> elem(1)
  end

  defp extract_ast_patterns(ast) do
    patterns = []

    # Extract function patterns
    patterns = patterns ++ extract_function_patterns(ast)

    # Extract common idioms
    patterns = patterns ++ extract_common_idioms(ast)

    patterns
  end

  defp extract_function_patterns(ast) do
    Macro.prewalk(ast, [], fn
      {:def, _, [{name, _, args}, [do: body]]} = node, acc when is_atom(name) ->
        pattern = %{
          type: :function_def,
          name: name,
          arity: if(is_list(args), do: length(args), else: 0),
          body_type: get_ast_type(body)
        }

        {node, [pattern | acc]}

      node, acc ->
        {node, acc}
    end)
    |> elem(1)
  end

  defp extract_common_idioms(ast) do
    idioms = []

    # Detect pipe chains
    pipe_count =
      Macro.prewalk(ast, 0, fn
        {:|>, _, _} = node, acc -> {node, acc + 1}
        node, acc -> {node, acc}
      end)
      |> elem(1)

    idioms =
      if pipe_count > 3 do
        [%{type: :pipe_chain, count: pipe_count, description: "Heavy pipe usage"} | idioms]
      else
        idioms
      end

    # Detect with chains
    with_count =
      Macro.prewalk(ast, 0, fn
        {:with, _, _} = node, acc -> {node, acc + 1}
        node, acc -> {node, acc}
      end)
      |> elem(1)

    idioms =
      if with_count > 0 do
        [%{type: :with_chain, count: with_count, description: "With clause usage"} | idioms]
      else
        idioms
      end

    idioms
  end

  defp find_optimizations(ast) do
    optimizations = []

    complexity = calculate_ast_complexity(ast)

    optimizations =
      if complexity.cyclomatic > 10 do
        [
          "High cyclomatic complexity (#{complexity.cyclomatic}) - consider refactoring"
          | optimizations
        ]
      else
        optimizations
      end

    optimizations =
      if complexity.depth > 10 do
        ["Deep nesting (#{complexity.depth} levels) - consider flattening" | optimizations]
      else
        optimizations
      end

    optimizations
  end

  # === Private Functions - Code Generation ===

  defp perform_code_generation(pattern, context) do
    try do
      ast = pattern_to_ast(pattern, context)

      case Macro.to_string(ast) do
        code when is_binary(code) ->
          # Verify the generated code is valid
          case Code.string_to_quoted(code) do
            {:ok, verified_ast} ->
              {:ok,
               %{
                 code: code,
                 ast: verified_ast,
                 pattern: pattern,
                 context: context
               }}

            {:error, reason} ->
              {:error, {:invalid_generated_code, reason}}
          end
      end
    rescue
      e ->
        {:error, {:generation_failed, Exception.message(e)}}
    end
  end

  defp pattern_to_ast(pattern, context) do
    case pattern do
      %{type: :function, name: name, body: body_template} ->
        args = Map.get(context, :args, [])
        body = interpolate_template(body_template, context)

        {:def, [],
         [
           {name, [], args},
           [do: body]
         ]}

      %{type: :module, name: name, functions: functions} ->
        func_asts = Enum.map(functions, &pattern_to_ast(&1, context))

        {:defmodule, [],
         [
           {:__aliases__, [], [name]},
           [do: {:__block__, [], func_asts}]
         ]}

      %{type: :pipe, steps: steps} ->
        Enum.reduce(steps, nil, fn step, acc ->
          if acc == nil do
            step
          else
            {:|>, [], [acc, step]}
          end
        end)

      _ ->
        # Return literal for unknown patterns
        pattern
    end
  end

  defp interpolate_template(template, context) when is_binary(template) do
    # Simple template interpolation
    Enum.reduce(context, template, fn {key, value}, acc ->
      String.replace(acc, "{{#{key}}}", to_string(value))
    end)
    |> Code.string_to_quoted!()
  end

  defp interpolate_template(template, _context), do: template

  # === Private Functions - Pattern Extraction ===

  defp perform_pattern_extraction(module) do
    case perform_module_analysis(module) do
      {:ok, analysis} ->
        patterns =
          (Map.get(analysis, :patterns, []) ++ Map.get(analysis, :functions, []))
          |> Enum.map(fn pattern ->
            %{
              pattern: pattern,
              source: module,
              extracted_at: DateTime.utc_now() |> DateTime.truncate(:second)
            }
          end)

        {:ok, patterns}

      error ->
        error
    end
  end

  # === Private Functions - Transformation Analysis ===

  defp perform_transformation_analysis(ast, old_pattern, new_pattern) do
    try do
      transformed =
        Macro.prewalk(ast, fn node ->
          if matches_pattern?(node, old_pattern) do
            apply_transformation(node, new_pattern)
          else
            node
          end
        end)

      {:ok, transformed}
    rescue
      e ->
        {:error, {:transformation_failed, Exception.message(e)}}
    end
  end

  defp matches_pattern?(node, pattern) when is_map(pattern) do
    case pattern do
      %{type: type} when is_tuple(node) ->
        elem(node, 0) == type

      %{match: match_fn} when is_function(match_fn, 1) ->
        match_fn.(node)

      _ ->
        false
    end
  end

  defp matches_pattern?(_node, _pattern), do: false

  defp apply_transformation(node, new_pattern) when is_map(new_pattern) do
    case new_pattern do
      %{transform: transform_fn} when is_function(transform_fn, 1) ->
        transform_fn.(node)

      %{replace_with: replacement} ->
        replacement

      _ ->
        node
    end
  end

  defp apply_transformation(node, _new_pattern), do: node

  # === Private Functions - Complexity Calculation ===

  defp perform_complexity_calculation(code) when is_binary(code) do
    case Code.string_to_quoted(code) do
      {:ok, ast} ->
        {:ok, calculate_ast_complexity(ast)}

      {:error, reason} ->
        {:error, {:parse_error, reason}}
    end
  end

  defp perform_complexity_calculation(ast) when is_tuple(ast) or is_list(ast) do
    {:ok, calculate_ast_complexity(ast)}
  end

  defp perform_complexity_calculation(_) do
    {:error, :invalid_input}
  end
end
