defmodule PrismaticIntelligence.Decision.Strategies.MonteCarlo do
  @moduledoc """
  Monte Carlo simulation strategy for decision-making.

  Uses stochastic simulation to estimate hypothesis confidence by
  running multiple scenarios with randomized evidence weights and
  measuring outcome distributions.

  ## Algorithm

  1. For each simulation iteration:
     a. Perturb evidence weights with noise (normal distribution)
     b. Compute hypothesis scores under perturbed conditions
     c. Record which hypothesis wins
  2. The hypothesis that wins most frequently is selected
  3. Confidence = win_frequency of selected / total_iterations
  4. Standard error provides uncertainty bound

  ## Options

  - `:iterations` - Number of simulation iterations (default: 1000)
  - `:noise_std` - Standard deviation of weight perturbation (default: 0.1)
  - `:seed` - Random seed for reproducibility (default: nil = random)

  ## Examples

      iex> alias PrismaticIntelligence.Decision.Strategies.MonteCarlo
      iex> alias PrismaticIntelligence.Types.Hypothesis
      iex> h1 = Hypothesis.new("Option A", confidence: 0.7)
      iex> h2 = Hypothesis.new("Option B", confidence: 0.3)
      iex> {:ok, selected, confidence, _trace} = MonteCarlo.evaluate([h1, h2], [], seed: 42, iterations: 100)
      iex> confidence > 0.0
      true

  """

  @behaviour PrismaticIntelligence.Decision.Strategy

  alias PrismaticIntelligence.Types.Hypothesis

  @default_iterations 1000
  @default_noise_std 0.1

  @impl true
  @spec name() :: :monte_carlo
  def name, do: :monte_carlo

  @impl true
  @spec supports_context?(map()) :: boolean()
  def supports_context?(context) do
    # Monte Carlo is best for decisions with >= 2 hypotheses and evidence
    hypothesis_count = Map.get(context, :hypothesis_count, 2)
    hypothesis_count >= 2
  end

  @impl true
  @spec evaluate([Hypothesis.t()], list(), keyword()) ::
          {:ok, Hypothesis.t(), float(), list()} | {:error, term()}
  def evaluate([], _evidence, _opts), do: {:error, :no_hypotheses}
  def evaluate([single], _evidence, _opts), do: {:ok, single, single.confidence, []}

  def evaluate(hypotheses, evidence, opts) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    noise_std = Keyword.get(opts, :noise_std, @default_noise_std)
    seed = Keyword.get(opts, :seed, :rand.uniform(1_000_000))

    # Set seed for reproducibility
    :rand.seed(:exsss, {seed, seed + 1, seed + 2})

    trace = [%{step: 0, operation: :init_monte_carlo,
               iterations: iterations, noise_std: noise_std, seed: seed,
               timestamp: DateTime.utc_now()}]

    # Run simulations
    win_counts = run_simulations(hypotheses, evidence, iterations, noise_std)

    trace = trace ++ [%{step: 1, operation: :simulation_complete,
                        win_counts: Enum.zip(Enum.map(hypotheses, & &1.label),
                                             Enum.map(hypotheses, fn h ->
                                               Map.get(win_counts, h.id, 0)
                                             end)),
                        timestamp: DateTime.utc_now()}]

    # Select winner
    {winner_id, winner_wins} =
      Enum.max_by(win_counts, fn {_id, count} -> count end, fn -> {nil, 0} end)

    selected = Enum.find(hypotheses, hd(hypotheses), &(&1.id == winner_id))

    # Compute confidence from win frequency
    win_frequency = winner_wins / max(1, iterations)

    # Compute standard error for uncertainty
    std_error = :math.sqrt(win_frequency * (1.0 - win_frequency) / max(1, iterations))

    # Confidence is win_frequency adjusted by uncertainty
    confidence = max(0.05, min(0.95, win_frequency - std_error))

    trace = trace ++ [%{step: 2, operation: :select_winner,
                        selected: selected.label,
                        win_frequency: win_frequency,
                        std_error: std_error,
                        confidence: confidence,
                        timestamp: DateTime.utc_now()}]

    # Compute distribution statistics
    score_distributions = compute_score_distributions(hypotheses, evidence, iterations, noise_std)

    trace = trace ++ [%{step: 3, operation: :score_distributions,
                        distributions: Enum.map(score_distributions, fn {id, stats} ->
                          h = Enum.find(hypotheses, &(&1.id == id))
                          %{label: h && h.label, mean: stats.mean, std: stats.std}
                        end),
                        timestamp: DateTime.utc_now()}]

    updated = Hypothesis.update_confidence(selected, confidence, :monte_carlo_simulation)

    {:ok, updated, confidence, trace}
  end

  @spec run_simulations([Hypothesis.t()], list(), pos_integer(), float()) :: map()
  defp run_simulations(hypotheses, evidence, iterations, noise_std) do
    Enum.reduce(1..iterations, %{}, fn _i, counts ->
      # Perturb each hypothesis's evidence strength
      scores =
        Enum.map(hypotheses, fn hypothesis ->
          base_strength = Hypothesis.evidence_strength(hypothesis)

          # Add noise from evidence perturbation
          evidence_noise = compute_evidence_noise(hypothesis, evidence, noise_std)

          # Perturbed score
          perturbed = base_strength + evidence_noise
          clamped = max(0.0, min(1.0, perturbed))

          # Factor in prior confidence with noise
          prior_noise = :rand.normal() * noise_std * 0.5
          prior = max(0.0, min(1.0, hypothesis.confidence + prior_noise))

          # Combined score
          {hypothesis.id, prior * 0.4 + clamped * 0.6}
        end)

      # Find winner of this iteration
      {winner_id, _score} = Enum.max_by(scores, fn {_id, score} -> score end)

      Map.update(counts, winner_id, 1, &(&1 + 1))
    end)
  end

  @spec compute_evidence_noise(Hypothesis.t(), list(), float()) :: float()
  defp compute_evidence_noise(hypothesis, _evidence, noise_std) do
    # Perturb based on evidence count (more evidence = less noise)
    evidence_count =
      length(hypothesis.supporting_evidence) + length(hypothesis.contradicting_evidence)

    damping = 1.0 / max(1.0, :math.sqrt(evidence_count + 1))
    :rand.normal() * noise_std * damping
  end

  @spec compute_score_distributions([Hypothesis.t()], list(), pos_integer(), float()) ::
          [{String.t(), %{mean: float(), std: float()}}]
  defp compute_score_distributions(hypotheses, evidence, iterations, noise_std) do
    # Collect scores for each hypothesis across iterations
    all_scores =
      Enum.reduce(1..min(iterations, 200), %{}, fn _i, acc ->
        Enum.reduce(hypotheses, acc, fn hypothesis, inner_acc ->
          base = Hypothesis.evidence_strength(hypothesis)
          noise = compute_evidence_noise(hypothesis, evidence, noise_std)
          score = max(0.0, min(1.0, base + noise))

          Map.update(inner_acc, hypothesis.id, [score], &[score | &1])
        end)
      end)

    Enum.map(all_scores, fn {id, scores} ->
      n = length(scores)
      mean = Enum.sum(scores) / max(1, n)

      variance =
        if n > 1 do
          Enum.reduce(scores, 0.0, fn s, acc -> acc + (s - mean) * (s - mean) end) / (n - 1)
        else
          0.0
        end

      {id, %{mean: mean, std: :math.sqrt(variance)}}
    end)
  end
end
