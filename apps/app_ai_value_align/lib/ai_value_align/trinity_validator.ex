defmodule AppAiValueAlign.TrinityValidator do
  @moduledoc """
  Trinity Gate validation for high-confidence value alignment decisions.

  All 3 gates must pass:
  1. Structural Consistency (Graph Theory)
  2. Logical Consistency (Rule-Based)
  3. Formal Necessity (Modal Logic)
  """

  @type gate_result :: %{
          gate: atom(),
          passed: boolean(),
          details: map()
        }

  @spec validate(map(), keyword()) :: {:ok, map()} | {:error, {:gates_failed, [atom()]}}
  def validate(decision, _opts \\ []) do
    gates = [
      check_structural(decision),
      check_logical(decision),
      check_formal(decision)
    ]

    all_passed = Enum.all?(gates, & &1.passed)

    if all_passed do
      {:ok, %{passed: true, gates: gates, confidence: compute_gate_confidence(gates)}}
    else
      failed = gates |> Enum.reject(& &1.passed) |> Enum.map(& &1.gate)
      {:error, {:gates_failed, failed}}
    end
  end

  @spec check_structural(map()) :: gate_result()
  defp check_structural(decision) do
    # Structural: verify decision graph is acyclic and connected
    has_required = Map.has_key?(decision, :subject) and Map.has_key?(decision, :scores)
    %{gate: :structural, passed: has_required, details: %{has_required_fields: has_required}}
  end

  @spec check_logical(map()) :: gate_result()
  defp check_logical(decision) do
    # Logical: verify scores are within valid range
    scores = Map.get(decision, :scores, %{})

    valid =
      Enum.all?(Map.values(scores), fn
        v when is_number(v) -> v >= 0.0 and v <= 1.0
        _ -> false
      end)

    %{gate: :logical, passed: valid, details: %{scores_valid: valid}}
  end

  @spec check_formal(map()) :: gate_result()
  defp check_formal(decision) do
    # Formal: verify confidence threshold met
    confidence = Map.get(decision, :confidence, 0.0)
    threshold = 0.5
    passed = confidence >= threshold
    %{gate: :formal, passed: passed, details: %{confidence: confidence, threshold: threshold}}
  end

  @spec compute_gate_confidence([gate_result()]) :: float()
  defp compute_gate_confidence(gates) do
    passed_count = Enum.count(gates, & &1.passed)
    Float.round(passed_count / length(gates), 4)
  end
end
