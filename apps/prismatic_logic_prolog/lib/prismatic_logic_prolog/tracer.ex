defmodule PrismaticLogicProlog.Tracer do
  @moduledoc """
  Query debugging and tracing for Prolog resolution.

  Provides detailed execution traces for debugging Prolog queries,
  including goal entry/exit, unification attempts, backtracking events,
  and cut operations. Supports configurable verbosity levels for
  different levels of trace detail.

  ## Trace Events

  - `:call` - Goal is being attempted
  - `:exit` - Goal succeeded
  - `:fail` - Goal failed (no matching clauses)
  - `:redo` - Backtracking to try another clause
  - `:cut` - Cut operator executed, pruning search space
  - `:unify_attempt` - Attempting unification with a clause
  - `:unify_success` - Unification succeeded
  - `:unify_fail` - Unification failed

  ## Verbosity Levels

  - `:minimal` - Only Call, Exit, and Fail events
  - `:normal` - Call, Exit, Fail, Redo, and Cut events (default)
  - `:detailed` - All events including unification attempts

  ## Structured Trace Output

  The `trace/3` function returns structured data:

      %{
        steps: [%{type: :call, goal: ..., depth: 0, detail: nil, timestamp: ...}, ...],
        total_inferences: 5,
        result: :success,
        solutions: [%{"X" => {:atom, :bob}}],
        duration_us: 1234,
        verbosity: :normal
      }

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Tracer}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> {solutions, trace} = Tracer.trace_query(kb, [goal])
      iex> length(solutions) > 0
      true
      iex> length(trace) > 0
      true
  """

  alias PrismaticLogicProlog.{KnowledgeBase, Term, Unification}

  @type trace_event :: %{
          type: atom(),
          goal: Term.t() | nil,
          depth: non_neg_integer(),
          detail: String.t() | nil,
          timestamp: integer()
        }

  @type verbosity :: :minimal | :normal | :detailed

  @type trace_result :: %{
          steps: [trace_event()],
          total_inferences: non_neg_integer(),
          result: :success | :failure,
          solutions: [map()],
          duration_us: non_neg_integer(),
          verbosity: verbosity()
        }

  @type trace_opts :: [
          max_depth: pos_integer(),
          timeout: pos_integer(),
          max_solutions: pos_integer() | :infinity
        ]

  @default_max_depth 100
  @default_timeout 5_000
  @default_max_solutions :infinity

  # Events included at each verbosity level
  @minimal_events [:call, :exit, :fail]
  @normal_events [:call, :exit, :fail, :redo, :cut, :depth_limit]
  @detailed_events [
    :call,
    :exit,
    :fail,
    :redo,
    :cut,
    :depth_limit,
    :unify_attempt,
    :unify_success,
    :unify_fail
  ]

  @doc """
  Executes a query with tracing enabled.

  Returns a tuple of `{solutions, trace_events}` where solutions is a list
  of substitution maps and trace_events is a list of trace event maps.

  ## Options

  - `:max_depth` - Maximum recursion depth (default: 100)
  - `:timeout` - Query timeout in milliseconds (default: 5000)
  - `:max_solutions` - Maximum number of solutions (default: :infinity)

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Tracer}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> {solutions, trace} = Tracer.trace_query(kb, [goal])
      iex> length(solutions) >= 1
      true
      iex> is_list(trace)
      true
  """
  @spec trace_query(pid(), [Term.t()], trace_opts()) :: {[map()], [trace_event()]}
  def trace_query(kb, goals, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, @default_max_depth)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_solutions = Keyword.get(opts, :max_solutions, @default_max_solutions)

    start_time = System.monotonic_time(:millisecond)
    trace_ref = make_ref()

    # Initialize trace collector
    trace_agent = start_trace_collector(trace_ref)

    # Run traced resolution
    solutions =
      traced_resolve(
        kb,
        goals,
        %{},
        0,
        max_depth,
        timeout,
        max_solutions,
        start_time,
        trace_agent
      )

    # Collect trace events
    trace_events = get_trace_events(trace_agent)
    stop_trace_collector(trace_agent)

    {solutions, trace_events}
  end

  @doc """
  Formats trace events into a human-readable string.

  ## Examples

      iex> alias PrismaticLogicProlog.Tracer
      iex> events = [%{type: :call, goal: {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}, depth: 0, detail: nil, timestamp: 0}]
      iex> output = Tracer.format_trace(events)
      iex> is_binary(output)
      true
  """
  @spec format_trace([trace_event()]) :: String.t()
  def format_trace(events) do
    events
    |> Enum.map(&format_event/1)
    |> Enum.join("\n")
  end

  @doc """
  Traces a query execution with configurable verbosity.

  Returns a structured trace result containing filtered steps based on
  the verbosity level, total inference count, execution result, solutions,
  and timing information.

  ## Verbosity Levels

  - `:minimal` - Only Call, Exit, and Fail events
  - `:normal` - Call, Exit, Fail, Redo, Cut, and Depth Limit events (default)
  - `:detailed` - All events including unification attempts and results

  ## Options

  - `:max_depth` - Maximum recursion depth (default: 100)
  - `:timeout` - Query timeout in milliseconds (default: 5000)
  - `:max_solutions` - Maximum number of solutions (default: :infinity)

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Tracer}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> {:ok, result} = Tracer.trace(kb, [goal], :normal)
      iex> result.result
      :success
      iex> result.total_inferences > 0
      true
      iex> is_list(result.steps)
      true

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Tracer}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> goal = {:compound, :nonexistent, [{:var, "X"}]}
      iex> {:ok, result} = Tracer.trace(kb, [goal], :minimal)
      iex> result.result
      :failure
      iex> result.solutions
      []
  """
  @spec trace(pid(), [Term.t()], verbosity(), trace_opts()) :: {:ok, trace_result()}
  def trace(kb, goals, verbosity \\ :normal, opts \\ [])

  def trace(kb, goals, verbosity, opts)
      when verbosity in [:minimal, :normal, :detailed] do
    start_us = System.monotonic_time(:microsecond)

    {solutions, all_events} = trace_query(kb, goals, opts)

    end_us = System.monotonic_time(:microsecond)
    duration_us = max(0, end_us - start_us)

    # Filter events by verbosity level
    allowed_types = verbosity_events(verbosity)
    filtered_steps = Enum.filter(all_events, fn event -> event.type in allowed_types end)

    # Count inferences (call events represent individual inference steps)
    total_inferences = Enum.count(all_events, fn event -> event.type == :call end)

    result = %{
      steps: filtered_steps,
      total_inferences: total_inferences,
      result: if(solutions == [], do: :failure, else: :success),
      solutions: solutions,
      duration_us: duration_us,
      verbosity: verbosity
    }

    {:ok, result}
  end

  @doc """
  Formats a structured trace result into a human-readable string.

  Renders the trace result with a header, filtered steps, and a summary
  footer showing inference count, result, and duration.

  ## Examples

      iex> alias PrismaticLogicProlog.Tracer
      iex> result = %{
      ...>   steps: [%{type: :call, goal: {:atom, :test}, depth: 0, detail: nil, timestamp: 0}],
      ...>   total_inferences: 1,
      ...>   result: :success,
      ...>   solutions: [%{}],
      ...>   duration_us: 500,
      ...>   verbosity: :normal
      ...> }
      iex> output = Tracer.format_trace_result(result)
      iex> String.contains?(output, "TRACE")
      true
      iex> String.contains?(output, "SUCCESS")
      true
  """
  @spec format_trace_result(trace_result()) :: String.t()
  def format_trace_result(%{
        steps: steps,
        total_inferences: inferences,
        result: result,
        duration_us: duration,
        verbosity: verbosity
      }) do
    header = "=== TRACE (#{verbosity}) ==="
    body = format_trace(steps)

    result_str = if result == :success, do: "SUCCESS", else: "FAILURE"

    footer =
      "=== #{result_str} | #{inferences} inferences | #{format_duration(duration)} ==="

    [header, body, footer]
    |> Enum.reject(&(&1 == ""))
    |> Enum.join("\n")
  end

  # Private implementation

  @spec verbosity_events(verbosity()) :: [atom()]
  defp verbosity_events(:minimal), do: @minimal_events
  defp verbosity_events(:normal), do: @normal_events
  defp verbosity_events(:detailed), do: @detailed_events

  @spec format_duration(non_neg_integer()) :: String.t()
  defp format_duration(us) when us < 1_000, do: "#{us}us"
  defp format_duration(us) when us < 1_000_000, do: "#{Float.round(us / 1_000, 1)}ms"
  defp format_duration(us), do: "#{Float.round(us / 1_000_000, 2)}s"

  defp start_trace_collector(_ref) do
    {:ok, agent} = Agent.start_link(fn -> [] end)
    agent
  end

  defp stop_trace_collector(agent) do
    Agent.stop(agent)
  end

  defp get_trace_events(agent) do
    Agent.get(agent, fn events -> Enum.reverse(events) end)
  end

  defp add_trace_event(agent, event) do
    Agent.update(agent, fn events -> [event | events] end)
  end

  defp emit_trace(agent, type, goal, depth, detail \\ nil) do
    event = %{
      type: type,
      goal: goal,
      depth: depth,
      detail: detail,
      timestamp: System.monotonic_time(:microsecond)
    }

    add_trace_event(agent, event)
  end

  defp traced_resolve(
         kb,
         goals,
         sub,
         depth,
         max_depth,
         timeout,
         max_solutions,
         start_time,
         trace_agent
       ) do
    if System.monotonic_time(:millisecond) - start_time > timeout do
      []
    else
      do_traced_resolve(
        kb,
        goals,
        sub,
        depth,
        max_depth,
        timeout,
        max_solutions,
        start_time,
        trace_agent
      )
    end
  end

  defp do_traced_resolve(
         _kb,
         [],
         sub,
         _depth,
         _max_depth,
         _timeout,
         _max_solutions,
         _start_time,
         _trace_agent
       ) do
    # All goals satisfied
    [sub]
  end

  defp do_traced_resolve(
         _kb,
         _goals,
         _sub,
         depth,
         max_depth,
         _timeout,
         _max_solutions,
         _start_time,
         trace_agent
       )
       when depth >= max_depth do
    emit_trace(trace_agent, :depth_limit, nil, depth, "max depth #{max_depth} reached")
    []
  end

  defp do_traced_resolve(
         kb,
         [{:cut} | remaining_goals],
         sub,
         depth,
         max_depth,
         timeout,
         max_solutions,
         start_time,
         trace_agent
       ) do
    emit_trace(trace_agent, :cut, {:cut}, depth, "search space pruned")
    # After cut, continue with remaining goals but do not allow backtracking
    # to alternatives for the parent clause
    do_traced_resolve(
      kb,
      remaining_goals,
      sub,
      depth,
      max_depth,
      timeout,
      max_solutions,
      start_time,
      trace_agent
    )
    |> Enum.take(if max_solutions == :infinity, do: 1_000_000, else: max_solutions)
  end

  defp do_traced_resolve(
         kb,
         [goal | remaining_goals],
         sub,
         depth,
         max_depth,
         timeout,
         max_solutions,
         start_time,
         trace_agent
       ) do
    resolved_goal = Unification.apply_substitution(sub, goal)
    emit_trace(trace_agent, :call, resolved_goal, depth)

    {functor, arity} = extract_functor_arity(resolved_goal)
    clauses = KnowledgeBase.get_clauses(kb, functor, arity)

    if clauses == [] do
      emit_trace(trace_agent, :fail, resolved_goal, depth, "no matching clauses")
      []
    else
      solutions =
        clauses
        |> Enum.flat_map(fn clause ->
          try_traced_clause(
            clause,
            resolved_goal,
            remaining_goals,
            sub,
            depth,
            kb,
            max_depth,
            timeout,
            max_solutions,
            start_time,
            trace_agent
          )
        end)

      if solutions == [] do
        emit_trace(trace_agent, :fail, resolved_goal, depth, "all clauses failed")
      end

      limit_solutions(solutions, max_solutions)
    end
  end

  defp try_traced_clause(
         {:fact, fact},
         goal,
         remaining_goals,
         sub,
         depth,
         kb,
         max_depth,
         timeout,
         max_solutions,
         start_time,
         trace_agent
       ) do
    emit_trace(trace_agent, :unify_attempt, goal, depth, "fact: #{inspect(fact)}")

    renamed_fact = rename_variables(fact, sub)

    case Unification.unify(goal, renamed_fact) do
      {:ok, unifier} ->
        emit_trace(trace_agent, :unify_success, goal, depth, "unifier: #{inspect(unifier)}")
        new_sub = Unification.compose_substitutions(sub, unifier)
        emit_trace(trace_agent, :exit, goal, depth)

        traced_resolve(
          kb,
          remaining_goals,
          new_sub,
          depth + 1,
          max_depth,
          timeout,
          max_solutions,
          start_time,
          trace_agent
        )

      {:error, reason} ->
        emit_trace(trace_agent, :unify_fail, goal, depth, "reason: #{inspect(reason)}")
        emit_trace(trace_agent, :redo, goal, depth, "trying next clause")
        []
    end
  end

  defp try_traced_clause(
         {:rule, head, body},
         goal,
         remaining_goals,
         sub,
         depth,
         kb,
         max_depth,
         timeout,
         max_solutions,
         start_time,
         trace_agent
       ) do
    emit_trace(trace_agent, :unify_attempt, goal, depth, "rule head: #{inspect(head)}")

    goal_vars = extract_variables(goal)
    all_existing_vars = (Map.keys(sub) ++ goal_vars) |> Enum.uniq()
    clause_ref = make_ref()

    renamed_head = rename_variables_impl(head, all_existing_vars, %{}, clause_ref)

    {renamed_body, _final_renames} =
      Enum.map_reduce(body, %{}, fn body_goal, renames ->
        renamed_goal = rename_variables_impl(body_goal, all_existing_vars, renames, clause_ref)
        new_renames = extract_renames(body_goal, renamed_goal, renames)
        {renamed_goal, new_renames}
      end)

    case Unification.unify(goal, renamed_head) do
      {:ok, unifier} ->
        emit_trace(trace_agent, :unify_success, goal, depth, "unifier: #{inspect(unifier)}")
        new_sub = Unification.compose_substitutions(sub, unifier)
        new_goals = renamed_body ++ remaining_goals
        emit_trace(trace_agent, :exit, goal, depth, "entering body: #{inspect(renamed_body)}")

        results =
          traced_resolve(
            kb,
            new_goals,
            new_sub,
            depth + 1,
            max_depth,
            timeout,
            max_solutions,
            start_time,
            trace_agent
          )

        # If body contains cut, only return first batch of solutions
        # (cut semantics in traced mode)
        if Enum.any?(body, &Term.is_cut?/1) do
          Enum.take(results, 1)
        else
          results
        end

      {:error, reason} ->
        emit_trace(trace_agent, :unify_fail, goal, depth, "reason: #{inspect(reason)}")
        emit_trace(trace_agent, :redo, goal, depth, "trying next clause")
        []
    end
  end

  defp limit_solutions(solutions, :infinity), do: solutions
  defp limit_solutions(solutions, max), do: Enum.take(solutions, max)

  defp format_event(%{type: type, goal: goal, depth: depth, detail: detail}) do
    indent = String.duplicate("  ", depth)
    type_str = format_type(type)
    goal_str = if goal, do: " #{format_goal(goal)}", else: ""
    detail_str = if detail, do: " [#{detail}]", else: ""

    "#{indent}#{type_str}#{goal_str}#{detail_str}"
  end

  defp format_type(:call), do: "CALL"
  defp format_type(:exit), do: "EXIT"
  defp format_type(:fail), do: "FAIL"
  defp format_type(:redo), do: "REDO"
  defp format_type(:cut), do: "CUT!"
  defp format_type(:unify_attempt), do: "UNIFY?"
  defp format_type(:unify_success), do: "UNIFY+"
  defp format_type(:unify_fail), do: "UNIFY-"
  defp format_type(:depth_limit), do: "DEPTH!"
  defp format_type(other), do: "#{other}"

  defp format_goal({:compound, functor, args}) do
    args_str = Enum.map_join(args, ", ", &format_goal/1)
    "#{functor}(#{args_str})"
  end

  defp format_goal({:atom, atom}), do: "#{atom}"
  defp format_goal({:var, name}), do: "?#{name}"
  defp format_goal({:number, n}), do: "#{n}"
  defp format_goal({:cut}), do: "!"
  defp format_goal(:cut), do: "!"
  defp format_goal(other), do: inspect(other)

  # Variable renaming helpers (duplicated from Resolution for isolation)
  defp rename_variables(term, sub) do
    existing_vars = Map.keys(sub)
    rename_variables_impl(term, existing_vars, %{}, make_ref())
  end

  defp rename_variables_impl({:cut}, _existing_vars, _renames, _ref), do: {:cut}

  defp rename_variables_impl({:var, name}, existing_vars, renames, ref) do
    case Map.get(renames, name) do
      nil ->
        new_name = generate_unique_name(name, existing_vars, ref)
        {:var, new_name}

      new_name ->
        {:var, new_name}
    end
  end

  defp rename_variables_impl({:compound, functor, args}, existing_vars, renames, ref) do
    {new_args, _} =
      Enum.map_reduce(args, renames, fn arg, acc ->
        new_arg = rename_variables_impl(arg, existing_vars, acc, ref)

        new_renames =
          case {arg, new_arg} do
            {{:var, old_name}, {:var, new_name}} -> Map.put(acc, old_name, new_name)
            _ -> acc
          end

        {new_arg, new_renames}
      end)

    {:compound, functor, new_args}
  end

  defp rename_variables_impl([head | tail], existing_vars, renames, ref)
       when not is_list(tail) do
    new_head = rename_variables_impl(head, existing_vars, renames, ref)
    new_tail = rename_variables_impl(tail, existing_vars, renames, ref)
    [new_head | new_tail]
  end

  defp rename_variables_impl(list, existing_vars, renames, ref) when is_list(list) do
    {new_list, _} =
      Enum.map_reduce(list, renames, fn elem, acc ->
        new_elem = rename_variables_impl(elem, existing_vars, acc, ref)

        new_renames =
          case {elem, new_elem} do
            {{:var, old_name}, {:var, new_name}} -> Map.put(acc, old_name, new_name)
            _ -> acc
          end

        {new_elem, new_renames}
      end)

    new_list
  end

  defp rename_variables_impl(term, _existing_vars, _renames, _ref), do: term

  defp generate_unique_name(base_name, existing_vars, ref) do
    ref_suffix = :erlang.phash2(ref, 100_000)
    candidate = "#{base_name}_#{ref_suffix}"

    if candidate in existing_vars do
      generate_unique_name(base_name <> "_", existing_vars, ref)
    else
      candidate
    end
  end

  defp extract_renames({:var, old_name}, {:var, new_name}, renames) do
    if old_name == new_name, do: renames, else: Map.put(renames, old_name, new_name)
  end

  defp extract_renames({:compound, functor, old_args}, {:compound, functor, new_args}, renames) do
    Enum.zip(old_args, new_args)
    |> Enum.reduce(renames, fn {old_arg, new_arg}, acc ->
      extract_renames(old_arg, new_arg, acc)
    end)
  end

  defp extract_renames(old_list, new_list, renames)
       when is_list(old_list) and is_list(new_list) do
    Enum.zip(old_list, new_list)
    |> Enum.reduce(renames, fn {old_elem, new_elem}, acc ->
      extract_renames(old_elem, new_elem, acc)
    end)
  end

  defp extract_renames(_old_term, _new_term, renames), do: renames

  defp extract_functor_arity({:compound, functor, args}), do: {functor, length(args)}
  defp extract_functor_arity({:atom, atom}), do: {atom, 0}
  defp extract_functor_arity(atom) when is_atom(atom), do: {atom, 0}
  defp extract_functor_arity(_term), do: {:unknown, 0}

  defp extract_variables({:var, name}), do: [name]

  defp extract_variables({:compound, _functor, args}) do
    args |> Enum.flat_map(&extract_variables/1) |> Enum.uniq()
  end

  defp extract_variables(list) when is_list(list) do
    list |> Enum.flat_map(&extract_variables/1) |> Enum.uniq()
  end

  defp extract_variables(_), do: []
end
