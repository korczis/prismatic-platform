defmodule PrismaticMycelialNx.Evolution.DSL do
  @moduledoc """
  Evolution DSL - Metaprogramming for Evolution Pipeline Definition

  Provides a declarative DSL for defining evolution pipelines:
  - Evolution steps with dependencies
  - Conditional execution
  - Parallel and sequential stages
  - Custom transformers

  ## Usage

      defmodule MyEvolutionPipeline do
        use PrismaticMycelialNx.Evolution.DSL

        evolution :optimize_performance do
          step :analyze, &analyze_bottlenecks/1
          step :transform, &apply_optimizations/1, depends_on: [:analyze]
          step :validate, &validate_changes/1, depends_on: [:transform]
        end

        evolution :refactor_patterns do
          step :detect, &detect_patterns/1
          step :suggest, &generate_suggestions/1, depends_on: [:detect]
          step :apply, &apply_refactoring/1, depends_on: [:suggest], condition: &should_apply?/1
        end

        parallel :multi_strategy do
          evolution :optimize_performance
          evolution :refactor_patterns
        end
      end

  ## Compilation

  The DSL is compiled at compile-time into efficient execution graphs,
  leveraging the dependency graph for optimal execution ordering.
  """

  @doc """
  When used, imports the DSL macros.
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticMycelialNx.Evolution.DSL

      Module.register_attribute(__MODULE__, :evolutions, accumulate: true)
      Module.register_attribute(__MODULE__, :steps, accumulate: true)
      Module.register_attribute(__MODULE__, :parallels, accumulate: true)

      @before_compile PrismaticMycelialNx.Evolution.DSL
    end
  end

  @doc """
  Compiles the accumulated evolution definitions.
  """
  defmacro __before_compile__(env) do
    evolutions = Module.get_attribute(env.module, :evolutions) || []
    parallels = Module.get_attribute(env.module, :parallels) || []

    quote do
      @doc """
      Returns all defined evolutions.
      """
      def __evolutions__ do
        unquote(Macro.escape(evolutions))
      end

      @doc """
      Returns all parallel groups.
      """
      def __parallels__ do
        unquote(Macro.escape(parallels))
      end

      @doc """
      Executes a named evolution.
      """
      def execute(name, context \\ %{}) do
        PrismaticMycelialNx.Evolution.DSL.execute_evolution(__MODULE__, name, context)
      end

      @doc """
      Executes a parallel group.
      """
      def execute_parallel(name, context \\ %{}) do
        PrismaticMycelialNx.Evolution.DSL.execute_parallel_group(__MODULE__, name, context)
      end
    end
  end

  @doc """
  Defines an evolution with a block of steps.

  ## Examples

      evolution :optimize do
        step :analyze, &analyze/1
        step :transform, &transform/1, depends_on: [:analyze]
      end
  """
  defmacro evolution(name, do: block) do
    steps = extract_steps(block)

    quote do
      @evolutions {unquote(name), unquote(Macro.escape(steps))}
    end
  end

  @doc """
  Defines a step within an evolution.

  ## Options

  - `:depends_on` - List of step names this step depends on
  - `:condition` - Function that returns boolean, step only runs if true
  - `:timeout` - Timeout in milliseconds (default: 60000)
  - `:retry` - Number of retries on failure (default: 0)

  ## Examples

      step :analyze, &analyze_code/1
      step :transform, &apply_changes/1, depends_on: [:analyze]
      step :validate, &validate/1, depends_on: [:transform], condition: &should_validate?/1
  """
  defmacro step(name, fun, opts \\ []) do
    quote do
      {unquote(name), unquote(fun), unquote(opts)}
    end
  end

  @doc """
  Defines a parallel group of evolutions.

  ## Examples

      parallel :multi_strategy do
        evolution :optimize_performance
        evolution :refactor_patterns
      end
  """
  defmacro parallel(name, do: block) do
    evolutions = extract_parallel_evolutions(block)

    quote do
      @parallels {unquote(name), unquote(evolutions)}
    end
  end

  @doc """
  Defines a conditional block within evolution.

  ## Examples

      when_condition &quality_degraded?/1 do
        step :fix, &auto_fix/1
      end
  """
  defmacro when_condition(condition, do: block) do
    steps = extract_steps(block)

    quote do
      {:conditional, unquote(condition), unquote(Macro.escape(steps))}
    end
  end

  # ============================================================================
  # Runtime Execution
  # ============================================================================

  @doc """
  Executes an evolution defined in a module.

  ## Parameters

  - `module` - Module containing evolution definition
  - `name` - Evolution name
  - `context` - Execution context

  ## Returns

  - `{:ok, result}` - Evolution completed
  - `{:error, reason}` - Evolution failed
  """
  @spec execute_evolution(module(), atom(), map()) :: {:ok, map()} | {:error, term()}
  def execute_evolution(module, name, context) do
    evolutions = apply(module, :__evolutions__, [])

    case Enum.find(evolutions, fn {n, _} -> n == name end) do
      {^name, steps} ->
        execute_steps(steps, context)

      nil ->
        {:error, {:evolution_not_found, name}}
    end
  end

  @doc """
  Executes a parallel group defined in a module.

  ## Parameters

  - `module` - Module containing parallel group definition
  - `name` - Parallel group name
  - `context` - Execution context

  ## Returns

  - `{:ok, results}` - All evolutions completed
  - `{:error, reason}` - One or more evolutions failed
  """
  @spec execute_parallel_group(module(), atom(), map()) :: {:ok, [map()]} | {:error, term()}
  def execute_parallel_group(module, name, context) do
    parallels = apply(module, :__parallels__, [])

    case Enum.find(parallels, fn {n, _} -> n == name end) do
      {^name, evolution_names} ->
        results =
          evolution_names
          |> Task.async_stream(
            fn evo_name ->
              execute_evolution(module, evo_name, context)
            end,
            timeout: 300_000,
            ordered: false
          )
          |> Enum.map(fn
            {:ok, result} -> result
            {:exit, reason} -> {:error, {:task_failed, reason}}
          end)

        if Enum.all?(results, &match?({:ok, _}, &1)) do
          {:ok, Enum.map(results, fn {:ok, r} -> r end)}
        else
          {:error, {:parallel_execution_failed, results}}
        end

      nil ->
        {:error, {:parallel_group_not_found, name}}
    end
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp extract_steps({:__block__, _, statements}) do
    Enum.map(statements, &extract_step/1)
  end

  defp extract_steps(single_statement) do
    [extract_step(single_statement)]
  end

  defp extract_step({:step, _, [name, fun]}) do
    {name, fun, []}
  end

  defp extract_step({:step, _, [name, fun, opts]}) do
    {name, fun, opts}
  end

  defp extract_step({:when_condition, _, [condition, [do: block]]}) do
    {:conditional, condition, extract_steps(block)}
  end

  defp extract_step(other), do: other

  defp extract_parallel_evolutions({:__block__, _, statements}) do
    statements
    |> Enum.map(&extract_evolution_name/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_parallel_evolutions(single_statement) do
    case extract_evolution_name(single_statement) do
      nil -> []
      name -> [name]
    end
  end

  defp extract_evolution_name({:evolution, _, [name]}) when is_atom(name), do: name
  defp extract_evolution_name(_), do: nil

  defp execute_steps(steps, context) do
    # Build execution DAG
    dag = build_execution_dag(steps)

    # Get execution order
    execution_order = topological_sort(dag)

    # Execute steps in order
    result =
      Enum.reduce_while(execution_order, {:ok, context}, fn step_name, {:ok, ctx} ->
        case find_step(steps, step_name) do
          nil ->
            {:halt, {:error, {:step_not_found, step_name}}}

          {^step_name, fun, opts} ->
            case execute_single_step(step_name, fun, opts, ctx) do
              {:ok, new_ctx} -> {:cont, {:ok, new_ctx}}
              {:error, _} = error -> {:halt, error}
              {:skip, ctx} -> {:cont, {:ok, ctx}}
            end
        end
      end)

    case result do
      {:ok, final_context} ->
        {:ok, %{status: :completed, context: final_context, steps_executed: execution_order}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_execution_dag(steps) do
    Enum.reduce(steps, %{nodes: [], edges: []}, fn step, acc ->
      case step do
        {name, _fun, opts} when is_atom(name) ->
          deps = Keyword.get(opts, :depends_on, [])

          edges = Enum.map(deps, fn dep -> {dep, name} end)

          %{
            acc
            | nodes: [name | acc.nodes],
              edges: acc.edges ++ edges
          }

        {:conditional, _condition, nested_steps} ->
          # Flatten conditional steps
          nested_dag = build_execution_dag(nested_steps)

          %{
            acc
            | nodes: acc.nodes ++ nested_dag.nodes,
              edges: acc.edges ++ nested_dag.edges
          }

        _ ->
          acc
      end
    end)
  end

  defp topological_sort(dag) do
    # Kahn's algorithm
    in_degree =
      Enum.reduce(dag.nodes, %{}, fn node, acc ->
        Map.put(acc, node, 0)
      end)

    in_degree =
      Enum.reduce(dag.edges, in_degree, fn {_from, to}, acc ->
        Map.update(acc, to, 1, &(&1 + 1))
      end)

    # Find nodes with no incoming edges
    queue =
      in_degree
      |> Enum.filter(fn {_, degree} -> degree == 0 end)
      |> Enum.map(fn {node, _} -> node end)

    do_topological_sort(queue, dag.edges, in_degree, [])
  end

  defp do_topological_sort([], _edges, _in_degree, result), do: Enum.reverse(result)

  defp do_topological_sort([node | rest], edges, in_degree, result) do
    # Find all nodes that depend on this node
    dependents =
      edges
      |> Enum.filter(fn {from, _to} -> from == node end)
      |> Enum.map(fn {_from, to} -> to end)

    # Decrease in-degree of dependents
    {updated_in_degree, new_ready} =
      Enum.reduce(dependents, {in_degree, []}, fn dep, {deg_acc, ready_acc} ->
        new_degree = Map.get(deg_acc, dep, 0) - 1
        updated_deg = Map.put(deg_acc, dep, new_degree)

        if new_degree == 0 do
          {updated_deg, [dep | ready_acc]}
        else
          {updated_deg, ready_acc}
        end
      end)

    do_topological_sort(rest ++ new_ready, edges, updated_in_degree, [node | result])
  end

  defp find_step(steps, name) do
    Enum.find(steps, fn
      {^name, _, _} -> true
      _ -> false
    end)
  end

  defp execute_single_step(name, fun, opts, context) do
    # Check condition if present
    condition = Keyword.get(opts, :condition)

    should_execute =
      case condition do
        nil -> true
        cond_fun when is_function(cond_fun, 1) -> cond_fun.(context)
        _ -> true
      end

    if should_execute do
      timeout = Keyword.get(opts, :timeout, 60_000)
      retries = Keyword.get(opts, :retry, 0)

      execute_with_retry(name, fun, context, timeout, retries)
    else
      {:skip, context}
    end
  end

  defp execute_with_retry(name, fun, context, timeout, retries_left) do
    task =
      Task.async(fn ->
        try do
          fun.(context)
        rescue
          e -> {:error, {:exception, Exception.message(e)}}
        end
      end)

    case Task.yield(task, timeout) || Task.shutdown(task) do
      {:ok, {:ok, new_context}} ->
        {:ok, new_context}

      {:ok, {:error, reason}} ->
        if retries_left > 0 do
          execute_with_retry(name, fun, context, timeout, retries_left - 1)
        else
          {:error, {:step_failed, name, reason}}
        end

      {:ok, result} when is_map(result) ->
        {:ok, Map.merge(context, result)}

      nil ->
        if retries_left > 0 do
          execute_with_retry(name, fun, context, timeout, retries_left - 1)
        else
          {:error, {:step_timeout, name}}
        end

      {:exit, reason} ->
        {:error, {:step_crashed, name, reason}}
    end
  end
end
