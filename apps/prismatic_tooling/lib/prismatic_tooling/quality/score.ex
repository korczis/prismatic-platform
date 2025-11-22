defmodule PrismaticTooling.Quality.Score do
  @moduledoc """
  Quality score calculation and assessment.

  This module implements the scoring algorithm used to calculate the overall
  platform quality score from individual gate results.
  """

  @doc """
  Calculates quality score from gate results.

  Uses a weighted penalty system where different violation types have
  different impacts on the overall score.

  ## Penalty Weights

  - **Critical violations** (Memory safety, Compilation): -20 points each
  - **High violations** (Code quality, Timing patterns): -10 points each
  - **Medium violations** (TODO management, Formatting): -5 points each
  - **Low violations** (Other issues): -2 points each
  - **Warnings**: -2 points each

  ## Examples

      iex> results = %{
      ...>   memory_safety: %{status: :ok, violation_count: 0},
      ...>   compilation_dev: %{status: :ok, violation_count: 0},
      ...>   code_quality: %{status: :error, violation_count: 3}
      ...> }
      iex> PrismaticTooling.Quality.Score.calculate_quality_score(results)
      70

  ## Returns

  - Integer score from 0 to 100
  """
  @spec calculate_quality_score(map()) :: non_neg_integer()
  def calculate_quality_score(results) when is_map(results) do
    deductions =
      Enum.reduce(results, 0, fn
        # Skip metadata
        {:_metadata, _}, acc ->
          acc

        {gate, result}, acc ->
          acc + calculate_gate_penalty(gate, result)
      end)

    max(0, 100 - deductions)
  end

  @doc """
  Calculates penalty points for a specific gate result.

  ## Parameters

  - `gate` - Gate name (atom)
  - `result` - Gate result map

  ## Returns

  - Integer penalty points
  """
  @spec calculate_gate_penalty(atom(), map()) :: non_neg_integer()
  def calculate_gate_penalty(gate, result) when is_atom(gate) and is_map(result) do
    case {gate, Map.get(result, :status)} do
      # Critical violations (block deployment)
      {:memory_safety, :error} -> 20
      {:compilation_dev, :error} -> 20
      {:compilation_test, :error} -> 20
      {:compilation_prod, :error} -> 20
      {:tests, :error} -> 15

      # High priority violations
      {:code_quality, :error} -> calculate_violation_penalty(result, 3)
      {:timing_patterns, :error} -> calculate_violation_penalty(result, 3)

      # Medium priority violations
      {:todo_management, :error} -> calculate_violation_penalty(result, 2)
      {:formatting, :error} -> calculate_violation_penalty(result, 2)

      # Warnings
      {_, :warning} -> 2

      # No penalty for passing gates
      {_, :ok} -> 0

      # Unknown status
      _ -> 1
    end
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp calculate_violation_penalty(result, base_penalty) do
    violation_count = Map.get(result, :violation_count, 0)

    # Cap penalty to prevent extreme scores for many small violations
    min(base_penalty * violation_count, 25)
  end
end
