defmodule PrismaticLogicProlog.Unification do
  @moduledoc """
  Unification algorithm with occurs check.

  Implements Robinson's unification algorithm for pattern matching
  in Prolog terms. Supports all term types and includes occurs check
  to prevent infinite structures.

  ## Examples

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.unify({:var, "X"}, {:atom, :tom})
      {:ok, %{"X" => {:atom, :tom}}}

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.unify({:atom, :tom}, {:atom, :tom})
      {:ok, %{}}

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.unify({:atom, :tom}, {:atom, :bob})
      {:error, :no_unification}

      iex> alias PrismaticLogicProlog.Unification
      iex> term1 = {:compound, :parent, [{:var, "X"}, {:var, "Y"}]}
      iex> term2 = {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
      iex> Unification.unify(term1, term2)
      {:ok, %{"X" => {:atom, :tom}, "Y" => {:atom, :bob}}}
  """

  alias PrismaticLogicProlog.Term

  @type substitution :: %{String.t() => Term.t()}
  @type unify_result :: {:ok, substitution()} | {:error, :no_unification | :occurs_check}

  @doc """
  Unifies two terms using Robinson's unification algorithm.

  Returns `{:ok, substitution}` if unification succeeds, or
  `{:error, reason}` if it fails.

  ## Examples

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.unify({:var, "X"}, {:atom, :tom})
      {:ok, %{"X" => {:atom, :tom}}}

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.unify({:atom, :tom}, {:atom, :bob})
      {:error, :no_unification}

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.unify({:var, "X"}, {:compound, :f, [{:var, "X"}]})
      {:error, :occurs_check}
  """
  @spec unify(Term.t(), Term.t()) :: unify_result()
  def unify(term1, term2) do
    unify_impl(Term.normalize(term1), Term.normalize(term2), %{})
  end

  @doc """
  Applies a substitution to a term.

  Replaces all variables in the term with their bindings from the substitution.

  ## Examples

      iex> alias PrismaticLogicProlog.Unification
      iex> sub = %{"X" => {:atom, :tom}}
      iex> Unification.apply_substitution(sub, {:var, "X"})
      {:atom, :tom}

      iex> alias PrismaticLogicProlog.Unification
      iex> sub = %{"X" => {:atom, :tom}, "Y" => {:atom, :bob}}
      iex> term = {:compound, :parent, [{:var, "X"}, {:var, "Y"}]}
      iex> Unification.apply_substitution(sub, term)
      {:compound, :parent, [{:atom, :tom}, {:atom, :bob}]}
  """
  @spec apply_substitution(substitution(), Term.t()) :: Term.t()
  def apply_substitution(sub, {:var, name}) do
    case Map.get(sub, name) do
      nil -> {:var, name}
      value -> apply_substitution(sub, value)
    end
  end

  def apply_substitution(sub, {:compound, functor, args}) do
    {:compound, functor, Enum.map(args, &apply_substitution(sub, &1))}
  end

  # Handle all list structures (proper and improper) with manual recursion
  # This avoids Enum.map which can't handle improper lists
  def apply_substitution(sub, [head | tail]) do
    [apply_substitution(sub, head) | apply_substitution(sub, tail)]
  end

  # Handle empty list
  def apply_substitution(_sub, []), do: []

  def apply_substitution(_sub, term), do: term

  @doc """
  Composes two substitutions.

  The result is equivalent to applying sub1 first, then sub2.

  ## Examples

      iex> alias PrismaticLogicProlog.Unification
      iex> sub1 = %{"X" => {:var, "Y"}}
      iex> sub2 = %{"Y" => {:atom, :tom}}
      iex> Unification.compose_substitutions(sub1, sub2)
      %{"X" => {:atom, :tom}, "Y" => {:atom, :tom}}
  """
  @spec compose_substitutions(substitution(), substitution()) :: substitution()
  def compose_substitutions(sub1, sub2) do
    # Apply sub2 to all values in sub1
    updated_sub1 =
      sub1
      |> Enum.map(fn {var, term} -> {var, apply_substitution(sub2, term)} end)
      |> Map.new()

    # Merge with sub2, preferring updated_sub1 values
    Map.merge(sub2, updated_sub1)
  end

  @doc """
  Checks if a variable occurs in a term.

  Used for the occurs check to prevent infinite structures.

  ## Examples

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.occurs?("X", {:var, "X"})
      true

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.occurs?("X", {:atom, :tom})
      false

      iex> alias PrismaticLogicProlog.Unification
      iex> Unification.occurs?("X", {:compound, :f, [{:var, "X"}]})
      true
  """
  @spec occurs?(String.t(), Term.t()) :: boolean()
  def occurs?(var_name, {:var, name}), do: var_name == name
  def occurs?(_var_name, {:atom, _}), do: false
  def occurs?(_var_name, {:number, _}), do: false

  def occurs?(var_name, {:compound, _, args}) do
    Enum.any?(args, &occurs?(var_name, &1))
  end

  # Handle improper lists (cons cells)
  def occurs?(var_name, [head | tail]) when not is_list(tail) do
    occurs?(var_name, head) or occurs?(var_name, tail)
  end

  # Handle proper lists
  def occurs?(var_name, list) when is_list(list) do
    Enum.any?(list, &occurs?(var_name, &1))
  end

  # Private implementation of unification
  defp unify_impl(term, term, sub), do: {:ok, sub}

  defp unify_impl({:var, name}, term, sub) do
    case Map.get(sub, name) do
      nil ->
        if occurs?(name, term) do
          {:error, :occurs_check}
        else
          {:ok, Map.put(sub, name, term)}
        end

      binding ->
        unify_impl(binding, term, sub)
    end
  end

  defp unify_impl(term, {:var, name}, sub) do
    unify_impl({:var, name}, term, sub)
  end

  defp unify_impl({:atom, a1}, {:atom, a2}, sub) when a1 == a2, do: {:ok, sub}
  defp unify_impl({:number, n1}, {:number, n2}, sub) when n1 == n2, do: {:ok, sub}

  defp unify_impl({:compound, f1, args1}, {:compound, f2, args2}, sub)
       when f1 == f2 and length(args1) == length(args2) do
    unify_list(args1, args2, sub)
  end

  # Handle list unification - use structural approach that works for both proper and improper lists
  defp unify_impl([h1 | t1], [h2 | t2], sub) do
    # Unify head first
    case unify_impl(h1, h2, sub) do
      {:ok, new_sub} -> unify_impl(t1, t2, new_sub)
      error -> error
    end
  end

  # Handle empty lists
  defp unify_impl([], [], sub), do: {:ok, sub}

  # Handle list vs non-list mismatch
  defp unify_impl(list, _non_list, _sub) when is_list(list), do: {:error, :no_unification}
  defp unify_impl(_non_list, list, _sub) when is_list(list), do: {:error, :no_unification}

  defp unify_impl(_term1, _term2, _sub), do: {:error, :no_unification}

  # Unify two lists of terms
  defp unify_list([], [], sub), do: {:ok, sub}

  defp unify_list([h1 | t1], [h2 | t2], sub) do
    case unify_impl(h1, h2, sub) do
      {:ok, new_sub} -> unify_list(t1, t2, new_sub)
      error -> error
    end
  end
end
