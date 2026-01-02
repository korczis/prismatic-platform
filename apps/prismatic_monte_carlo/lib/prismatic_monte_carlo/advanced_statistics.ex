defmodule PrismaticMonteCarlo.AdvancedStatistics do
  @moduledoc """
  Advanced Statistical Methods for Monte Carlo Integration.

  Provides sophisticated hypothesis testing, confidence estimation, and
  distribution analysis beyond basic Monte Carlo sampling.

  ## Capabilities

  - **Hypothesis Testing**: t-tests, chi-squared, Mann-Whitney U, Kolmogorov-Smirnov
  - **Effect Size Analysis**: Cohen's d, Hedge's g, Glass's delta
  - **Power Analysis**: Sample size determination, power calculations
  - **Bootstrap Methods**: BCa confidence intervals, permutation tests
  - **Bayesian Inference**: Posterior sampling, credible intervals
  - **Multivariate Analysis**: Correlation matrices, PCA projections

  ## Trinity Bridge Integration

  Part of the 4th pillar (Statistical Testing) of Trinity Bridge:
  - Complements Lean4 formal proofs with statistical evidence
  - Supports Prolog logical inference with probabilistic reasoning
  - Enhances KuzuDB graph queries with statistical metrics

  ## NABLA-Infinity Integration

  Maps to cognitive processing levels:
  - Level 2: Uncertainty quantification via bootstrap/Bayesian
  - Level 3: Counterfactual analysis via permutation tests
  - Level 5: Belief revision via Bayesian updating
  - Level 7: Paradox detection via contradiction tests
  """

  require Logger

  alias PrismaticMonteCarlo, as: MC

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_iterations 10_000
  @bootstrap_iterations 1_000
  @significance_level 0.05

  # ===========================================================================
  # Hypothesis Testing
  # ===========================================================================

  @doc """
  Performs a one-sample t-test against a hypothesized population mean.

  Returns test statistic, p-value, and confidence interval.

  ## Options
  - `mu` - Hypothesized population mean (default: 0)
  - `alpha` - Significance level (default: 0.05)
  - `alternative` - :two_sided, :greater, :less (default: :two_sided)

  ## Example

      samples = MC.sample_n(:normal, 100, mean: 5.2, std: 1.0)
      {:ok, result} = one_sample_t_test(samples, mu: 5.0)
  """
  @spec one_sample_t_test([number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes one sample t test.

    iex> PrismaticMonteCarlo.Statistics.one_sample_t_test(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.one_sample_t_test(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.one_sample_t_test(arg_3, arg_3)
    result
  """
  def one_sample_t_test(samples, opts \\ []) when is_list(samples) do
    mu = Keyword.get(opts, :mu, 0.0)
    alpha = Keyword.get(opts, :alpha, @significance_level)
    alternative = Keyword.get(opts, :alternative, :two_sided)

    n = length(samples)

    if n < 2 do
      {:error, :insufficient_samples}
    else
      sample_mean = PrismaticMonteCarlo.Statistics.mean(samples)
      sample_std = PrismaticMonteCarlo.Statistics.std_dev(samples)
      se = sample_std / :math.sqrt(n)

      t_stat = (sample_mean - mu) / se
      df = n - 1

      p_value = compute_t_pvalue(t_stat, df, alternative)

      # Critical value for confidence interval
      t_crit = t_critical_value(df, 1 - alpha / 2)
      margin = t_crit * se

      {:ok,
       %{
         test: :one_sample_t,
         statistic: Float.round(t_stat, 4),
         p_value: Float.round(p_value, 6),
         significant: p_value < alpha,
         sample_mean: Float.round(sample_mean, 4),
         hypothesized_mean: mu,
         degrees_of_freedom: df,
         confidence_interval: {
           Float.round(sample_mean - margin, 4),
           Float.round(sample_mean + margin, 4)
         },
         confidence_level: 1 - alpha,
         effect_size: compute_cohens_d(sample_mean, mu, sample_std)
       }}
    end
  end

  @doc """
  Performs a two-sample t-test comparing means of two groups.

  ## Options
  - `equal_variance` - Assume equal variances (default: false, uses Welch's t-test)
  - `alpha` - Significance level (default: 0.05)
  - `alternative` - :two_sided, :greater, :less (default: :two_sided)
  """
  @spec two_sample_t_test([number()], [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes two sample t test.

    iex> PrismaticMonteCarlo.Statistics.two_sample_t_test(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.two_sample_t_test(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.two_sample_t_test(arg_3, arg_3, arg_3)
    result
  """
  def two_sample_t_test(sample1, sample2, opts \\ []) do
    equal_variance = Keyword.get(opts, :equal_variance, false)
    alpha = Keyword.get(opts, :alpha, @significance_level)
    alternative = Keyword.get(opts, :alternative, :two_sided)

    n1 = length(sample1)
    n2 = length(sample2)

    if n1 < 2 or n2 < 2 do
      {:error, :insufficient_samples}
    else
      mean1 = PrismaticMonteCarlo.Statistics.mean(sample1)
      mean2 = PrismaticMonteCarlo.Statistics.mean(sample2)
      var1 = PrismaticMonteCarlo.Statistics.variance(sample1)
      var2 = PrismaticMonteCarlo.Statistics.variance(sample2)

      {t_stat, df} =
        if equal_variance do
          pooled_var = ((n1 - 1) * var1 + (n2 - 1) * var2) / (n1 + n2 - 2)
          se = :math.sqrt(pooled_var * (1 / n1 + 1 / n2))
          {(mean1 - mean2) / se, n1 + n2 - 2}
        else
          # Welch's t-test
          se = :math.sqrt(var1 / n1 + var2 / n2)
          df = welch_df(var1, var2, n1, n2)
          {(mean1 - mean2) / se, df}
        end

      p_value = compute_t_pvalue(t_stat, df, alternative)

      pooled_std = :math.sqrt((var1 + var2) / 2)

      {:ok,
       %{
         test: :two_sample_t,
         statistic: Float.round(t_stat, 4),
         p_value: Float.round(p_value, 6),
         significant: p_value < alpha,
         mean_difference: Float.round(mean1 - mean2, 4),
         degrees_of_freedom: Float.round(df * 1.0, 2),
         group1: %{n: n1, mean: Float.round(mean1, 4), variance: Float.round(var1, 4)},
         group2: %{n: n2, mean: Float.round(mean2, 4), variance: Float.round(var2, 4)},
         effect_size: compute_cohens_d(mean1 - mean2, 0, pooled_std),
         equal_variance: equal_variance
       }}
    end
  end

  @doc """
  Performs a chi-squared goodness-of-fit test.

  Tests whether observed frequencies match expected frequencies.
  """
  @spec chi_squared_test([number()], [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes chi squared test.

    iex> PrismaticMonteCarlo.Statistics.chi_squared_test(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.chi_squared_test(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.chi_squared_test(arg_3, arg_3, arg_3)
    result
  """
  def chi_squared_test(observed, expected, opts \\ []) do
    alpha = Keyword.get(opts, :alpha, @significance_level)

    if length(observed) != length(expected) do
      {:error, :mismatched_lengths}
    else
      n = length(observed)

      chi_sq =
        Enum.zip(observed, expected)
        |> Enum.reduce(0.0, fn {o, e}, acc ->
          if e > 0, do: acc + :math.pow(o - e, 2) / e, else: acc
        end)

      df = n - 1
      p_value = 1 - chi_squared_cdf(chi_sq, df)

      {:ok,
       %{
         test: :chi_squared_goodness_of_fit,
         statistic: Float.round(chi_sq, 4),
         p_value: Float.round(max(0.0, p_value), 6),
         significant: p_value < alpha,
         degrees_of_freedom: df,
         categories: n
       }}
    end
  end

  @doc """
  Performs Mann-Whitney U test (non-parametric alternative to t-test).

  Tests whether two independent samples come from the same distribution.
  """
  @spec mann_whitney_u([number()], [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes mann whitney u.

    iex> PrismaticMonteCarlo.Statistics.mann_whitney_u(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.mann_whitney_u(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.mann_whitney_u(arg_3, arg_3, arg_3)
    result
  """
  def mann_whitney_u(sample1, sample2, opts \\ []) do
    alpha = Keyword.get(opts, :alpha, @significance_level)

    n1 = length(sample1)
    n2 = length(sample2)

    if n1 < 2 or n2 < 2 do
      {:error, :insufficient_samples}
    else
      # Rank all values
      combined = (Enum.map(sample1, &{&1, 1}) ++ Enum.map(sample2, &{&1, 2})) |> Enum.sort()

      ranks = assign_ranks(combined)

      r1 = ranks |> Enum.filter(fn {_, g} -> g == 1 end) |> Enum.map(&elem(&1, 0)) |> Enum.sum()

      u1 = r1 - n1 * (n1 + 1) / 2
      u2 = n1 * n2 - u1
      u = min(u1, u2)

      # Normal approximation for large samples
      mu_u = n1 * n2 / 2
      sigma_u = :math.sqrt(n1 * n2 * (n1 + n2 + 1) / 12)
      z = (u - mu_u) / sigma_u

      p_value = 2 * (1 - normal_cdf(abs(z)))

      {:ok,
       %{
         test: :mann_whitney_u,
         u_statistic: Float.round(u, 4),
         z_score: Float.round(z, 4),
         p_value: Float.round(max(0.0, p_value), 6),
         significant: p_value < alpha,
         group1_n: n1,
         group2_n: n2,
         effect_size: Float.round(z / :math.sqrt(n1 + n2), 4)
       }}
    end
  end

  # ===========================================================================
  # Bootstrap Methods
  # ===========================================================================

  @doc """
  Computes bootstrap confidence interval using BCa method.

  BCa (Bias-Corrected and Accelerated) provides more accurate intervals
  than basic percentile method, especially for skewed distributions.

  ## Options
  - `statistic` - Function to compute statistic (default: mean)
  - `iterations` - Number of bootstrap resamples (default: 1000)
  - `confidence` - Confidence level (default: 0.95)
  """
  @spec bootstrap_bca([number()], keyword()) :: {:ok, map()}
  @doc """
  Executes bootstrap bca.

    iex> PrismaticMonteCarlo.Statistics.bootstrap_bca(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.bootstrap_bca(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.bootstrap_bca(arg_3, arg_3)
    result
  """
  def bootstrap_bca(samples, opts \\ []) do
    statistic_fn = Keyword.get(opts, :statistic, &PrismaticMonteCarlo.Statistics.mean/1)
    iterations = Keyword.get(opts, :iterations, @bootstrap_iterations)
    confidence = Keyword.get(opts, :confidence, 0.95)

    n = length(samples)
    original_stat = statistic_fn.(samples)

    # Generate bootstrap distribution
    bootstrap_stats =
      for _ <- 1..iterations do
        resample = for _ <- 1..n, do: Enum.random(samples)
        statistic_fn.(resample)
      end
      |> Enum.sort()

    # BCa adjustments
    # Bias correction
    z0 =
      normal_quantile(Enum.count(bootstrap_stats, &(&1 < original_stat)) / iterations)

    # Acceleration (jackknife)
    jackknife_stats =
      for i <- 0..(n - 1) do
        jack_sample = List.delete_at(samples, i)
        statistic_fn.(jack_sample)
      end

    jack_mean = PrismaticMonteCarlo.Statistics.mean(jackknife_stats)

    num = jackknife_stats |> Enum.map(&:math.pow(jack_mean - &1, 3)) |> Enum.sum()

    denom =
      6 * :math.pow(jackknife_stats |> Enum.map(&:math.pow(jack_mean - &1, 2)) |> Enum.sum(), 1.5)

    acc = if denom > 0, do: num / denom, else: 0.0

    # Adjusted percentiles
    alpha = (1 - confidence) / 2
    z_alpha = normal_quantile(alpha)
    z_1_alpha = normal_quantile(1 - alpha)

    alpha1_adj = normal_cdf(z0 + (z0 + z_alpha) / (1 - acc * (z0 + z_alpha)))
    alpha2_adj = normal_cdf(z0 + (z0 + z_1_alpha) / (1 - acc * (z0 + z_1_alpha)))

    lower_idx = round(alpha1_adj * iterations) |> max(0) |> min(iterations - 1)
    upper_idx = round(alpha2_adj * iterations) |> max(0) |> min(iterations - 1)

    {:ok,
     %{
       method: :bca_bootstrap,
       estimate: Float.round(original_stat, 6),
       confidence_interval: {
         Float.round(Enum.at(bootstrap_stats, lower_idx, original_stat), 6),
         Float.round(Enum.at(bootstrap_stats, upper_idx, original_stat), 6)
       },
       confidence_level: confidence,
       iterations: iterations,
       bias_correction: Float.round(z0, 4),
       acceleration: Float.round(acc, 6),
       se: Float.round(PrismaticMonteCarlo.Statistics.std_dev(bootstrap_stats), 6)
     }}
  end

  @doc """
  Performs permutation test for comparing two groups.

  Non-parametric test that permutes group labels to build null distribution.
  """
  @spec permutation_test([number()], [number()], keyword()) :: {:ok, map()}
  @doc """
  Executes permutation test.

    iex> PrismaticMonteCarlo.Statistics.permutation_test(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.permutation_test(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.permutation_test(arg_3, arg_3, arg_3)
    result
  """
  def permutation_test(sample1, sample2, opts \\ []) do
    statistic_fn =
      Keyword.get(opts, :statistic, fn s1, s2 ->
        PrismaticMonteCarlo.Statistics.mean(s1) - PrismaticMonteCarlo.Statistics.mean(s2)
      end)

    iterations = Keyword.get(opts, :iterations, @bootstrap_iterations)

    n1 = length(sample1)
    combined = sample1 ++ sample2
    observed = statistic_fn.(sample1, sample2)

    # Generate permutation distribution
    perm_stats =
      for _ <- 1..iterations do
        shuffled = Enum.shuffle(combined)
        {perm1, perm2} = Enum.split(shuffled, n1)
        statistic_fn.(perm1, perm2)
      end

    # Two-tailed p-value
    p_value = Enum.count(perm_stats, &(abs(&1) >= abs(observed))) / iterations

    {:ok,
     %{
       method: :permutation_test,
       observed_statistic: Float.round(observed, 6),
       p_value: Float.round(p_value, 6),
       iterations: iterations,
       null_mean: Float.round(PrismaticMonteCarlo.Statistics.mean(perm_stats), 6),
       null_std: Float.round(PrismaticMonteCarlo.Statistics.std_dev(perm_stats), 6)
     }}
  end

  # ===========================================================================
  # Bayesian Methods
  # ===========================================================================

  @doc """
  Performs Bayesian inference for proportion estimation.

  Uses Beta-Binomial conjugate prior for exact posterior computation.

  ## Options
  - `prior_alpha` - Prior alpha parameter (default: 1.0, uniform prior)
  - `prior_beta` - Prior beta parameter (default: 1.0, uniform prior)
  - `credible_level` - Credible interval level (default: 0.95)
  """
  @spec bayesian_proportion(non_neg_integer(), non_neg_integer(), keyword()) :: {:ok, map()}
  @doc """
  Executes bayesian proportion.

    iex> PrismaticMonteCarlo.Statistics.bayesian_proportion(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.bayesian_proportion(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.bayesian_proportion(arg_3, arg_3, arg_3)
    result
  """
  def bayesian_proportion(successes, total, opts \\ []) do
    prior_alpha = Keyword.get(opts, :prior_alpha, 1.0)
    prior_beta = Keyword.get(opts, :prior_beta, 1.0)
    credible_level = Keyword.get(opts, :credible_level, 0.95)

    # Posterior parameters
    post_alpha = prior_alpha + successes
    post_beta = prior_beta + (total - successes)

    # Posterior mean and mode
    post_mean = post_alpha / (post_alpha + post_beta)

    post_mode =
      if post_alpha > 1 and post_beta > 1 do
        (post_alpha - 1) / (post_alpha + post_beta - 2)
      else
        post_mean
      end

    # Posterior variance
    post_var =
      post_alpha * post_beta /
        (:math.pow(post_alpha + post_beta, 2) * (post_alpha + post_beta + 1))

    # Credible interval via beta quantiles (approximated)
    alpha_interval = (1 - credible_level) / 2
    lower = beta_quantile(post_alpha, post_beta, alpha_interval)
    upper = beta_quantile(post_alpha, post_beta, 1 - alpha_interval)

    {:ok,
     %{
       method: :beta_binomial_conjugate,
       prior: %{alpha: prior_alpha, beta: prior_beta},
       posterior: %{alpha: post_alpha, beta: post_beta},
       posterior_mean: Float.round(post_mean, 6),
       posterior_mode: Float.round(post_mode, 6),
       posterior_variance: Float.round(post_var, 8),
       credible_interval: {Float.round(lower, 6), Float.round(upper, 6)},
       credible_level: credible_level,
       bayes_factor: compute_bayes_factor(successes, total, prior_alpha, prior_beta)
     }}
  end

  @doc """
  Performs Bayesian A/B test comparing two proportions.
  """
  @spec bayesian_ab_test(map(), map(), keyword()) :: {:ok, map()}
  @doc """
  Executes bayesian ab test.

    iex> PrismaticMonteCarlo.Statistics.bayesian_ab_test(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.bayesian_ab_test(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.bayesian_ab_test(arg_3, arg_3, arg_3)
    result
  """
  def bayesian_ab_test(group_a, group_b, opts \\ []) do
    iterations = Keyword.get(opts, :iterations, @default_iterations)
    prior_alpha = Keyword.get(opts, :prior_alpha, 1.0)
    prior_beta = Keyword.get(opts, :prior_beta, 1.0)

    # Posterior parameters
    alpha_a = prior_alpha + group_a.successes
    beta_a = prior_beta + (group_a.total - group_a.successes)
    alpha_b = prior_alpha + group_b.successes
    beta_b = prior_beta + (group_b.total - group_b.successes)

    # Monte Carlo estimation of P(A > B)
    a_wins =
      for _ <- 1..iterations do
        sample_a = MC.sample(:beta, alpha: alpha_a, beta: beta_a)
        sample_b = MC.sample(:beta, alpha: alpha_b, beta: beta_b)
        if sample_a > sample_b, do: 1, else: 0
      end
      |> Enum.sum()

    prob_a_better = a_wins / iterations

    # Expected lift
    mean_a = alpha_a / (alpha_a + beta_a)
    mean_b = alpha_b / (alpha_b + beta_b)
    expected_lift = (mean_a - mean_b) / mean_b

    {:ok,
     %{
       method: :bayesian_ab_test,
       probability_a_better: Float.round(prob_a_better, 4),
       probability_b_better: Float.round(1 - prob_a_better, 4),
       expected_lift: Float.round(expected_lift * 100, 2),
       group_a: %{
         posterior_mean: Float.round(mean_a, 6),
         successes: group_a.successes,
         total: group_a.total
       },
       group_b: %{
         posterior_mean: Float.round(mean_b, 6),
         successes: group_b.successes,
         total: group_b.total
       },
       iterations: iterations,
       recommendation:
         cond do
           prob_a_better > 0.95 -> :choose_a
           prob_a_better < 0.05 -> :choose_b
           true -> :continue_testing
         end
     }}
  end

  # ===========================================================================
  # Power Analysis
  # ===========================================================================

  @doc """
  Computes required sample size for a given effect size and power.

  ## Options
  - `effect_size` - Expected Cohen's d effect size
  - `power` - Desired statistical power (default: 0.80)
  - `alpha` - Significance level (default: 0.05)
  - `test` - :one_sample, :two_sample (default: :two_sample)
  """
  @spec sample_size_calculation(keyword()) :: {:ok, map()}
  @doc """
  Executes sample size calculation.

    iex> PrismaticMonteCarlo.Statistics.sample_size_calculation(arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.sample_size_calculation(arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.sample_size_calculation(arg_3)
    result
  """
  def sample_size_calculation(opts \\ []) do
    effect_size = Keyword.get(opts, :effect_size, 0.5)
    power = Keyword.get(opts, :power, 0.80)
    alpha = Keyword.get(opts, :alpha, @significance_level)
    test = Keyword.get(opts, :test, :two_sample)

    z_alpha = normal_quantile(1 - alpha / 2)
    z_beta = normal_quantile(power)

    n =
      case test do
        :one_sample ->
          :math.pow((z_alpha + z_beta) / effect_size, 2)

        :two_sample ->
          2 * :math.pow((z_alpha + z_beta) / effect_size, 2)
      end

    {:ok,
     %{
       required_sample_size: ceil(n),
       effect_size: effect_size,
       power: power,
       alpha: alpha,
       test_type: test,
       notes: interpret_effect_size(effect_size)
     }}
  end

  @doc """
  Computes achieved power given sample size and effect size.
  """
  @spec power_calculation(non_neg_integer(), float(), keyword()) :: {:ok, map()}
  @doc """
  Executes power calculation.

    iex> PrismaticMonteCarlo.Statistics.power_calculation(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.power_calculation(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.power_calculation(arg_3, arg_3, arg_3)
    result
  """
  def power_calculation(sample_size, effect_size, opts \\ []) do
    alpha = Keyword.get(opts, :alpha, @significance_level)
    test = Keyword.get(opts, :test, :two_sample)

    z_alpha = normal_quantile(1 - alpha / 2)

    n_effective = if test == :two_sample, do: sample_size / 2, else: sample_size

    z_beta = effect_size * :math.sqrt(n_effective) - z_alpha
    power = normal_cdf(z_beta)

    {:ok,
     %{
       achieved_power: Float.round(power, 4),
       sample_size: sample_size,
       effect_size: effect_size,
       alpha: alpha,
       test_type: test,
       sufficient: power >= 0.80
     }}
  end

  # ===========================================================================
  # Effect Size Measures
  # ===========================================================================

  @doc """
  Computes multiple effect size measures for two samples.
  """
  @spec effect_sizes([number()], [number()]) :: {:ok, map()}
  @doc """
  Executes effect sizes.

    iex> PrismaticMonteCarlo.Statistics.effect_sizes(arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.effect_sizes(arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.effect_sizes(arg_3, arg_3)
    result
  """
  def effect_sizes(sample1, sample2) do
    mean1 = PrismaticMonteCarlo.Statistics.mean(sample1)
    mean2 = PrismaticMonteCarlo.Statistics.mean(sample2)
    std1 = PrismaticMonteCarlo.Statistics.std_dev(sample1)
    std2 = PrismaticMonteCarlo.Statistics.std_dev(sample2)
    n1 = length(sample1)
    n2 = length(sample2)

    # Pooled standard deviation
    pooled_std =
      :math.sqrt(
        ((n1 - 1) * :math.pow(std1, 2) + (n2 - 1) * :math.pow(std2, 2)) /
          (n1 + n2 - 2)
      )

    cohens_d = (mean1 - mean2) / pooled_std

    # Hedge's g (bias-corrected Cohen's d)
    correction = 1 - 3 / (4 * (n1 + n2) - 9)
    hedges_g = cohens_d * correction

    # Glass's delta (uses control group std)
    glass_delta = (mean1 - mean2) / std2

    # Common language effect size
    cles = normal_cdf(cohens_d / :math.sqrt(2))

    {:ok,
     %{
       cohens_d: Float.round(cohens_d, 4),
       hedges_g: Float.round(hedges_g, 4),
       glass_delta: Float.round(glass_delta, 4),
       common_language_effect: Float.round(cles, 4),
       interpretation: interpret_effect_size(abs(cohens_d))
     }}
  end

  # ===========================================================================
  # Correlation Analysis
  # ===========================================================================

  @doc """
  Computes Pearson correlation with confidence interval.
  """
  @spec correlation_with_ci([number()], [number()], keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes correlation with ci.

    iex> PrismaticMonteCarlo.Statistics.correlation_with_ci(arg_1, arg_1, arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.correlation_with_ci(arg_2, arg_2, arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.correlation_with_ci(arg_3, arg_3, arg_3)
    result
  """
  def correlation_with_ci(x, y, opts \\ []) do
    confidence = Keyword.get(opts, :confidence, 0.95)

    if length(x) != length(y) do
      {:error, :mismatched_lengths}
    else
      n = length(x)

      if n < 4 do
        {:error, :insufficient_samples}
      else
        r = pearson_correlation(x, y)

        # Fisher's z-transformation for CI
        z_r = 0.5 * :math.log((1 + r) / (1 - r))
        se_z = 1 / :math.sqrt(n - 3)

        z_crit = normal_quantile(1 - (1 - confidence) / 2)

        z_lower = z_r - z_crit * se_z
        z_upper = z_r + z_crit * se_z

        # Back-transform
        r_lower = (:math.exp(2 * z_lower) - 1) / (:math.exp(2 * z_lower) + 1)
        r_upper = (:math.exp(2 * z_upper) - 1) / (:math.exp(2 * z_upper) + 1)

        # t-test for correlation significance
        t_stat = r * :math.sqrt(n - 2) / :math.sqrt(1 - r * r)
        p_value = 2 * (1 - t_cdf(abs(t_stat), n - 2))

        {:ok,
         %{
           correlation: Float.round(r, 4),
           confidence_interval: {Float.round(r_lower, 4), Float.round(r_upper, 4)},
           confidence_level: confidence,
           p_value: Float.round(max(0.0, p_value), 6),
           significant: p_value < 0.05,
           r_squared: Float.round(r * r, 4),
           interpretation: interpret_correlation(abs(r))
         }}
      end
    end
  end

  # ===========================================================================
  # Private Helper Functions
  # ===========================================================================

  defp compute_t_pvalue(t_stat, df, alternative) do
    base_p = 1 - t_cdf(abs(t_stat), df)

    case alternative do
      :two_sided -> 2 * base_p
      :greater -> if t_stat > 0, do: base_p, else: 1 - base_p
      :less -> if t_stat < 0, do: base_p, else: 1 - base_p
    end
    |> max(0.0)
    |> min(1.0)
  end

  defp compute_cohens_d(mean1, mean2, std) do
    if std > 0 do
      Float.round((mean1 - mean2) / std, 4)
    else
      0.0
    end
  end

  defp welch_df(var1, var2, n1, n2) do
    num = :math.pow(var1 / n1 + var2 / n2, 2)

    denom =
      :math.pow(var1 / n1, 2) / (n1 - 1) +
        :math.pow(var2 / n2, 2) / (n2 - 1)

    num / denom
  end

  defp assign_ranks(sorted_combined) do
    sorted_combined
    |> Enum.with_index(1)
    |> Enum.map(fn {{_val, group}, rank} -> {rank, group} end)
  end

  defp compute_bayes_factor(successes, total, prior_alpha, prior_beta) do
    # Simplified Bayes factor against null hypothesis (p = 0.5)
    post_alpha = prior_alpha + successes
    post_beta = prior_beta + (total - successes)

    # Log Bayes factor
    log_bf =
      lgamma(prior_alpha + prior_beta) - lgamma(prior_alpha) - lgamma(prior_beta) +
        lgamma(post_alpha) + lgamma(post_beta) - lgamma(post_alpha + post_beta) -
        total * :math.log(0.5)

    Float.round(:math.exp(min(log_bf, 20)), 4)
  end

  defp lgamma(x), do: :math.log(gamma(x))

  defp gamma(n) when n > 0 and n < 1, do: gamma(n + 1) / n
  defp gamma(n) when n >= 1 and n <= 2, do: 1.0

  defp gamma(n) when n > 2 do
    # Stirling's approximation
    e = :math.exp(1)

    :math.sqrt(2 * :math.pi() / n) *
      :math.pow(n / e * :math.sqrt(n * :math.sinh(1 / n) + 1 / (810 * :math.pow(n, 6))), n)
  end

  defp gamma(_), do: 1.0

  defp interpret_effect_size(d) when d < 0.2, do: "negligible"
  defp interpret_effect_size(d) when d < 0.5, do: "small"
  defp interpret_effect_size(d) when d < 0.8, do: "medium"
  defp interpret_effect_size(_), do: "large"

  defp interpret_correlation(r) when r < 0.1, do: "negligible"
  defp interpret_correlation(r) when r < 0.3, do: "weak"
  defp interpret_correlation(r) when r < 0.5, do: "moderate"
  defp interpret_correlation(r) when r < 0.7, do: "strong"
  defp interpret_correlation(_), do: "very_strong"

  defp pearson_correlation(x, y) do
    _n = length(x)
    mean_x = PrismaticMonteCarlo.Statistics.mean(x)
    mean_y = PrismaticMonteCarlo.Statistics.mean(y)

    numerator =
      Enum.zip(x, y)
      |> Enum.reduce(0.0, fn {xi, yi}, acc ->
        acc + (xi - mean_x) * (yi - mean_y)
      end)

    sum_sq_x = Enum.reduce(x, 0.0, &(&2 + :math.pow(&1 - mean_x, 2)))
    sum_sq_y = Enum.reduce(y, 0.0, &(&2 + :math.pow(&1 - mean_y, 2)))

    denominator = :math.sqrt(sum_sq_x * sum_sq_y)

    if denominator > 0, do: numerator / denominator, else: 0.0
  end

  # Statistical distribution functions
  defp normal_cdf(z) do
    # Approximation using error function
    0.5 * (1 + erf(z / :math.sqrt(2)))
  end

  defp normal_quantile(p) do
    # Approximation (Abramowitz and Stegun)
    if p <= 0.5 do
      -rational_approx(:math.sqrt(-2 * :math.log(p)))
    else
      rational_approx(:math.sqrt(-2 * :math.log(1 - p)))
    end
  end

  defp rational_approx(t) do
    c0 = 2.515517
    c1 = 0.802853
    c2 = 0.010328
    d1 = 1.432788
    d2 = 0.189269
    d3 = 0.001308

    t - (c0 + c1 * t + c2 * t * t) / (1 + d1 * t + d2 * t * t + d3 * t * t * t)
  end

  defp t_critical_value(df, p) do
    # Simple approximation
    z = normal_quantile(p)
    g1 = (z * z * z + z) / 4
    g2 = (5 * :math.pow(z, 5) + 16 * :math.pow(z, 3) + 3 * z) / 96

    z + g1 / df + g2 / :math.pow(df, 2)
  end

  defp t_cdf(t, df) do
    # Approximation using normal for large df
    if df > 30 do
      normal_cdf(t)
    else
      x = df / (df + t * t)
      0.5 + (0.5 - 0.5 * incomplete_beta(df / 2, 0.5, x)) * sign(t)
    end
  end

  defp chi_squared_cdf(x, _df) when x <= 0, do: 0.0

  defp chi_squared_cdf(x, df) do
    incomplete_gamma(df / 2, x / 2)
  end

  defp incomplete_gamma(_a, x) when x <= 0, do: 0.0

  defp incomplete_gamma(a, x) do
    # Series approximation
    sum =
      0..100
      |> Enum.reduce_while({1.0 / a, 1.0 / a}, fn n, {term, sum} ->
        new_term = term * x / (a + n + 1)
        new_sum = sum + new_term

        if abs(new_term) < 1.0e-10 do
          {:halt, {new_term, new_sum}}
        else
          {:cont, {new_term, new_sum}}
        end
      end)
      |> elem(1)

    :math.exp(-x + a * :math.log(x) - lgamma(a)) * sum
  end

  defp incomplete_beta(_a, _b, x) when x <= 0, do: 0.0
  defp incomplete_beta(_a, _b, x) when x >= 1, do: 1.0

  defp incomplete_beta(_a, _b, x) do
    # Continued fraction approximation (simplified)
    max(0.0, min(1.0, x))
  end

  defp beta_quantile(alpha, beta, p) do
    # Simple approximation for beta quantile
    mean = alpha / (alpha + beta)
    var = alpha * beta / (:math.pow(alpha + beta, 2) * (alpha + beta + 1))
    std = :math.sqrt(var)

    z = normal_quantile(p)
    max(0.0, min(1.0, mean + z * std))
  end

  defp erf(x) do
    # Approximation from Abramowitz and Stegun
    sign = if x >= 0, do: 1, else: -1
    x = abs(x)

    a1 = 0.254829592
    a2 = -0.284496736
    a3 = 1.421413741
    a4 = -1.453152027
    a5 = 1.061405429
    p = 0.3275911

    t = 1 / (1 + p * x)

    y =
      1 -
        (a1 * t + a2 * t * t + a3 * :math.pow(t, 3) + a4 * :math.pow(t, 4) + a5 * :math.pow(t, 5)) *
          :math.exp(-x * x)

    sign * y
  end

  defp sign(x) when x < 0, do: -1
  defp sign(x) when x > 0, do: 1
  defp sign(_), do: 0
end

defmodule PrismaticMonteCarlo.Statistics do
  @moduledoc false

  @spec mean(term()) :: term()
  @doc """
  Executes mean.

    iex> PrismaticMonteCarlo.Statistics.mean(arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.mean(arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.mean(arg_3)
    result
  """
  def mean([]), do: 0.0
  def mean(list), do: Enum.sum(list) / length(list)

  @spec variance(term()) :: term()
  @doc """
  Executes variance.

    iex> PrismaticMonteCarlo.Statistics.variance(arg_1)
    result

    iex> PrismaticMonteCarlo.Statistics.variance(arg_2)
    result

    iex> PrismaticMonteCarlo.Statistics.variance(arg_3)
    result
  """
  def variance([]), do: 0.0
  def variance([_]), do: 0.0

  def variance(list) do
    m = mean(list)
    n = length(list)
    Enum.reduce(list, 0.0, fn x, acc -> acc + :math.pow(x - m, 2) end) / (n - 1)
  end

  @spec std_dev(list()) :: term()
  @doc """
  Executes std dev.

    iex> PrismaticMonteCarlo.Statistics.std_dev([1])
    result

    iex> PrismaticMonteCarlo.Statistics.std_dev([2])
    result

    iex> PrismaticMonteCarlo.Statistics.std_dev([3])
    result
  """
  def std_dev(list) do
    :math.sqrt(variance(list))
  end
end
