defmodule PrismaticLogicProlog.Resolution do
  @moduledoc """
  SLD resolution with backtracking as streams.

  Implements selective linear definite (SLD) resolution for goal solving
  with lazy backtracking using Elixir streams.

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Resolution, Term}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> stream = Resolution.resolve(kb, [goal], %{})
      iex> solutions = Enum.take(stream, 10)
      iex> length(solutions) > 0
      true
  """

  alias PrismaticLogicProlog.{KnowledgeBase, Term, Unification}

  @type goal :: Term.t()
  @type goal_list :: [goal()]
  @type substitution :: Unification.substitution()
  @type resolution_opts :: [
          max_depth: pos_integer(),
          timeout: pos_integer(),
          max_solutions: pos_integer() | :infinity
        ]

  @default_max_depth 1_000
  @default_timeout 5_000
  @default_max_solutions :infinity

  @doc """
  Resolves a list of goals using SLD resolution.

  Returns a stream of substitutions representing solutions.

  ## Options

  - `:max_depth` - Maximum recursion depth (default: 1000)
  - `:timeout` - Query timeout in ms (default: 5000)
  - `:max_solutions` - Maximum number of solutions (default: :infinity)

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Resolution}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> stream = Resolution.resolve(kb, [goal], %{})
      iex> is_function(stream)
      true
  """
  @spec resolve(pid(), goal_list(), substitution(), resolution_opts()) :: Stream.t()
  def resolve(kb, goals, substitution \\ %{}, opts \\ []) do
    max_depth = Keyword.get(opts, :max_depth, @default_max_depth)
    timeout = Keyword.get(opts, :timeout, @default_timeout)
    max_solutions = Keyword.get(opts, :max_solutions, @default_max_solutions)

    start_time = System.monotonic_time(:millisecond)

    Stream.resource(
      fn -> {[{goals, substitution, 0}], 0, start_time} end,
      fn {stack, solution_count, start_time} ->
        cond do
          # Check solution limit
          max_solutions != :infinity and solution_count >= max_solutions ->
            {:halt, {stack, solution_count, start_time}}

          # Check timeout
          System.monotonic_time(:millisecond) - start_time > timeout ->
            {:halt, {stack, solution_count, start_time}}

          # Process stack
          true ->
            case stack do
              [] ->
                {:halt, {stack, solution_count, start_time}}

              [{[], sub, _depth} | rest] ->
                # Success - all goals satisfied
                # Normalize substitution to resolve variable chains
                normalized_sub = normalize_substitution(sub)
                {[normalized_sub], {rest, solution_count + 1, start_time}}

              [{[goal | remaining_goals], sub, depth} | rest] ->
                if depth >= max_depth do
                  # Max depth exceeded, backtrack
                  {[], {rest, solution_count, start_time}}
                else
                  # Apply current substitution to goal
                  resolved_goal = Unification.apply_substitution(sub, goal)

                  # Get matching clauses
                  {functor, arity} = extract_functor_arity(resolved_goal)
                  clauses = KnowledgeBase.get_clauses(kb, functor, arity)

                  # Create choice points for each matching clause
                  new_stack =
                    process_matching_clauses(
                      clauses,
                      rest,
                      resolved_goal,
                      remaining_goals,
                      sub,
                      depth
                    )

                  {[], {new_stack, solution_count, start_time}}
                end
            end
        end
      end,
      fn _acc -> :ok end
    )
  end

  # Process matching clauses and create choice points
  defp process_matching_clauses(clauses, rest, resolved_goal, remaining_goals, sub, depth) do
    clauses
    |> Enum.reverse()
    |> Enum.reduce(rest, fn clause, acc ->
      case try_clause(clause, resolved_goal, remaining_goals, sub, depth) do
        {:ok, new_goals, new_sub} ->
          [{new_goals, new_sub, depth + 1} | acc]

        :fail ->
          acc
      end
    end)
  end

  # Try to match a clause with a goal
  defp try_clause({:fact, fact}, goal, remaining_goals, sub, _depth) do
    # Rename variables in fact to avoid conflicts
    renamed_fact = rename_variables(fact, sub)

    case Unification.unify(goal, renamed_fact) do
      {:ok, unifier} ->
        # Compose substitutions
        new_sub = Unification.compose_substitutions(sub, unifier)
        {:ok, remaining_goals, new_sub}

      {:error, _} ->
        :fail
    end
  end

  defp try_clause({:rule, head, body}, goal, remaining_goals, sub, _depth) do
    # Rename variables in rule to avoid conflicts with goal and substitution
    goal_vars = extract_variables(goal)
    all_existing_vars = Map.keys(sub) ++ goal_vars |> Enum.uniq()
    renamed_head = rename_variables_with_existing(head, all_existing_vars)
    renamed_body = Enum.map(body, &rename_variables_with_existing(&1, all_existing_vars))

    case Unification.unify(goal, renamed_head) do
      {:ok, unifier} ->
        # Compose substitutions
        new_sub = Unification.compose_substitutions(sub, unifier)
        # Add body goals before remaining goals
        new_goals = renamed_body ++ remaining_goals
        {:ok, new_goals, new_sub}

      {:error, _} ->
        :fail
    end
  end

  # Rename variables to avoid conflicts with existing substitution
  defp rename_variables(term, sub) do
    existing_vars = Map.keys(sub)
    rename_variables_impl(term, existing_vars, %{}, make_ref())
  end

  defp rename_variables_impl({:var, name}, existing_vars, renames, ref) do
    case Map.get(renames, name) do
      nil ->
        # Generate unique name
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
        # Extract any new renames
        new_renames =
          case {arg, new_arg} do
            {{:var, old_name}, {:var, new_name}} -> Map.put(acc, old_name, new_name)
            _ -> acc
          end

        {new_arg, new_renames}
      end)

    {:compound, functor, new_args}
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

  defp extract_functor_arity({:compound, functor, args}) do
    {functor, length(args)}
  end

  defp extract_functor_arity({:atom, atom}) do
    {atom, 0}
  end

  defp extract_functor_arity(atom) when is_atom(atom) do
    {atom, 0}
  end

  defp extract_functor_arity(_term) do
    {:unknown, 0}
  end

  # Extract all variable names from a term
  defp extract_variables({:var, name}), do: [name]
  defp extract_variables({:compound, _functor, args}) do
    args |> Enum.flat_map(&extract_variables/1) |> Enum.uniq()
  end
  defp extract_variables(list) when is_list(list) do
    list |> Enum.flat_map(&extract_variables/1) |> Enum.uniq()
  end
  defp extract_variables(_), do: []

  # Rename variables with explicit existing variable list
  defp rename_variables_with_existing(term, existing_vars) do
    rename_variables_impl(term, existing_vars, %{}, make_ref())
  end

  # Normalize substitution by resolving all variable chains
  defp normalize_substitution(sub) do
    # Apply substitution to all values to resolve variable chains
    sub
    |> Enum.map(fn {var, value} ->
      {var, Unification.apply_substitution(sub, value)}
    end)
    |> Map.new()
  end
end
