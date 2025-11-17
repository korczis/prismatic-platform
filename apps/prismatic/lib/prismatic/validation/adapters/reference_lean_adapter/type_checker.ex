defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapter.TypeChecker do
  @moduledoc """
  Type checker for simplified Lean4 theorems.

  Performs basic type checking on theorem declarations.
  """

  @type type_expr :: atom() | {atom(), type_expr(), type_expr()}
  @type theorem :: {name :: atom(), args :: [{atom(), type_expr()}], type :: type_expr()}
  @type check_result :: %{valid: boolean(), errors: [String.t()]}

  @doc """
  Check if a theorem is well-typed.

  ## Examples

      iex> check_theorem({:test, [{:x, :Nat}], {:eq, :x, :x}})
      %{valid: true, errors: []}

      iex> check_theorem({:bad, [{:x, :Nat}], {:eq, :x, :y}})
      %{valid: false, errors: ["Unbound variable: y"]}
  """
  @spec check_theorem(theorem()) :: check_result()
  def check_theorem({_name, args, type_expr}) do
    # Build type environment from arguments
    env = Enum.into(args, %{})

    # Check the type expression
    errors = check_type_expr(type_expr, env)

    %{
      valid: Enum.empty?(errors),
      errors: errors
    }
  end

  ## Private Helpers

  @spec check_type_expr(type_expr(), map()) :: [String.t()]
  defp check_type_expr({:eq, left, right}, env) do
    # Check both sides of equality
    left_errors = check_expr(left, env)
    right_errors = check_expr(right, env)

    left_errors ++ right_errors
  end

  defp check_type_expr({:arrow, left, right}, env) do
    # Check both sides of arrow type
    left_errors = check_type_expr(left, env)
    right_errors = check_type_expr(right, env)

    left_errors ++ right_errors
  end

  defp check_type_expr(simple_type, _env) when is_atom(simple_type) do
    # Simple types are always valid
    []
  end

  defp check_type_expr(unknown, _env) do
    ["Unknown type expression: #{inspect(unknown)}"]
  end

  @spec check_expr(term(), map()) :: [String.t()]
  defp check_expr({op, left, right}, env) when op in [:add, :mul] do
    # Check binary operations
    left_errors = check_expr(left, env)
    right_errors = check_expr(right, env)

    left_errors ++ right_errors
  end

  defp check_expr(var, env) when is_atom(var) do
    # Check if variable is bound
    if Map.has_key?(env, var) do
      []
    else
      ["Unbound variable: #{var}"]
    end
  end

  defp check_expr(unknown, _env) do
    ["Unknown expression: #{inspect(unknown)}"]
  end
end
