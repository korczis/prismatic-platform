defmodule PrismaticAgents.Prolog.ReasoningAgent do
  @moduledoc """
  Prolog reasoning agent for logical query resolution.

  Handles tasks:
  - :execute_query - Execute Prolog query
  - :assert_knowledge - Add facts/rules to KB
  - :retract_knowledge - Remove facts from KB
  - :list_facts - List all facts in KB
  """

  use PrismaticAgents.Agent

  alias PrismaticLogicProlog, as: Prolog

  require Logger

  @type task_type :: :execute_query | :assert_knowledge | :retract_knowledge | :list_facts
  @type kb_id :: String.t()

  ## Public API

  @doc """
  Starts the reasoning agent with optional knowledge base.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts) do
    opts_with_id = Keyword.put_new(opts, :agent_id, "prolog-reasoning-agent")
    GenServer.start_link(__MODULE__, opts_with_id, name: PrismaticAgents.Registry.via_tuple(opts_with_id[:agent_id]))
  end

  ## Agent Callbacks

  @impl PrismaticAgents.Agent
  def init(opts) do
    kb_id = Keyword.get(opts, :kb_id, "default")
    {:ok, kb} = Prolog.start_link()

    state = %{
      kb: kb,
      kb_id: kb_id,
      query_count: 0,
      total_solutions: 0,
      agent_id: Keyword.get(opts, :agent_id, "prolog-reasoning-agent")
    }

    Logger.info("Prolog ReasoningAgent initialized",
      kb_id: kb_id,
      agent_id: state.agent_id
    )

    {:ok, state}
  end

  @impl PrismaticAgents.Agent
  def handle_task(%{type: :execute_query} = task, state) do
    data = Map.get(task, :data, %{})
    goal_str = Map.get(data, "goal") || Map.get(data, :goal)
    max_solutions = Map.get(data, "max_solutions") || Map.get(data, :max_solutions, 10)
    timeout = Map.get(data, "timeout") || Map.get(data, :timeout, 5_000)

    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # Parse goal string to term
        goal = parse_goal(goal_str)

        # Execute query
        solutions =
          Prolog.query(state.kb, goal, limit: max_solutions, timeout: timeout)
          |> Enum.to_list()
          |> Enum.map(&format_solution/1)

        duration = System.monotonic_time(:millisecond) - start_time

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_agents, :prolog, :query],
          %{duration: duration, solutions: length(solutions)},
          %{agent_id: state.agent_id, goal: goal_str}
        )

        new_state = %{
          state
          | query_count: state.query_count + 1,
            total_solutions: state.total_solutions + length(solutions)
        }

        {:ok,
         %{
           status: "success",
           solutions: solutions,
           count: length(solutions),
           execution_time_ms: duration
         }, new_state}
      rescue
        error ->
          duration = System.monotonic_time(:millisecond) - start_time

          Logger.error("Query execution failed",
            error: inspect(error),
            goal: goal_str
          )

          {:error, %{status: "error", reason: Exception.message(error), duration_ms: duration},
           state}
      end

    result
  end

  def handle_task(%{type: :assert_knowledge} = task, state) do
    data = Map.get(task, :data, %{})
    clauses = Map.get(data, "clauses") || Map.get(data, :clauses, [])

    try do
      results =
        Enum.map(clauses, fn clause ->
          clause_type = Map.get(clause, "type") || Map.get(clause, :type)
          content = Map.get(clause, "content") || Map.get(clause, :content)

          case clause_type do
            "fact" ->
              term = parse_term(content)
              Prolog.assert(state.kb, term)

            "rule" ->
              # Parse rule: "head :- body1, body2"
              [head_str, body_str] = String.split(content, ":-", parts: 2)
              head = parse_term(String.trim(head_str))

              body =
                body_str
                |> String.trim()
                |> String.split(",")
                |> Enum.map(&parse_term(String.trim(&1)))

              Prolog.assert_rule(state.kb, head, body)

            _ ->
              {:error, "Unknown clause type: #{clause_type}"}
          end
        end)

      if Enum.all?(results, &(&1 == :ok)) do
        {:ok, %{status: "success", clauses_added: length(clauses)}, state}
      else
        failures = Enum.count(results, &(&1 != :ok))

        {:error, %{status: "partial_failure", failures: failures, total: length(clauses)},
         state}
      end
    rescue
      error ->
        Logger.error("Knowledge assertion failed", error: inspect(error))
        {:error, %{status: "error", reason: Exception.message(error)}, state}
    end
  end

  def handle_task(%{type: :retract_knowledge} = task, state) do
    data = Map.get(task, :data, %{})
    clause_str = Map.get(data, "clause") || Map.get(data, :clause)

    try do
      term = parse_term(clause_str)
      :ok = Prolog.retract(state.kb, term)
      {:ok, %{status: "success", retracted: clause_str}, state}
    rescue
      error ->
        Logger.error("Knowledge retraction failed", error: inspect(error))
        {:error, %{status: "error", reason: Exception.message(error)}, state}
    end
  end

  def handle_task(%{type: :list_facts} = _task, state) do
    try do
      stats = Prolog.stats(state.kb)

      {:ok,
       %{
         status: "success",
         stats: stats,
         query_count: state.query_count,
         total_solutions: state.total_solutions
       }, state}
    rescue
      error ->
        Logger.error("Failed to list facts", error: inspect(error))
        {:error, %{status: "error", reason: Exception.message(error)}, state}
    end
  end

  def handle_task(task, state) do
    {:error, %{status: "error", reason: "Unknown task type: #{inspect(task.type)}"}, state}
  end

  ## Private Functions

  @spec parse_goal(String.t()) :: PrismaticLogicProlog.term()
  defp parse_goal(goal_str) when is_binary(goal_str) do
    # Simple parser for goals like "parent(tom, ?X)"
    # This is a simplified implementation - production would use proper parser
    case Regex.run(~r/^(\w+)\((.*)\)$/, String.trim(goal_str)) do
      [_, functor, args_str] ->
        args =
          args_str
          |> String.split(",")
          |> Enum.map(&parse_arg(String.trim(&1)))

        {:compound, String.to_atom(functor), args}

      nil ->
        # Simple atom
        {:atom, String.to_atom(goal_str)}
    end
  end

  @spec parse_term(String.t()) :: PrismaticLogicProlog.term()
  defp parse_term(term_str) do
    parse_goal(term_str)
  end

  @spec parse_arg(String.t()) :: PrismaticLogicProlog.term()
  defp parse_arg("?" <> var_name), do: {:var, var_name}
  defp parse_arg("[" <> _rest = list_str), do: parse_list(list_str)

  defp parse_arg(arg_str) do
    cond do
      Regex.match?(~r/^\d+$/, arg_str) ->
        {:number, String.to_integer(arg_str)}

      Regex.match?(~r/^\d+\.\d+$/, arg_str) ->
        {:number, String.to_float(arg_str)}

      Regex.match?(~r/^(\w+)\(/, arg_str) ->
        parse_goal(arg_str)

      true ->
        {:atom, String.to_atom(arg_str)}
    end
  end

  @spec parse_list(String.t()) :: list()
  defp parse_list(list_str) do
    # Simple list parser - handles [1,2,3] format
    inner = list_str |> String.trim_leading("[") |> String.trim_trailing("]")

    if inner == "" do
      []
    else
      inner
      |> String.split(",")
      |> Enum.map(&parse_arg(String.trim(&1)))
    end
  end

  @spec format_solution(map()) :: map()
  defp format_solution(substitution) when is_map(substitution) do
    Enum.into(substitution, %{}, fn {var, term} ->
      {var, format_term(term)}
    end)
  end

  @spec format_term(PrismaticLogicProlog.term()) :: String.t()
  defp format_term({:atom, atom}), do: to_string(atom)
  defp format_term({:number, num}), do: to_string(num)
  defp format_term({:var, var}), do: "?#{var}"

  defp format_term({:compound, functor, args}) do
    args_str = Enum.map_join(args, ", ", &format_term/1)
    "#{functor}(#{args_str})"
  end

  defp format_term(list) when is_list(list) do
    "[#{Enum.map_join(list, ", ", &format_term/1)}]"
  end

  defp format_term(term), do: inspect(term)
end
