defmodule PrismaticDd.Decision.Simulation do
  @moduledoc """
  Monte Carlo simulation integration for decision confidence bounds.

  Uses PrismaticMonteCarlo to run scenario analysis on decision scores,
  producing distribution statistics that quantify how sensitive the
  decision verdict is to evidence variations.

  ## What This Does

  1. Defines a simulation function that perturbs evidence reliability/direction
  2. Runs N iterations through the ScoringEngine with perturbed evidence
  3. Produces a SimulationSummary with score distribution, confidence bounds,
     and verdict stability metrics

  ## When To Use

  - High-stakes decisions where the verdict is close to a threshold
  - Cases with high contradiction density
  - Cases where evidence reliability is uncertain
  """

  alias PrismaticDd.Decision.ScoringEngine

  require Logger

  @type simulation_summary :: %{
          enabled: boolean(),
          scenarios_run: non_neg_integer(),
          mean_score: float(),
          std_dev: float(),
          percentile_5: float(),
          percentile_95: float(),
          worst_case: float(),
          best_case: float(),
          verdict_stability: float(),
          verdict_distribution: %{String.t() => non_neg_integer()},
          notes: String.t() | nil
        }

  @default_iterations 500

  @doc """
  Runs Monte Carlo simulation on evidence to produce score distribution.

  Perturbs evidence reliability and direction with bounded noise,
  re-scores each iteration, and computes distribution statistics.

  ## Options

  - `:iterations` - Number of MC iterations (default: #{@default_iterations})
  - `:seed` - Random seed for reproducibility
  - `:perturbation_scale` - How much to perturb reliability (default: 0.15)

  ## Examples

      iex> summary = Simulation.run(evidence_items, 45.0)
      iex> summary.enabled
      true
      iex> summary.scenarios_run
      500

  """
  @spec run([map()], float(), keyword()) :: simulation_summary()
  def run(evidence_items, base_score, opts \\ [])

  def run([], base_score, _opts) do
    %{
      enabled: false,
      scenarios_run: 0,
      mean_score: base_score,
      std_dev: 0.0,
      percentile_5: base_score,
      percentile_95: base_score,
      worst_case: base_score,
      best_case: base_score,
      verdict_stability: 1.0,
      verdict_distribution: %{},
      notes: "No evidence to simulate"
    }
  end

  def run(evidence_items, base_score, opts) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    seed = Keyword.get(opts, :seed)
    scale = Keyword.get(opts, :perturbation_scale, 0.15)

    if seed, do: :rand.seed(:exsplus, {seed, seed * 2, seed * 3})

    start = System.monotonic_time(:microsecond)

    samples =
      try do
        run_with_monte_carlo(evidence_items, iterations, scale, opts)
      rescue
        e in [UndefinedFunctionError, FunctionClauseError, ArgumentError] ->
          Logger.debug("[Simulation] MC unavailable (#{inspect(e.__struct__)}), using builtin")
          run_builtin(evidence_items, iterations, scale)
      end

    duration_us = System.monotonic_time(:microsecond) - start

    build_summary(samples, base_score, iterations, duration_us)
  end

  # Try to use PrismaticMonteCarlo if available (optional dependency)
  defp run_with_monte_carlo(evidence_items, iterations, scale, opts) do
    mc_module = PrismaticMonteCarlo

    unless Code.ensure_loaded?(mc_module) do
      raise UndefinedFunctionError,
        message: "PrismaticMonteCarlo is not available",
        module: mc_module,
        function: :simulate,
        arity: 3
    end

    simulation_fn = fn _iter, _params ->
      perturbed = perturb_evidence(evidence_items, scale)
      scorecard = ScoringEngine.compute(perturbed)
      Map.get(scorecard, :overall_score, 50.0) |> to_float()
    end

    seed = Keyword.get(opts, :seed)
    mc_opts = [iterations: iterations, collect_samples: true]
    mc_opts = if seed, do: Keyword.put(mc_opts, :seed, seed), else: mc_opts

    case apply(mc_module, :simulate, [simulation_fn, %{}, mc_opts]) do
      {:ok, result} ->
        result.samples

      {:error, _reason} ->
        run_builtin(evidence_items, iterations, scale)
    end
  end

  # Builtin fallback: direct iteration without PrismaticMonteCarlo
  defp run_builtin(evidence_items, iterations, scale) do
    Enum.map(1..iterations, fn _i ->
      perturbed = perturb_evidence(evidence_items, scale)
      scorecard = ScoringEngine.compute(perturbed)
      # ScoringEngine may return integer scores - ensure float for statistics
      Map.get(scorecard, :overall_score, 50.0) |> to_float()
    end)
  end

  defp to_float(x) when is_float(x), do: x
  defp to_float(x) when is_integer(x), do: x * 1.0
  defp to_float(_), do: 50.0

  defp build_summary(samples, base_score, iterations, duration_us) do
    base_score = to_float(base_score)
    sorted = Enum.sort(samples)
    count = length(sorted)

    if count == 0 do
      %{
        enabled: true,
        scenarios_run: iterations,
        mean_score: base_score,
        std_dev: 0.0,
        percentile_5: base_score,
        percentile_95: base_score,
        worst_case: base_score,
        best_case: base_score,
        verdict_stability: 1.0,
        verdict_distribution: %{},
        notes: "No samples produced"
      }
    else
      mean = Enum.sum(sorted) / count
      variance = Enum.reduce(sorted, 0.0, fn s, acc -> acc + (s - mean) ** 2 end) / count
      std_dev = :math.sqrt(variance)

      p5_idx = max(round(count * 0.05) - 1, 0)
      p95_idx = min(round(count * 0.95) - 1, count - 1)

      p5 = Enum.at(sorted, p5_idx, base_score)
      p95 = Enum.at(sorted, p95_idx, base_score)

      worst = List.last(sorted) || base_score
      best = List.first(sorted) || base_score

      # Verdict stability: what fraction of scenarios produce the same verdict as base
      base_verdict = score_to_verdict(base_score)

      verdict_dist =
        samples
        |> Enum.map(&score_to_verdict/1)
        |> Enum.frequencies()

      same_verdict_count = Map.get(verdict_dist, base_verdict, 0)
      stability = if count > 0, do: same_verdict_count / count, else: 1.0

      :telemetry.execute(
        [:prismatic, :dd, :decision, :simulation, :completed],
        %{duration_us: duration_us, iterations: iterations, std_dev: std_dev},
        %{verdict_stability: stability}
      )

      %{
        enabled: true,
        scenarios_run: iterations,
        mean_score: Float.round(mean, 2),
        std_dev: Float.round(std_dev, 2),
        percentile_5: Float.round(p5, 2),
        percentile_95: Float.round(p95, 2),
        worst_case: Float.round(worst, 2),
        best_case: Float.round(best, 2),
        verdict_stability: Float.round(stability, 4),
        verdict_distribution: verdict_dist,
        notes: nil
      }
    end
  end

  # Perturb evidence by adding bounded noise to reliability and occasionally flipping direction
  defp perturb_evidence(items, scale) do
    Enum.map(items, fn item ->
      reliability = Map.get(item, :reliability, 0.5)
      # Add Gaussian-like noise (Box-Muller approximation using uniform)
      noise = (:rand.uniform() + :rand.uniform() + :rand.uniform() - 1.5) * scale
      new_reliability = (reliability + noise) |> max(0.1) |> min(1.0)

      # Small chance (5%) of direction flip for low-reliability evidence
      item =
        if reliability < 0.5 and :rand.uniform() < 0.05 do
          flip_direction(item)
        else
          item
        end

      Map.put(item, :reliability, Float.round(new_reliability, 3))
    end)
  end

  defp flip_direction(item) do
    case Map.get(item, :direction) do
      "positive" -> Map.put(item, :direction, "negative")
      "negative" -> Map.put(item, :direction, "positive")
      other -> Map.put(item, :direction, other)
    end
  end

  defp score_to_verdict(score) do
    cond do
      score <= 35 -> "approve"
      score <= 55 -> "risk"
      score <= 70 -> "monitor"
      true -> "reject"
    end
  end
end
