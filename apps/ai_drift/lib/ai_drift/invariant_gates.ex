defmodule AiDrift.InvariantGates do
  @moduledoc """
  Post-condition validation gates for drift detection decisions.

  These gates enforce invariants that would have caught the "always-true"
  bug (100% FPR on 1,011 NO_DRIFT cases). They are run after every
  pipeline execution and must all pass for a Decision to be valid.

  ## Gates

  1. **Decision Consistency** — `detected == (probability >= threshold)`, verified not assumed
  2. **Probability Bounds** — `probability` in [0, 1]
  3. **Threshold Bounds** — `threshold` in (0, 1)
  4. **Always-True Guard** — batch guard: if N >= 50 and all detected, FAIL
  5. **Evidence Consistency** — ensemble scores must have numeric magnitudes
  6. **Type Correctness** — all fields are correct types
  """

  alias AiDrift.Decision

  @type gate_result :: :pass | {:fail, String.t()}

  @doc """
  Run all invariant gates on a single Decision.

  Returns `{:ok, :all_passed}` or `{:error, [failure_reasons]}`.
  """
  @spec check(Decision.t()) :: {:ok, :all_passed} | {:error, [String.t()]}
  def check(%Decision{} = decision) do
    results = [
      decision_consistency(decision),
      probability_bounds(decision),
      threshold_bounds(decision),
      type_correctness(decision),
      evidence_consistency(decision)
    ]

    failures =
      results
      |> Enum.filter(&match?({:fail, _}, &1))
      |> Enum.map(fn {:fail, reason} -> reason end)

    if failures == [] do
      {:ok, :all_passed}
    else
      {:error, failures}
    end
  end

  @doc """
  Run the always-true batch guard on a list of Decisions.

  If `length(decisions) >= min_batch_size` and ALL are detected,
  this gate fails — it's statistically implausible and indicates
  a calibration or threshold bug.

  ## Parameters

  - `decisions` — List of `%Decision{}`
  - `min_batch_size` — Minimum batch size to trigger the guard (default: 50)

  ## Returns

  `:pass` or `{:fail, reason}`.
  """
  @spec always_true_guard([Decision.t()], pos_integer()) :: gate_result()
  def always_true_guard(decisions, min_batch_size \\ 50)
      when is_list(decisions) and is_integer(min_batch_size) do
    n = length(decisions)

    if n >= min_batch_size do
      all_detected = Enum.all?(decisions, & &1.detected)

      if all_detected do
        {:fail,
         "always-true guard: all #{n} decisions detected drift (batch size >= #{min_batch_size}). " <>
           "This indicates a calibration or threshold bug."}
      else
        :pass
      end
    else
      :pass
    end
  end

  @doc """
  Run the always-false batch guard on a list of Decisions.

  If `length(decisions) >= min_batch_size` and NONE are detected,
  this gate fails — may indicate a dead detector.
  """
  @spec always_false_guard([Decision.t()], pos_integer()) :: gate_result()
  def always_false_guard(decisions, min_batch_size \\ 50)
      when is_list(decisions) and is_integer(min_batch_size) do
    n = length(decisions)

    if n >= min_batch_size do
      none_detected = Enum.all?(decisions, &(not &1.detected))

      if none_detected do
        {:fail,
         "always-false guard: none of #{n} decisions detected drift (batch size >= #{min_batch_size}). " <>
           "This may indicate a dead detector."}
      else
        :pass
      end
    else
      :pass
    end
  end

  @spec decision_consistency(Decision.t()) :: gate_result()
  defp decision_consistency(%Decision{detected: detected, probability: prob, threshold: thresh}) do
    expected = prob >= thresh

    if detected == expected do
      :pass
    else
      {:fail,
       "decision consistency: detected=#{detected} but probability=#{prob} threshold=#{thresh} " <>
         "implies detected should be #{expected}"}
    end
  end

  @spec probability_bounds(Decision.t()) :: gate_result()
  defp probability_bounds(%Decision{probability: prob}) do
    if is_number(prob) and prob >= 0.0 and prob <= 1.0 do
      :pass
    else
      {:fail, "probability bounds: #{inspect(prob)} not in [0, 1]"}
    end
  end

  @spec threshold_bounds(Decision.t()) :: gate_result()
  defp threshold_bounds(%Decision{threshold: thresh}) do
    if is_number(thresh) and thresh > 0.0 and thresh < 1.0 do
      :pass
    else
      {:fail, "threshold bounds: #{inspect(thresh)} not in (0, 1)"}
    end
  end

  @spec type_correctness(Decision.t()) :: gate_result()
  defp type_correctness(%Decision{} = d) do
    checks = [
      is_boolean(d.detected),
      is_number(d.probability),
      is_number(d.threshold),
      is_binary(d.policy_version)
    ]

    if Enum.all?(checks) do
      :pass
    else
      {:fail, "type correctness: one or more fields have wrong type"}
    end
  end

  @spec evidence_consistency(Decision.t()) :: gate_result()
  defp evidence_consistency(%Decision{ensemble: nil}), do: :pass

  defp evidence_consistency(%Decision{ensemble: ensemble}) do
    scores = Map.get(ensemble, :scores, [])

    cond do
      not is_map(ensemble) ->
        {:fail, "evidence consistency: ensemble must be a map"}

      not is_list(scores) ->
        {:fail, "evidence consistency: ensemble must contain a scores list"}

      scores != [] and not Enum.all?(scores, &(is_map(&1) and is_number(Map.get(&1, :magnitude)))) ->
        {:fail, "evidence consistency: each score must have a numeric magnitude"}

      true ->
        :pass
    end
  end
end
