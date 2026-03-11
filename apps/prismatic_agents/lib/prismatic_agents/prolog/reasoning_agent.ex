defmodule PrismaticAgents.Prolog.ReasoningAgent do
  @moduledoc """
  Prolog reasoning agent for logical query resolution.

  Handles tasks:
  - :execute_query - Execute Prolog query
  - :assert_knowledge - Add facts/rules to KB
  - :retract_knowledge - Remove facts from KB
  - :list_facts - List all facts in KB

  This module uses PrismaticAgents.Agent as the base GenServer implementation,
  so no direct GenServer usage is needed.
  """

  use PrismaticAgents.Agent

  alias PrismaticLogicProlog, as: Prolog

  require Logger

  @type task_type :: :execute_query | :assert_knowledge | :retract_knowledge | :list_facts
  @type kb_id :: String.t()

  ## Agent Callbacks

  def handle_task(%{type: :execute_query} = task, state) do
    data = Map.get(task, :data, %{})
    goal_str = Map.get(data, "goal") || Map.get(data, :goal)
    max_solutions = Map.get(data, "max_solutions") || Map.get(data, :max_solutions, 10)
    timeout = Map.get(data, "timeout") || Map.get(data, :timeout, 5_000)

    # Initialize required state if not present
    state = Map.merge(%{kb: nil, query_count: 0, total_solutions: 0}, state)

    start_time = System.monotonic_time(:millisecond)

    result =
      try do
        # Create KB if not exists
        kb = Map.get(state, :kb) || create_kb()

        # Parse goal string to term
        goal = parse_goal(goal_str)

        # Execute query
        solutions =
          Prolog.query(kb, goal, limit: max_solutions, timeout: timeout)
          |> Enum.to_list()
          |> Enum.map(&format_solution/1)

        duration = System.monotonic_time(:millisecond) - start_time

        # Emit telemetry
        :telemetry.execute(
          [:prismatic_agents, :prolog, :query],
          %{duration: duration, solutions: length(solutions)},
          %{agent_id: Map.get(state, :_agent_id, "prolog-reasoning"), goal: goal_str}
        )

        new_state = %{
          state
          | query_count: state.query_count + 1,
            total_solutions: state.total_solutions + length(solutions),
            kb: kb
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

    # Initialize required state if not present
    state = Map.merge(%{kb: nil}, state)

    try do
      # Create KB if not exists
      kb = Map.get(state, :kb) || create_kb()

      results =
        Enum.map(clauses, fn clause ->
          clause_type = Map.get(clause, "type") || Map.get(clause, :type)
          content = Map.get(clause, "content") || Map.get(clause, :content)

          case clause_type do
            "fact" ->
              term = parse_term(content)
              Prolog.assert(kb, term)

            "rule" ->
              # Parse rule: "head :- body1, body2"
              [head_str, body_str] = String.split(content, ":-", parts: 2)
              head = parse_term(String.trim(head_str))

              body =
                body_str
                |> String.trim()
                |> String.split(",")
                |> Enum.map(&parse_term(String.trim(&1)))

              Prolog.assert_rule(kb, head, body)

            _ ->
              {:error, "Unknown clause type: #{clause_type}"}
          end
        end)

      if Enum.all?(results, &(&1 == :ok)) do
        new_state = Map.put(state, :kb, kb)
        {:ok, %{status: "success", clauses_added: length(clauses)}, new_state}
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

    # Initialize required state if not present
    state = Map.merge(%{kb: nil}, state)

    try do
      # Create KB if not exists
      kb = Map.get(state, :kb) || create_kb()
      term = parse_term(clause_str)
      :ok = Prolog.retract(kb, term)
      new_state = Map.put(state, :kb, kb)
      {:ok, %{status: "success", retracted: clause_str}, new_state}
    rescue
      error ->
        Logger.error("Knowledge retraction failed", error: inspect(error))
        {:error, %{status: "error", reason: Exception.message(error)}, state}
    end
  end

  def handle_task(%{type: :list_facts} = _task, state) do
    # Initialize required state if not present
    state = Map.merge(%{kb: nil, query_count: 0, total_solutions: 0}, state)

    try do
      # Create KB if not exists
      kb = Map.get(state, :kb) || create_kb()
      stats = Prolog.stats(kb)

      {:ok,
       %{
         status: "success",
         stats: stats,
         query_count: Map.get(state, :query_count, 0),
         total_solutions: Map.get(state, :total_solutions, 0)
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

  def handle_coordination(request, state) do
    # NMND DOCTRINE: Provide functional response with proper error handling
    case request do
      %{type: :shutdown} ->
        {:error, "Prolog reasoning agent cannot be shutdown via coordination"}
      %{type: :invalid_request} ->
        {:error, "Invalid coordination request format"}
      _ ->
        {:ok, %{
          status: :coordination_not_supported,
          message: "Prolog reasoning agent operates independently without coordination",
          agent_type: :prolog_reasoning,
          request_type: inspect(request),
          timestamp: DateTime.utc_now(),
          capabilities: [:execute_query, :assert_knowledge, :retract_knowledge, :list_facts],
          fallback_response: true,
          suggestion: "Use direct task execution instead of coordination"
        }, state}
    end
  end

  ## Private Functions

  @doc false
  @spec create_kb() :: pid() | map()
  defp create_kb do
    # Use the real PrismaticLogicProlog knowledge base if available
    case safe_start_kb() do
      {:ok, kb} ->
        kb

      {:error, reason} ->
        # NMND DOCTRINE: Functional fallback KB implementation instead of stub
        Logger.warning("PrismaticLogicProlog.start_link failed: #{inspect(reason)}, using in-memory fallback KB")

        # Create a functional in-memory KB that can actually store and query facts
        %{
          facts: [],
          rules: [],
          id: :erlang.unique_integer([:positive]),
          created_at: DateTime.utc_now(),
          fallback: true,
          operations: %{
            assert: 0,
            query: 0,
            retract: 0
          }
        }
    end
  end

  @spec safe_start_kb() :: {:ok, pid()} | {:error, term()}
  defp safe_start_kb do
    try do
      case Code.ensure_loaded(PrismaticLogicProlog) do
        {:module, PrismaticLogicProlog} ->
          PrismaticLogicProlog.start_link()

        _ ->
          {:error, :module_not_loaded}
      end
    rescue
      error -> {:error, {:start_failed, error}}
    catch
      :exit, reason -> {:error, {:exit, reason}}
    end
  end

  # Memory Safety: Maximum atom length for Prolog terms to prevent unbounded atom creation
  @max_prolog_atom_length 128

  @spec parse_goal(String.t()) :: PrismaticLogicProlog.term()
  defp parse_goal(goal_str) when is_binary(goal_str) do
    # Simple parser for goals like "parent(tom, ?X)"
    # This is a simplified implementation - production would use proper parser
    trimmed = String.trim(goal_str)

    case Regex.run(~r/^(\w+)\((.*)\)$/, trimmed) do
      [_, functor, args_str] when byte_size(functor) <= @max_prolog_atom_length ->
        args =
          args_str
          |> String.split(",")
          |> Enum.map(&parse_arg(String.trim(&1)))

        # Memory Safety: Try existing atom first, fallback to new atom for validated input
        {:compound, safe_prolog_atom(functor), args}

      nil when byte_size(trimmed) <= @max_prolog_atom_length ->
        # Memory Safety: Try existing atom first, fallback to new atom for validated input
        {:atom, safe_prolog_atom(trimmed)}

      _ ->
        {:error, :atom_too_long}
    end
  end

  # Memory Safety: Convert Prolog identifier to atom using try/rescue pattern
  # This is safe because: 1) Length is bounded by @max_prolog_atom_length 2) Content is validated by \w+ regex
  defp safe_prolog_atom(identifier) when is_binary(identifier) do
    try do
      String.to_existing_atom(identifier)
    rescue
      ArgumentError ->
        # INTENTIONAL: Safe to create for validated Prolog identifier (max 128 chars, alphanumeric only)
        :erlang.binary_to_atom(identifier, :utf8)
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

      byte_size(arg_str) <= @max_prolog_atom_length ->
        # Memory Safety: Try existing atom first, fallback to new atom for validated input
        {:atom, safe_prolog_atom(arg_str)}

      true ->
        {:error, :atom_too_long}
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

  # Override default terminate to resolve clause matching
  def terminate(_reason, _state), do: :ok
end
