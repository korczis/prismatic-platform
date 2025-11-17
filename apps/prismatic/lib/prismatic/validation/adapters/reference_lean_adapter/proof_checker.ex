defmodule Prismatic.Validation.Adapters.ReferenceLeanAdapter.ProofChecker do
  @moduledoc """
  Proof checker for simplified Lean4 proofs.

  Validates proof tactics against theorems.
  """

  @type type_expr :: atom() | {atom(), type_expr(), type_expr()}
  @type theorem :: {name :: atom(), args :: [{atom(), type_expr()}], type :: type_expr()}
  @type proof :: {tactic :: atom(), args :: [String.t()]}
  @type check_result :: %{
          valid: boolean(),
          errors: [String.t()],
          axioms_used: [String.t()],
          steps: non_neg_integer()
        }

  @doc """
  Check if a proof is valid for a theorem.

  ## Examples

      iex> check_proof({:test, [{:x, :Nat}], {:eq, :x, :x}}, {:refl, []}, [])
      %{valid: true, errors: [], axioms_used: [], steps: 1}

      iex> check_proof({:add_comm, [{:a, :Nat}, {:b, :Nat}], {:eq, {:add, :a, :b}, {:add, :b, :a}}}, {:simp, ["Nat.add_comm"]}, ["Nat.add_comm"])
      %{valid: true, errors: [], axioms_used: ["Nat.add_comm"], steps: 1}
  """
  @spec check_proof(theorem(), proof(), [String.t()]) :: check_result()
  def check_proof(theorem, proof, axioms) do
    case validate_tactic(theorem, proof, axioms) do
      {:ok, axioms_used} ->
        %{
          valid: true,
          errors: [],
          axioms_used: axioms_used,
          steps: 1
        }

      {:error, reason} ->
        %{
          valid: false,
          errors: [reason],
          axioms_used: [],
          steps: 0
        }
    end
  end

  ## Private Helpers

  @spec validate_tactic(theorem(), proof(), [String.t()]) ::
          {:ok, [String.t()]} | {:error, String.t()}
  defp validate_tactic({_name, _args, type_expr}, {:refl, []}, _axioms) do
    # refl tactic: proves x = x
    case type_expr do
      {:eq, left, right} when left == right ->
        {:ok, []}

      {:eq, _left, _right} ->
        {:error, "refl tactic requires both sides to be identical"}

      _ ->
        {:error, "refl tactic only works for equality"}
    end
  end

  defp validate_tactic({_name, args, _type_expr}, {:intro, []}, _axioms) do
    # intro tactic: introduces variables
    if length(args) > 0 do
      {:ok, []}
    else
      {:error, "intro tactic requires arguments"}
    end
  end

  defp validate_tactic({_name, _args, _type_expr}, {:simp, axiom_names}, available_axioms) do
    # simp tactic: simplification using axioms
    missing_axioms = axiom_names -- available_axioms

    if Enum.empty?(missing_axioms) do
      {:ok, axiom_names}
    else
      {:error, "Missing axioms: #{Enum.join(missing_axioms, ", ")}"}
    end
  end

  defp validate_tactic({_name, _args, _type_expr}, {:apply, [theorem_name]}, _axioms) do
    # apply tactic: apply another theorem
    {:ok, [theorem_name]}
  end

  defp validate_tactic(_theorem, {tactic, _args}, _axioms) do
    {:error, "Unsupported tactic: #{tactic}"}
  end
end
