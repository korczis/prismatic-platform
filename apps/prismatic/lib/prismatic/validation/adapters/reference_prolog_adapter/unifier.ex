defmodule Prismatic.Validation.Adapters.ReferencePrologAdapter.Unifier do
  @moduledoc """
  Unification algorithm for Prolog-style pattern matching.

  Implements basic unification with variable binding.
  """

  @type prolog_term :: atom() | number() | String.t()
  @type fact :: {atom(), [prolog_term()]}
  @type substitution :: %{atom() => prolog_term()}

  @doc """
  Unify two facts, returning substitution if successful.

  ## Examples

      iex> unify({:company, [:X, :active]}, {:company, [:navigara, :active]})
      {:ok, %{X: :navigara}}

      iex> unify({:company, [:X, :Y]}, {:company, [:navigara, :active]})
      {:ok, %{X: :navigara, Y: :active}}

      iex> unify({:company, [:X, :active]}, {:company, [:navigara, :inactive]})
      {:error, :unification_failed}
  """
  @spec unify(fact(), fact()) :: {:ok, substitution()} | {:error, :unification_failed}
  def unify({pred1, args1}, {pred2, args2}) do
    if pred1 == pred2 and Enum.count(args1) == Enum.count(args2) do
      case unify_args(args1, args2, %{}) do
        {:ok, subst} -> {:ok, subst}
        :error -> {:error, :unification_failed}
      end
    else
      {:error, :unification_failed}
    end
  end

  @doc """
  Apply substitution to a fact, replacing variables with their bindings.

  ## Examples

      iex> apply_substitution({:company, [:X, :active]}, %{X: :navigara})
      {:company, [:navigara, :active]}
  """
  @spec apply_substitution(fact(), substitution()) :: fact()
  def apply_substitution({predicate, args}, substitution) do
    new_args =
      Enum.map(args, fn arg ->
        if is_variable?(arg) do
          Map.get(substitution, arg, arg)
        else
          arg
        end
      end)

    {predicate, new_args}
  end

  ## Private Helpers

  defp unify_args([], [], subst), do: {:ok, subst}

  defp unify_args([arg1 | rest1], [arg2 | rest2], subst) do
    case unify_terms(arg1, arg2, subst) do
      {:ok, new_subst} -> unify_args(rest1, rest2, new_subst)
      :error -> :error
    end
  end

  defp unify_terms(term1, term2, subst) do
    cond do
      # Both are the same constant
      term1 == term2 ->
        {:ok, subst}

      # term1 is a variable
      is_variable?(term1) ->
        case Map.get(subst, term1) do
          nil ->
            # Bind variable to term2
            {:ok, Map.put(subst, term1, term2)}

          bound_value ->
            # Variable already bound, check consistency
            if bound_value == term2 do
              {:ok, subst}
            else
              :error
            end
        end

      # term2 is a variable
      is_variable?(term2) ->
        case Map.get(subst, term2) do
          nil ->
            {:ok, Map.put(subst, term2, term1)}

          bound_value ->
            if bound_value == term1 do
              {:ok, subst}
            else
              :error
            end
        end

      # Neither is variable and they don't match
      true ->
        :error
    end
  end

  defp is_variable?(term) when is_atom(term) do
    # Variable if starts with uppercase or underscore
    term_str = Atom.to_string(term)
    Regex.match?(~r/^[A-Z_]/, term_str)
  end

  defp is_variable?(_), do: false
end
