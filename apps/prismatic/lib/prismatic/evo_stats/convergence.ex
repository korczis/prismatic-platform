defmodule Prismatic.EvoStats.Convergence do
  @moduledoc """
  Statistical convergence detection and adaptive control for evolutionary algorithms.

  Provides sophisticated methods to detect when evolution has converged:
  - Fitness stagnation detection with statistical significance
  - Geweke diagnostic for Monte Carlo chain convergence
  - Gelman-Rubin statistic for multi-chain convergence
  - Effective sample size calculation
  - Early stopping with configurable thresholds

  ## Architecture

  Works with both single-chain and multi-chain evolution:
  - Single-chain: Analyzes fitness history for stagnation
  - Multi-chain: Compares multiple independent evolution runs
  - Statistical tests: Uses rigorous statistical methods for confidence

  ## Usage

      # Single evolution run
      detector = Convergence.new()
      detector = Convergence.add_generation(detector, generation_data)

      case Convergence.check_convergence(detector) do
        {:converged, evidence} -> # Stop evolution
        {:not_converged, _} -> # Continue evolution
      end

      # Multi-chain analysis
      chains = [chain1_history, chain2_history, chain3_history]
      result = Convergence.gelman_rubin_test(chains)
  """

  require Logger

  @type generation_record :: %{
          generation: non_neg_integer(),
          best_fitness: float(),
          avg_fitness: float(),
          diversity: float(),
          evaluation_count: non_neg_integer(),
          timestamp: DateTime.t()
        }

  @type convergence_state :: %{
          fitness_history: [float()],
          diversity_history: [float()],
          generation_records: [generation_record()],
          stagnation_count: non_neg_integer(),
          total_generations: non_neg_integer(),
          last_improvement: non_neg_integer(),
          convergence_detected: boolean(),
          convergence_evidence: map(),
          config: convergence_config()
        }

  @type convergence_config :: %{
          stagnation_threshold: non_neg_integer(),
          improvement_threshold: float(),
          confidence_level: float(),
          min_generations: non_neg_integer(),
          diversity_threshold: float(),
          effective_size_threshold: non_neg_integer()
        }

  @type convergence_result ::
          {:converged, convergence_evidence()}
          | {:not_converged, convergence_state()}

  @type convergence_evidence :: %{
          type: :fitness_stagnation | :diversity_collapse | :statistical_convergence,
          confidence: float(),
          generations_analyzed: non_neg_integer(),
          improvement_rate: float(),
          effective_sample_size: non_neg_integer(),
          diagnostics: map()
        }

  @default_config %{
    stagnation_threshold: 20,
    improvement_threshold: 0.001,
    confidence_level: 0.95,
    min_generations: 10,
    diversity_threshold: 0.01,
    effective_size_threshold: 100
  }

  # =============================================================================
  # Public API
  # =============================================================================

  @doc """
  Creates a new convergence detector.
  """
  @spec new(keyword()) :: convergence_state()
  def new(opts \\ []) do
    config = Map.merge(@default_config, Map.new(opts))

    %{
      fitness_history: [],
      diversity_history: [],
      generation_records: [],
      stagnation_count: 0,
      total_generations: 0,
      last_improvement: 0,
      convergence_detected: false,
      convergence_evidence: %{},
      config: config
    }
  end

  @doc """
  Adds generation data to the convergence detector.
  """
  @spec add_generation(convergence_state(), generation_record()) :: convergence_state()
  def add_generation(state, generation_record) do
    new_fitness = generation_record.best_fitness
    new_diversity = generation_record.diversity

    # Check if this is an improvement
    improvement_detected =
      case List.first(state.fitness_history) do
        # First generation
        nil -> true
        last_fitness -> new_fitness > last_fitness + state.config.improvement_threshold
      end

    stagnation_count =
      if improvement_detected do
        0
      else
        state.stagnation_count + 1
      end

    last_improvement =
      if improvement_detected do
        state.total_generations + 1
      else
        state.last_improvement
      end

    %{
      state
      | fitness_history: [new_fitness | state.fitness_history],
        diversity_history: [new_diversity | state.diversity_history],
        generation_records: [generation_record | state.generation_records],
        stagnation_count: stagnation_count,
        total_generations: state.total_generations + 1,
        last_improvement: last_improvement
    }
  end

  @doc """
  Checks for convergence based on current state.
  """
  @spec check_convergence(convergence_state()) :: convergence_result()
  def check_convergence(state) do
    if state.total_generations < state.config.min_generations do
      {:not_converged, state}
    else
      # Run multiple convergence tests
      tests = [
        fitness_stagnation_test(state),
        diversity_collapse_test(state),
        statistical_significance_test(state),
        effective_sample_size_test(state)
      ]

      # Check if any test indicates convergence
      case Enum.find(tests, fn {result, _} -> result == :converged end) do
        {:converged, evidence} ->
          Logger.info("[EvoStats.Convergence] Convergence detected: #{evidence.type}")
          {:converged, evidence}

        nil ->
          {:not_converged, state}
      end
    end
  end

  @doc """
  Geweke diagnostic test for Monte Carlo chain convergence.

  Tests whether the first and last portions of a chain have the same mean,
  indicating the chain has reached its stationary distribution.
  """
  @spec geweke_test([float()], keyword()) :: %{
          converged: boolean(),
          z_score: float(),
          p_value: float()
        }
  def geweke_test(chain, opts \\ []) do
    first_fraction = Keyword.get(opts, :first_fraction, 0.1)
    last_fraction = Keyword.get(opts, :last_fraction, 0.5)

    n = Enum.count(chain)

    if n < 50 do
      %{converged: false, z_score: 0.0, p_value: 1.0, error: "Insufficient samples"}
    else
      first_n = max(1, trunc(n * first_fraction))
      last_n = max(1, trunc(n * last_fraction))

      first_portion = Enum.take(chain, first_n)
      last_portion = Enum.take(chain, -last_n)

      first_portion_count = Enum.count(first_portion)
      last_portion_count = Enum.count(last_portion)

      mean1 = Enum.sum(first_portion) / first_portion_count
      mean2 = Enum.sum(last_portion) / last_portion_count

      var1 = calculate_spectral_density(first_portion)
      var2 = calculate_spectral_density(last_portion)

      # Geweke z-score
      z_score =
        if var1 + var2 > 0 do
          (mean1 - mean2) / :math.sqrt(var1 / first_portion_count + var2 / last_portion_count)
        else
          0.0
        end

      # Two-sided p-value assuming standard normal
      p_value = 2 * (1 - standard_normal_cdf(abs(z_score)))

      %{
        # 95% confidence
        converged: abs(z_score) < 2.0,
        z_score: z_score,
        p_value: p_value,
        first_mean: mean1,
        last_mean: mean2
      }
    end
  end

  @doc """
  Gelman-Rubin statistic for multi-chain convergence.

  Compares within-chain and between-chain variances to detect convergence
  across multiple independent chains.

  `effective_size` is the crude multi-chain estimate `m * n * var_plus / B`, capped
  at the `m * n` draws actually taken. When the chains agree exactly (between-chain
  variance zero or vanishingly small) the cap applies instead of dividing by `B`.

  Variances below `1.0e-24` times the largest squared draw count as zero: they are
  rounding residues (ten draws of `0.55` leave a within-chain variance near `1e-32`),
  not a measured spread. The returned `:between_chain_var` and `:within_chain_var`
  are the raw values.

  When every chain is constant (within-chain variance zero) the ratio is undefined.
  If the chains also agree (between-chain variance zero) they sit on one value and
  `r_hat` is `1.0`. If they disagree, each chain is stuck on a different value, the
  textbook case of non-convergence, and `r_hat` is `:infinity` with
  `converged: false`.

  With fewer than two chains, or chains shorter than ten draws, nothing is measured:
  the result carries `r_hat: :infinity`, `effective_size: 0` and an `:error` reason.
  """
  @spec gelman_rubin_test([[float()]], keyword()) :: %{
          required(:converged) => boolean(),
          required(:r_hat) => float() | :infinity,
          required(:effective_size) => non_neg_integer(),
          optional(:between_chain_var) => float(),
          optional(:within_chain_var) => float(),
          optional(:error) => String.t()
        }
  def gelman_rubin_test(chains, opts \\ []) do
    threshold = Keyword.get(opts, :threshold, 1.1)

    if Enum.count(chains) < 2 do
      %{converged: false, r_hat: :infinity, effective_size: 0, error: "Need at least 2 chains"}
    else
      # Ensure all chains have same length
      min_length = chains |> Enum.map(&Enum.count/1) |> Enum.min()

      if min_length < 10 do
        %{converged: false, r_hat: :infinity, effective_size: 0, error: "Chains too short"}
      else
        trimmed_chains = Enum.map(chains, fn chain -> Enum.take(chain, min_length) end)

        # Calculate chain means and overall mean
        chain_means =
          Enum.map(trimmed_chains, fn chain ->
            Enum.sum(chain) / Enum.count(chain)
          end)

        chain_means_count = Enum.count(chain_means)
        overall_mean = Enum.sum(chain_means) / chain_means_count

        # Between-chain variance (B)
        m = Enum.count(chains)
        n = min_length

        b =
          n *
            Enum.sum(
              Enum.map(chain_means, fn mean ->
                (mean - overall_mean) * (mean - overall_mean)
              end)
            ) / (m - 1)

        # Within-chain variance (W)
        w =
          Enum.zip(trimmed_chains, chain_means)
          |> Enum.map(fn {chain, chain_mean} ->
            Enum.sum(
              Enum.map(chain, fn val ->
                (val - chain_mean) * (val - chain_mean)
              end)
            ) / (n - 1)
          end)
          |> Enum.sum()
          |> Kernel./(m)

        # Pooled variance estimate
        var_plus = ((n - 1) * w + b) / n

        # Constant chains that agree leave w and b as rounding residues rather than
        # exact zeros (ten draws of 0.55 give w ~ 1e-32; three chains of 1.65 give
        # b ~ 7e-31), which read as "stuck apart" or as an absurd ratio. A variance
        # below 1e-24 of the largest squared draw is a residue and counts as zero.
        scale = trimmed_chains |> List.flatten() |> Enum.map(&(&1 * &1)) |> Enum.max()
        w_eff = significant_variance(w, scale)
        b_eff = significant_variance(b, scale)

        r_hat = gelman_rubin_r_hat(var_plus, w_eff, b_eff)
        effective_size = gelman_rubin_effective_size(m, n, var_plus, b_eff)

        %{
          converged: r_hat != :infinity and r_hat <= threshold,
          r_hat: r_hat,
          effective_size: effective_size,
          between_chain_var: b,
          within_chain_var: w
        }
      end
    end
  end

  @doc """
  Calculates effective sample size for a chain.

  `n / tau` with the integrated autocorrelation time
  `tau = 1 + 2 * (rho_1 + rho_2 + ... + rho_k)`, summed from lag 1 up to the first lag
  whose autocorrelation is negligible (`|rho| <= 0.1`). The lag-0 autocorrelation is
  1 by definition and is not part of the sum. `tau` is floored at 1, so the result
  never exceeds `n`; an uncorrelated chain gets an effective size close to `n`.

  Chains shorter than ten draws return 0.
  """
  @spec effective_sample_size([float()]) :: non_neg_integer()
  def effective_sample_size(chain) do
    n = Enum.count(chain)

    if n < 10 do
      0
    else
      # Lag 0 is the chain's correlation with itself (exactly 1.0); tau sums lags >= 1.
      [_lag0 | autocorr] = calculate_autocorrelation(chain, min(n - 1, 50))

      # Find cutoff where autocorrelation becomes negligible
      cutoff = find_autocorr_cutoff(autocorr)

      # Estimate effective size; a negative sum would push tau below 1 and the
      # effective size above n, which the chain cannot have
      tau = max(1.0, 1 + 2 * Enum.sum(Enum.take(autocorr, cutoff)))
      max(1, trunc(n / tau))
    end
  end

  @doc """
  Adaptive control based on convergence state.

  Returns recommendations for adjusting evolution parameters.
  """
  @spec adaptive_control(convergence_state()) :: %{
          mutation_rate: float(),
          population_size: pos_integer(),
          mc_iterations: pos_integer(),
          diversity_injection: boolean()
        }
  def adaptive_control(state) do
    base_mutation = 0.1
    base_population = 50
    base_mc = 1000

    # Adjust based on stagnation
    stagnation_factor = min(3.0, 1.0 + state.stagnation_count / 10.0)

    # Adjust based on diversity
    diversity_factor =
      case List.first(state.diversity_history) do
        nil -> 1.0
        diversity when diversity < state.config.diversity_threshold -> 2.0
        _ -> 1.0
      end

    # Adjust based on generations without improvement
    improvement_factor =
      if state.total_generations - state.last_improvement > 15 do
        1.5
      else
        1.0
      end

    %{
      mutation_rate: min(0.5, base_mutation * stagnation_factor),
      population_size: trunc(base_population * diversity_factor),
      mc_iterations: trunc(base_mc * improvement_factor),
      diversity_injection: diversity_factor > 1.5
    }
  end

  # =============================================================================
  # Private Convergence Tests
  # =============================================================================

  defp fitness_stagnation_test(state) do
    if state.stagnation_count >= state.config.stagnation_threshold do
      {:converged,
       %{
         type: :fitness_stagnation,
         confidence: 0.9,
         generations_analyzed: state.stagnation_count,
         improvement_rate: 0.0,
         effective_sample_size: Enum.count(state.fitness_history),
         diagnostics: %{
           stagnation_generations: state.stagnation_count,
           last_improvement: state.total_generations - state.last_improvement
         }
       }}
    else
      {:not_converged, %{stagnation_count: state.stagnation_count}}
    end
  end

  defp diversity_collapse_test(state) do
    case List.first(state.diversity_history) do
      nil ->
        {:not_converged, %{current_diversity: nil}}

      current_diversity when current_diversity <= state.config.diversity_threshold ->
        {:converged,
         %{
           type: :diversity_collapse,
           confidence: 0.95,
           generations_analyzed: Enum.count(state.diversity_history),
           improvement_rate: 0.0,
           effective_sample_size: Enum.count(state.fitness_history),
           diagnostics: %{
             current_diversity: current_diversity,
             diversity_threshold: state.config.diversity_threshold
           }
         }}

      current_diversity ->
        {:not_converged, %{current_diversity: current_diversity}}
    end
  end

  defp statistical_significance_test(state) do
    fitness_history_count = Enum.count(state.fitness_history)

    if fitness_history_count >= 20 do
      # Test if recent improvements are statistically significant
      recent_fitness = Enum.take(state.fitness_history, 10)
      older_fitness = Enum.take(state.fitness_history, -10) |> Enum.drop(10)

      if Enum.count(older_fitness) >= 5 do
        t_test_result = welch_t_test(recent_fitness, older_fitness)

        if t_test_result.p_value > 1.0 - state.config.confidence_level do
          {:converged,
           %{
             type: :statistical_convergence,
             confidence: state.config.confidence_level,
             generations_analyzed: 20,
             improvement_rate: t_test_result.effect_size,
             effective_sample_size: fitness_history_count,
             diagnostics: %{
               t_statistic: t_test_result.t_statistic,
               p_value: t_test_result.p_value,
               degrees_freedom: t_test_result.df
             }
           }}
        else
          {:not_converged, %{p_value: t_test_result.p_value}}
        end
      else
        {:not_converged, %{reason: "insufficient_data"}}
      end
    else
      {:not_converged, %{reason: "insufficient_samples"}}
    end
  end

  defp effective_sample_size_test(state) do
    fitness_history_count = Enum.count(state.fitness_history)

    if fitness_history_count >= 50 do
      eff_size = effective_sample_size(state.fitness_history)

      if eff_size < state.config.effective_size_threshold do
        {:converged,
         %{
           type: :statistical_convergence,
           confidence: 0.8,
           generations_analyzed: fitness_history_count,
           improvement_rate: 0.0,
           effective_sample_size: eff_size,
           diagnostics: %{
             autocorrelation_length: fitness_history_count / max(1, eff_size),
             threshold: state.config.effective_size_threshold
           }
         }}
      else
        {:not_converged, %{effective_size: eff_size}}
      end
    else
      {:not_converged, %{reason: "insufficient_samples_for_autocorr"}}
    end
  end

  # =============================================================================
  # Statistical Utilities
  # =============================================================================

  # A variance at or below `scale * 1.0e-24` (a relative spread of 1e-12) is rounding
  # residue from the mean and squared-difference sums, not a measured spread.
  defp significant_variance(variance, scale) when variance > scale * 1.0e-24, do: variance
  defp significant_variance(_variance, _scale), do: 0.0

  # R-hat = sqrt(var_plus / w). With w == 0 every chain is constant: identical
  # constants (b == 0) agree, different constants are stuck apart and never converge.
  defp gelman_rubin_r_hat(var_plus, w, _b) when w > 0, do: :math.sqrt(var_plus / w)
  defp gelman_rubin_r_hat(_var_plus, _w, b) when b > 0, do: :infinity
  defp gelman_rubin_r_hat(_var_plus, _w, _b), do: 1.0

  # m * n * var_plus / b, capped at m * n. The cap is tested before dividing: b is
  # exactly 0.0 for identical chains (division raises) and can be a rounding residue
  # of ~1e-30 (division yields an absurd size or overflows).
  defp gelman_rubin_effective_size(m, n, var_plus, b) do
    draws = m * n

    if b <= 0 or var_plus >= b do
      draws
    else
      trunc(draws * var_plus / b)
    end
  end

  defp calculate_spectral_density(samples) do
    # Simplified spectral density estimation using sample variance
    samples_count = Enum.count(samples)

    if samples_count < 2 do
      0.0
    else
      mean = Enum.sum(samples) / samples_count

      variance =
        Enum.sum(Enum.map(samples, fn x -> (x - mean) * (x - mean) end)) / (samples_count - 1)

      # Prevent zero variance
      max(0.0001, variance)
    end
  end

  defp standard_normal_cdf(z) do
    # Approximation for standard normal CDF
    0.5 * (1 + erf(z / :math.sqrt(2)))
  end

  defp erf(x) do
    # Abramowitz and Stegun approximation
    a1 = 0.254829592
    a2 = -0.284496736
    a3 = 1.421413741
    a4 = -1.453152027
    a5 = 1.061405429
    p = 0.3275911

    sign = if x < 0, do: -1, else: 1
    x = abs(x)

    t = 1.0 / (1.0 + p * x)
    y = 1.0 - ((((a5 * t + a4) * t + a3) * t + a2) * t + a1) * t * :math.exp(-x * x)

    sign * y
  end

  defp welch_t_test(sample1, sample2) do
    n1 = Enum.count(sample1)
    n2 = Enum.count(sample2)

    if n1 < 2 or n2 < 2 do
      %{t_statistic: 0.0, p_value: 1.0, df: 0, effect_size: 0.0}
    else
      mean1 = Enum.sum(sample1) / n1
      mean2 = Enum.sum(sample2) / n2

      var1 = Enum.sum(Enum.map(sample1, fn x -> (x - mean1) * (x - mean1) end)) / (n1 - 1)
      var2 = Enum.sum(Enum.map(sample2, fn x -> (x - mean2) * (x - mean2) end)) / (n2 - 1)

      # Welch's t-statistic
      se = :math.sqrt(var1 / n1 + var2 / n2)

      t_statistic =
        if se > 0 do
          (mean1 - mean2) / se
        else
          0.0
        end

      # Degrees of freedom (Welch-Satterthwaite equation)
      df =
        if var1 > 0 and var2 > 0 do
          num = (var1 / n1 + var2 / n2) * (var1 / n1 + var2 / n2)
          denom = var1 / n1 * (var1 / n1) / (n1 - 1) + var2 / n2 * (var2 / n2) / (n2 - 1)
          num / denom
        else
          max(n1, n2) - 1
        end

      # Approximate p-value (two-tailed)
      # Approximate with normal
      p_value = 2 * (1 - standard_normal_cdf(abs(t_statistic)))

      # Effect size (Cohen's d)
      pooled_sd = :math.sqrt((var1 + var2) / 2)

      effect_size =
        if pooled_sd > 0 do
          abs(mean1 - mean2) / pooled_sd
        else
          0.0
        end

      %{
        t_statistic: t_statistic,
        p_value: p_value,
        df: df,
        effect_size: effect_size
      }
    end
  end

  defp calculate_autocorrelation(chain, max_lag) do
    n = Enum.count(chain)
    mean = Enum.sum(chain) / n

    # Calculate autocovariances
    autocovariances =
      for lag <- 0..max_lag do
        if lag >= n do
          0.0
        else
          sum =
            Enum.zip(Enum.drop(chain, lag), chain)
            |> Enum.take(n - lag)
            |> Enum.reduce(0.0, fn {x, y}, acc ->
              acc + (x - mean) * (y - mean)
            end)

          sum / (n - lag)
        end
      end

    # Normalize by lag-0 autocovariance (variance). A constant chain leaves a rounding
    # residue rather than 0.0 (ten draws of 0.55 give ~1e-32), and normalising by it
    # turned residues into correlations near 1 and an effective size of 1; a residue
    # counts as zero variance, as in gelman_rubin_test/2.
    scale = chain |> Enum.map(&(&1 * &1)) |> Enum.max(fn -> 0.0 end)
    variance = autocovariances |> List.first(0.0) |> significant_variance(scale)

    if variance > 0 do
      Enum.map(autocovariances, fn cov -> cov / variance end)
    else
      List.duplicate(0.0, max_lag + 1)
    end
  end

  defp find_autocorr_cutoff(autocorr, threshold \\ 0.1) do
    # Find where autocorrelation drops below threshold
    case Enum.find_index(autocorr, fn corr -> abs(corr) <= threshold end) do
      nil -> Enum.count(autocorr)
      index -> index
    end
  end
end
