defmodule PrismaticLogicProlog.Resolution do
  @moduledoc """
  SLD resolution with backtracking as streams.

  Implements selective linear definite (SLD) resolution for goal solving
  with lazy backtracking using Elixir streams. Supports the cut operator (!)
  for pruning the search space.

  ## Cut Semantics

  The cut operator (`{:cut}`) prevents backtracking past the clause that
  contains the cut. When cut is encountered:

  1. All remaining choice points for the current predicate are discarded
  2. The current clause becomes the only one tried for the predicate
  3. Goals after the cut in the same clause body are still subject to
     normal backtracking among themselves

  ## Examples

      iex> alias PrismaticLogicProlog.{KnowledgeBase, Resolution, Term}
      iex> {:ok, kb} = KnowledgeBase.start_link()
      iex> KnowledgeBase.assert_fact(kb, {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]})
      iex> goal = {:compound, :parent, [{:atom, :tom}, {:var, "X"}]}
      iex> stream = Resolution.resolve(kb, [goal], %{})
      iex> solutions = Enum.take(stream, 10)
      iex> solutions != []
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

  # Stack entry types:
  # - {:goals, goals, sub, depth, cut_barrier} - Standard goal frame
  # - {:cut_barrier, ref} - Barrier marker for cut pruning
  #
  # When cut is encountered, all entries above the matching cut_barrier
  # are removed from the stack.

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
      fn -> {[{goals, substitution, 0, nil}], 0, start_time} end,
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
            process_stack(stack, solution_count, start_time, kb, max_depth)
        end
      end,
      fn _acc -> :ok end
    )
  end

  # Process the next entry on the resolution stack
  defp process_stack([], solution_count, start_time, _kb, _max_depth) do
    {:halt, {[], solution_count, start_time}}
  end

  # Skip cut barrier markers on the stack (they are only used for cut pruning)
  defp process_stack([{:cut_barrier, _ref} | rest], solution_count, start_time, kb, max_depth) do
    process_stack(rest, solution_count, start_time, kb, max_depth)
  end

  # Success - all goals satisfied
  defp process_stack(
         [{[], sub, _depth, _barrier} | rest],
         solution_count,
         start_time,
         _kb,
         _max_depth
       ) do
    normalized_sub = normalize_substitution(sub)
    {[normalized_sub], {rest, solution_count + 1, start_time}}
  end

  # Process the next goal
  defp process_stack(
         [{[goal | remaining_goals], sub, depth, cut_barrier} | rest],
         solution_count,
         start_time,
         kb,
         max_depth
       ) do
    if depth >= max_depth do
      # Max depth exceeded, backtrack
      {[], {rest, solution_count, start_time}}
    else
      # Check if the goal is a cut
      case goal do
        {:cut} ->
          # Cut: prune all choice points back to the cut barrier
          pruned_stack = prune_to_barrier(rest, cut_barrier)
          # Continue with remaining goals after cut, but with no barrier
          # (the cut has been consumed)
          new_entry = {remaining_goals, sub, depth, nil}
          {[], {[new_entry | pruned_stack], solution_count, start_time}}

        :cut ->
          # Handle bare :cut atom as well
          pruned_stack = prune_to_barrier(rest, cut_barrier)
          new_entry = {remaining_goals, sub, depth, nil}
          {[], {[new_entry | pruned_stack], solution_count, start_time}}

        _ ->
          # Normal goal resolution
          resolved_goal = Unification.apply_substitution(sub, goal)
          {functor, arity} = extract_functor_arity(resolved_goal)
          clauses = KnowledgeBase.get_clauses(kb, functor, arity)

          # Create a cut barrier reference for this predicate call
          barrier_ref = make_ref()

          new_stack =
            process_matching_clauses(
              clauses,
              rest,
              resolved_goal,
              remaining_goals,
              sub,
              depth,
              barrier_ref,
              cut_barrier
            )

          # Insert a cut barrier marker just above the rest of the stack
          # so cut can find where to prune to
          new_stack_with_barrier = insert_cut_barrier(new_stack, rest, barrier_ref)

          {[], {new_stack_with_barrier, solution_count, start_time}}
      end
    end
  end

  # Insert a cut barrier marker into the stack.
  # The barrier is placed between the new choice points and the existing stack.
  defp insert_cut_barrier(new_stack, rest, barrier_ref) do
    # Find where the new entries end and rest begins
    # new_stack = new_entries ++ rest
    # We insert {:cut_barrier, barrier_ref} between them
    new_entries_count = length(new_stack) - length(rest)

    if new_entries_count > 0 do
      {new_entries, old_rest} = Enum.split(new_stack, new_entries_count)
      new_entries ++ [{:cut_barrier, barrier_ref} | old_rest]
    else
      new_stack
    end
  end

  # Prune the stack up to and including the matching cut barrier
  defp prune_to_barrier(stack, nil) do
    # No barrier - prune the entire stack (top-level cut)
    # This matches Prolog behavior where cut at top level
    # commits to the current choice
    prune_to_nearest_barrier(stack)
  end

  defp prune_to_barrier(stack, barrier_ref) do
    # Find and remove everything up to the matching barrier
    Enum.drop_while(stack, fn
      {:cut_barrier, ref} -> ref != barrier_ref
      _ -> true
    end)
    |> case do
      [{:cut_barrier, ^barrier_ref} | rest] -> rest
      other -> other
    end
  end

  # Prune to the nearest cut barrier (for nil barrier case)
  defp prune_to_nearest_barrier(stack) do
    Enum.drop_while(stack, fn
      {:cut_barrier, _} -> false
      _ -> true
    end)
    |> case do
      [{:cut_barrier, _} | rest] -> rest
      other -> other
    end
  end

  # Process matching clauses and create choice points
  defp process_matching_clauses(
         clauses,
         rest,
         resolved_goal,
         remaining_goals,
         sub,
         depth,
         barrier_ref,
         parent_cut_barrier
       ) do
    clauses
    |> Enum.reverse()
    |> Enum.reduce(rest, fn clause, acc ->
      case try_clause(clause, resolved_goal, remaining_goals, sub, depth, barrier_ref) do
        {:ok, new_goals, new_sub, new_barrier} ->
          # If the new entry's barrier is nil but the remaining goals contain
          # a cut from the parent clause, propagate the parent's cut barrier
          effective_barrier =
            if is_nil(new_barrier) and not is_nil(parent_cut_barrier) and
                 Enum.any?(remaining_goals, &Term.is_cut?/1) do
              parent_cut_barrier
            else
              new_barrier
            end

          [{new_goals, new_sub, depth + 1, effective_barrier} | acc]

        :fail ->
          acc
      end
    end)
  end

  # Try to match a clause with a goal
  defp try_clause({:fact, fact}, goal, remaining_goals, sub, _depth, _barrier_ref) do
    # Rename variables in fact to avoid conflicts
    renamed_fact = rename_variables(fact, sub)

    case Unification.unify(goal, renamed_fact) do
      {:ok, unifier} ->
        # Compose substitutions
        new_sub = Unification.compose_substitutions(sub, unifier)
        {:ok, remaining_goals, new_sub, nil}

      {:error, _} ->
        :fail
    end
  end

  defp try_clause({:rule, head, body}, goal, remaining_goals, sub, _depth, barrier_ref) do
    # Rename variables in rule to avoid conflicts with goal and substitution
    # CRITICAL: Use the SAME make_ref() for the entire clause to ensure
    # consistent variable renaming across head and body
    goal_vars = extract_variables(goal)
    all_existing_vars = (Map.keys(sub) ++ goal_vars) |> Enum.uniq()
    # Single ref for the entire clause
    clause_ref = make_ref()

    renamed_head = rename_variables_impl(head, all_existing_vars, %{}, clause_ref)

    # Rename all body goals with the same ref and accumulated renames
    # to ensure variable consistency across the clause
    {renamed_body, _final_renames} =
      Enum.map_reduce(body, %{}, fn body_goal, renames ->
        renamed_goal = rename_variables_impl(body_goal, all_existing_vars, renames, clause_ref)
        # Extract new renames from this goal
        new_renames = extract_renames(body_goal, renamed_goal, renames)
        {renamed_goal, new_renames}
      end)

    case Unification.unify(goal, renamed_head) do
      {:ok, unifier} ->
        # Compose substitutions
        new_sub = Unification.compose_substitutions(sub, unifier)
        # Add body goals before remaining goals
        new_goals = renamed_body ++ remaining_goals

        # If the body contains a cut, propagate the barrier reference
        # so the cut knows which choice points to prune
        body_has_cut = Enum.any?(body, &Term.is_cut?/1)
        effective_barrier = if body_has_cut, do: barrier_ref, else: nil

        {:ok, new_goals, new_sub, effective_barrier}

      {:error, _} ->
        :fail
    end
  end

  # Extract renames that occurred during variable renaming
  defp extract_renames({:var, old_name}, {:var, new_name}, renames) do
    if old_name == new_name do
      renames
    else
      Map.put(renames, old_name, new_name)
    end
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

  # Rename variables to avoid conflicts with existing substitution
  defp rename_variables(term, sub) do
    existing_vars = Map.keys(sub)
    rename_variables_impl(term, existing_vars, %{}, make_ref())
  end

  defp rename_variables_impl({:cut}, _existing_vars, _renames, _ref), do: {:cut}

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

  # Handle improper lists (cons cells) first - e.g., [H|T] where T is a variable
  defp rename_variables_impl([head | tail], existing_vars, renames, ref)
       when not is_list(tail) do
    new_head = rename_variables_impl(head, existing_vars, renames, ref)
    new_tail = rename_variables_impl(tail, existing_vars, renames, ref)
    [new_head | new_tail]
  end

  # Handle proper lists with Enum.map_reduce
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

  # Normalize substitution by resolving all variable chains
  defp normalize_substitution(sub) do
    # Recursively resolve each variable to its final ground term
    # We need to do this iteratively until no more changes occur
    # to handle multi-level variable chains: X -> Y -> Z -> :atom
    normalize_until_stable(sub, sub)
  end

  # Recursively apply substitution until it stabilizes (no more changes)
  defp normalize_until_stable(sub, current_result) do
    # Apply one round of normalization
    next_result =
      current_result
      |> Enum.map(fn {var, value} ->
        {var, fully_resolve_value(value, sub, MapSet.new())}
      end)
      |> Map.new()

    # Check if anything changed
    if next_result == current_result do
      # Stabilized - return result
      next_result
    else
      # Keep going
      normalize_until_stable(sub, next_result)
    end
  end

  # Fully resolve a value by following variable chains to ground terms
  # Track visited variables to prevent infinite loops
  defp fully_resolve_value({:var, name}, sub, visited) do
    if MapSet.member?(visited, name) do
      # Cycle detected - return the variable as-is
      {:var, name}
    else
      case Map.get(sub, name) do
        nil ->
          # Variable not in substitution - it's unbound, keep as-is
          {:var, name}

        value ->
          # Follow the chain
          fully_resolve_value(value, sub, MapSet.put(visited, name))
      end
    end
  end

  defp fully_resolve_value({:compound, functor, args}, sub, visited) do
    # Recursively resolve arguments
    resolved_args = Enum.map(args, &fully_resolve_value(&1, sub, visited))
    {:compound, functor, resolved_args}
  end

  # Handle improper lists (cons cells)
  defp fully_resolve_value([head | tail], sub, visited) when not is_list(tail) do
    [fully_resolve_value(head, sub, visited) | fully_resolve_value(tail, sub, visited)]
  end

  # Handle proper lists
  defp fully_resolve_value(list, sub, visited) when is_list(list) do
    # Recursively resolve list elements
    Enum.map(list, &fully_resolve_value(&1, sub, visited))
  end

  defp fully_resolve_value(term, _sub, _visited) do
    # Ground term (atom, number, etc.) - return as-is
    term
  end
end
