defmodule PrismaticLogicProlog.Cut do
  @moduledoc """
  Cut operator support for Prolog SLD resolution.

  Provides the cut operator (!) semantics for pruning the search space
  during SLD resolution. The cut prevents backtracking past the clause
  that contains it, committing to the current choice.

  ## Cut Semantics

  When the cut operator is encountered during resolution:

  1. A cut barrier is established when a clause is entered
  2. When `{:cut}` is processed, all choice points above the barrier are pruned
  3. The current clause becomes the only one tried for the predicate
  4. Goals after the cut are still subject to normal backtracking

  ## Cut Categories

  - **Green cuts**: Optimization only, do not change program semantics
  - **Red cuts**: Change program semantics (e.g., negation-as-failure)

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?({:cut})
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?(:cut)
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?({:atom, :foo})
      false

      iex> alias PrismaticLogicProlog.Cut
      iex> {:ok, barrier} = Cut.cut_barrier()
      iex> is_reference(barrier.ref)
      true
  """

  alias PrismaticLogicProlog.Term

  @type barrier :: %{ref: reference(), created_at: integer()}
  @type stack_entry ::
          {list(), map(), non_neg_integer(), reference() | nil}
          | {:cut_barrier, reference()}

  @doc """
  Creates a cut barrier marker with a unique reference.

  The barrier is placed on the resolution stack when entering a clause.
  When cut is encountered, choice points are pruned back to this barrier.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> {:ok, barrier} = Cut.cut_barrier()
      iex> is_reference(barrier.ref)
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> {:ok, b1} = Cut.cut_barrier()
      iex> {:ok, b2} = Cut.cut_barrier()
      iex> b1.ref != b2.ref
      true
  """
  @spec cut_barrier() :: {:ok, barrier()}
  def cut_barrier do
    barrier = %{
      ref: make_ref(),
      created_at: System.monotonic_time(:microsecond)
    }

    {:ok, barrier}
  end

  @doc """
  Creates a cut barrier marker with a specific reference.

  Useful when the barrier reference needs to be pre-determined,
  such as when coordinating between clause entry and cut processing.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> {:ok, barrier} = Cut.cut_barrier(ref)
      iex> barrier.ref == ref
      true
  """
  @spec cut_barrier(reference()) :: {:ok, barrier()}
  def cut_barrier(ref) when is_reference(ref) do
    barrier = %{
      ref: ref,
      created_at: System.monotonic_time(:microsecond)
    }

    {:ok, barrier}
  end

  @doc """
  Checks if a term is the cut operator.

  Recognizes both the tagged form `{:cut}` and the bare atom `:cut`.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?({:cut})
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?(:cut)
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?({:atom, :foo})
      false

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?({:var, "X"})
      false

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_cut?({:compound, :f, [{:atom, :a}]})
      false
  """
  @spec is_cut?(Term.t()) :: boolean()
  def is_cut?({:cut}), do: true
  def is_cut?(:cut), do: true
  def is_cut?(_term), do: false

  @doc """
  Creates a cut term.

  Returns the canonical `{:cut}` representation used throughout the engine.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.cut_term()
      {:cut}
  """
  @spec cut_term() :: {:cut}
  def cut_term, do: {:cut}

  @doc """
  Creates a cut barrier stack entry for the resolution stack.

  This entry is placed on the stack between new choice points and
  existing stack entries. When cut fires, entries are pruned up to
  and including this barrier.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> entry = Cut.barrier_stack_entry(ref)
      iex> {:cut_barrier, ^ref} = entry
      iex> true
      true
  """
  @spec barrier_stack_entry(reference()) :: {:cut_barrier, reference()}
  def barrier_stack_entry(ref) when is_reference(ref) do
    {:cut_barrier, ref}
  end

  @doc """
  Checks if a stack entry is a cut barrier.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_barrier?({:cut_barrier, make_ref()})
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.is_barrier?({[{:atom, :a}], %{}, 0, nil})
      false
  """
  @spec is_barrier?(stack_entry()) :: boolean()
  def is_barrier?({:cut_barrier, _ref}), do: true
  def is_barrier?(_entry), do: false

  @doc """
  Checks if a clause body contains a cut operator.

  Scans the body goals list for any cut term. This is used to determine
  whether a barrier reference should be propagated when entering a clause.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.body_has_cut?([{:compound, :data, [{:var, "X"}]}, {:cut}])
      true

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.body_has_cut?([{:compound, :data, [{:var, "X"}]}])
      false

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.body_has_cut?([])
      false

      iex> alias PrismaticLogicProlog.Cut
      iex> Cut.body_has_cut?([:cut, {:compound, :foo, []}])
      true
  """
  @spec body_has_cut?([Term.t()]) :: boolean()
  def body_has_cut?(body) when is_list(body) do
    Enum.any?(body, &is_cut?/1)
  end

  @doc """
  Prunes choice points from the resolution stack above the cut barrier.

  When cut is encountered during resolution, this function removes all
  stack entries up to and including the matching cut barrier. This
  effectively commits to the current clause and prevents backtracking
  to alternative clauses for the same predicate.

  ## Behavior

  - When `barrier_ref` is a reference: prunes to the matching barrier
  - When `barrier_ref` is `nil`: prunes to the nearest barrier (top-level cut)
  - If no matching barrier is found: returns the stack unchanged

  ## Parameters

  - `stack` - The current resolution stack (list of stack entries)
  - `barrier_ref` - The reference of the barrier to prune to, or `nil`

  ## Returns

  `{:ok, pruned_stack}` with the stack after pruning, or
  `{:error, :no_barrier}` if the stack is empty.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> stack = [
      ...>   {[{:atom, :a}], %{}, 1, nil},
      ...>   {:cut_barrier, ref},
      ...>   {[{:atom, :b}], %{}, 0, nil}
      ...> ]
      iex> {:ok, pruned} = Cut.prune_choice_points(stack, ref)
      iex> length(pruned)
      1
  """
  @spec prune_choice_points([stack_entry()], reference() | nil) ::
          {:ok, [stack_entry()]} | {:error, :no_barrier}
  def prune_choice_points([], _barrier_ref) do
    {:error, :no_barrier}
  end

  def prune_choice_points(stack, nil) do
    {:ok, prune_to_nearest_barrier(stack)}
  end

  def prune_choice_points(stack, barrier_ref) when is_reference(barrier_ref) do
    {:ok, prune_to_specific_barrier(stack, barrier_ref)}
  end

  @doc """
  Inserts a cut barrier into the resolution stack.

  Places the barrier between newly created choice points and the
  existing stack entries. The barrier is identified by `barrier_ref`.

  ## Parameters

  - `new_stack` - The full stack after adding new choice points
  - `rest` - The portion of the stack that existed before new choice points
  - `barrier_ref` - The reference for the new barrier

  ## Returns

  `{:ok, stack_with_barrier}` containing the modified stack.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> new_entry = {[{:atom, :a}], %{}, 1, nil}
      iex> rest = [{[{:atom, :b}], %{}, 0, nil}]
      iex> full_stack = [new_entry | rest]
      iex> {:ok, result} = Cut.insert_barrier(full_stack, rest, ref)
      iex> length(result)
      3
  """
  @spec insert_barrier([stack_entry()], [stack_entry()], reference()) ::
          {:ok, [stack_entry()]}
  def insert_barrier(new_stack, rest, barrier_ref) when is_reference(barrier_ref) do
    new_entries_count = length(new_stack) - length(rest)

    result =
      if new_entries_count > 0 do
        {new_entries, old_rest} = Enum.split(new_stack, new_entries_count)
        new_entries ++ [{:cut_barrier, barrier_ref} | old_rest]
      else
        new_stack
      end

    {:ok, result}
  end

  @doc """
  Determines the effective barrier for a clause entry.

  When entering a clause that contains cut in its body, the barrier
  reference from the predicate call is propagated. Otherwise, no
  barrier is set (nil).

  ## Parameters

  - `body` - The clause body (list of goals)
  - `barrier_ref` - The barrier reference from the predicate call

  ## Returns

  The barrier reference if the body contains cut, otherwise `nil`.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> Cut.effective_barrier([{:compound, :data, [{:var, "X"}]}, {:cut}], ref)
      ref

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> Cut.effective_barrier([{:compound, :data, [{:var, "X"}]}], ref)
      nil
  """
  @spec effective_barrier([Term.t()], reference() | nil) :: reference() | nil
  def effective_barrier(body, barrier_ref) when is_list(body) do
    if body_has_cut?(body), do: barrier_ref, else: nil
  end

  @doc """
  Counts the number of choice points that would be pruned.

  Useful for tracing and debugging cut behavior. Counts stack entries
  that would be removed if cut were to fire at this point.

  ## Parameters

  - `stack` - The current resolution stack
  - `barrier_ref` - The barrier reference to prune to

  ## Returns

  `{:ok, count}` with the number of entries that would be pruned.

  ## Examples

      iex> alias PrismaticLogicProlog.Cut
      iex> ref = make_ref()
      iex> stack = [
      ...>   {[{:atom, :a}], %{}, 1, nil},
      ...>   {[{:atom, :b}], %{}, 1, nil},
      ...>   {:cut_barrier, ref},
      ...>   {[{:atom, :c}], %{}, 0, nil}
      ...> ]
      iex> {:ok, count} = Cut.count_prunable(stack, ref)
      iex> count
      2
  """
  @spec count_prunable([stack_entry()], reference() | nil) :: {:ok, non_neg_integer()}
  def count_prunable(stack, nil) do
    count =
      Enum.take_while(stack, fn
        {:cut_barrier, _} -> false
        _ -> true
      end)
      |> length()

    {:ok, count}
  end

  def count_prunable(stack, barrier_ref) when is_reference(barrier_ref) do
    count =
      Enum.take_while(stack, fn
        {:cut_barrier, ref} -> ref != barrier_ref
        _ -> true
      end)
      |> Enum.reject(&is_barrier?/1)
      |> length()

    {:ok, count}
  end

  # Private helpers

  # Prune to the nearest cut barrier (for nil barrier case / top-level cut)
  @spec prune_to_nearest_barrier([stack_entry()]) :: [stack_entry()]
  defp prune_to_nearest_barrier(stack) do
    stack
    |> Enum.drop_while(fn
      {:cut_barrier, _} -> false
      _ -> true
    end)
    |> case do
      [{:cut_barrier, _} | rest] -> rest
      other -> other
    end
  end

  # Prune to a specific barrier identified by reference
  @spec prune_to_specific_barrier([stack_entry()], reference()) :: [stack_entry()]
  defp prune_to_specific_barrier(stack, barrier_ref) do
    stack
    |> Enum.drop_while(fn
      {:cut_barrier, ref} -> ref != barrier_ref
      _ -> true
    end)
    |> case do
      [{:cut_barrier, ^barrier_ref} | rest] -> rest
      other -> other
    end
  end
end
