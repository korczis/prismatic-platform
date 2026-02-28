defmodule AppAiSafety.TrinityValidator do
  @moduledoc """
  Trinity Gate validation for high-confidence safety decisions.

  All 3 gates must pass for a safety decision to be considered valid:
  1. Structural Consistency (Graph Theory) - required fields present
  2. Logical Consistency (Rule-Based) - values within valid ranges
  3. Formal Necessity (Modal Logic) - confidence threshold met
  """

  @type gate_result :: %{
          gate: atom(),
          passed: boolean(),
          details: map()
        }

  @doc """
  Validates a safety decision through all three Trinity Gates.

  Returns `{:ok, result}` if all gates pass, or
  `{:error, {:gates_failed, failed_gates}}` with a list of failed gate names.
  """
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
    has_required =
      Map.has_key?(decision, :subject) and
        (Map.has_key?(decision, :constraints) or Map.has_key?(decision, :violations))

    %{gate: :structural, passed: has_required, details: %{has_required_fields: has_required}}
  end

  @spec check_logical(map()) :: gate_result()
  defp check_logical(decision) do
    violations = Map.get(decision, :violations, [])

    valid =
      Enum.all?(violations, fn v ->
        severity = Map.get(v, :severity, nil)
        severity in [:critical, :high, :medium, :low]
      end)

    %{gate: :logical, passed: valid, details: %{violations_valid: valid}}
  end

  @spec check_formal(map()) :: gate_result()
  defp check_formal(decision) do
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
