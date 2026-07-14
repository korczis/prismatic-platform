defmodule Prismatic.PromptLibrary.Evaluation.Comparison do
  @moduledoc """
  Compares two already-computed evaluation `Summary` structs (Phase 8, §13.3).

  This is the "version comparison" capability in its pure, persistence-free form:
  given a `baseline` run and a `candidate` run (each a
  `Prismatic.PromptLibrary.Evaluation.Run.Summary`), it reports whether the
  candidate regressed on correctness or latency and enumerates the individual
  cases whose pass/fail/error outcome changed between the two runs.

  ## Latency-regression threshold

  A candidate is flagged as `latency_regressed?` only when its p50 latency is
  *meaningfully* worse than the baseline's — specifically at least
  `#{inspect(1.2)}×` (see `@latency_regression_threshold`) the baseline p50. A
  20% slowdown is the smallest change we treat as a real regression rather than
  measurement noise on a small sample. When either run has no p50 latency (e.g.
  every case errored), latency regression cannot be assessed and is reported as
  `false`.
  """

  alias Prismatic.PromptLibrary.Evaluation.Run.Summary

  # Candidate p50 latency must be >= this multiple of baseline p50 to count as a
  # regression. 1.2 == "20% slower or worse".
  @latency_regression_threshold 1.2

  @type per_case_delta :: %{
          case_id: String.t(),
          baseline_outcome: atom() | nil,
          candidate_outcome: atom() | nil
        }

  @type comparison :: %{
          pass_rate_delta: float(),
          regressed?: boolean(),
          latency_delta_p50_ms: number(),
          latency_regressed?: boolean(),
          per_case_deltas: [per_case_delta()]
        }

  @doc """
  Compares a `candidate` summary against a `baseline` summary.

  Returns a map with:

  - `:pass_rate_delta` — `candidate.pass_rate - baseline.pass_rate`
  - `:regressed?` — `candidate.pass_rate < baseline.pass_rate`
  - `:latency_delta_p50_ms` — `candidate.p50 - baseline.p50` (`0` if either is nil)
  - `:latency_regressed?` — candidate p50 is at least
    `@latency_regression_threshold`× the baseline p50
  - `:per_case_deltas` — one entry per `case_id` whose outcome changed, each with
    `:baseline_outcome` / `:candidate_outcome` (`nil` when the case is absent
    from that run)
  """
  @spec compare(Summary.t(), Summary.t()) :: comparison()
  def compare(%Summary{} = baseline, %Summary{} = candidate) do
    %{
      pass_rate_delta: candidate.pass_rate - baseline.pass_rate,
      regressed?: candidate.pass_rate < baseline.pass_rate,
      latency_delta_p50_ms: latency_delta(baseline.latency_p50_ms, candidate.latency_p50_ms),
      latency_regressed?: latency_regressed?(baseline.latency_p50_ms, candidate.latency_p50_ms),
      per_case_deltas: per_case_deltas(baseline, candidate)
    }
  end

  # --- latency ---

  defp latency_delta(baseline_p50, candidate_p50)
       when is_number(baseline_p50) and is_number(candidate_p50) do
    candidate_p50 - baseline_p50
  end

  defp latency_delta(_baseline_p50, _candidate_p50), do: 0

  defp latency_regressed?(baseline_p50, candidate_p50)
       when is_number(baseline_p50) and is_number(candidate_p50) and baseline_p50 > 0 do
    candidate_p50 / baseline_p50 >= @latency_regression_threshold
  end

  defp latency_regressed?(_baseline_p50, _candidate_p50), do: false

  # --- per-case outcome deltas ---

  defp per_case_deltas(baseline, candidate) do
    baseline_outcomes = outcome_index(baseline)
    candidate_outcomes = outcome_index(candidate)

    baseline_outcomes
    |> Map.keys()
    |> Kernel.++(Map.keys(candidate_outcomes))
    |> Enum.uniq()
    |> Enum.reduce([], fn case_id, acc ->
      baseline_outcome = Map.get(baseline_outcomes, case_id)
      candidate_outcome = Map.get(candidate_outcomes, case_id)

      if baseline_outcome == candidate_outcome do
        acc
      else
        [
          %{
            case_id: case_id,
            baseline_outcome: baseline_outcome,
            candidate_outcome: candidate_outcome
          }
          | acc
        ]
      end
    end)
    |> Enum.sort_by(& &1.case_id)
  end

  defp outcome_index(%Summary{case_results: case_results}) do
    Map.new(case_results, fn result -> {result.case_id, result.outcome} end)
  end
end
