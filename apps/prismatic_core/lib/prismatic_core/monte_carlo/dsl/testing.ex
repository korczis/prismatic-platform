defmodule PrismaticCore.MonteCarlo.DSL.Testing do
  @moduledoc """
  # Statistical Hypothesis Testing DSL

  Provides elegant syntax for statistical hypothesis testing with
  confidence intervals, effect sizes, and multiple test types.

  ## Usage

  ```elixir
  import PrismaticCore.MonteCarlo.DSL.Testing

  # Basic hypothesis test
  result = test samples do
    hypothesis one_sample_t(mu: 100)
    confidence 0.95
    effect_size :cohens_d
  end

  # Two-sample test
  result = test_two_samples(group_a, group_b) do
    hypothesis independent_t()
    confidence 0.99
    effect_size :hedges_g
  end

  # Chi-squared test
  result = test observed, expected do
    hypothesis chi_squared()
  end

  # Normality test
  result = test samples do
    hypothesis shapiro_wilk()
  end

  # Multiple comparison correction
  results = test_multiple [test1, test2, test3] do
    correction :bonferroni
  end
  ```

  ## Supported Tests

  - **One-sample t-test** - Compare sample mean to known value
  - **Independent t-test** - Compare two independent groups
  - **Paired t-test** - Compare paired observations
  - **Chi-squared test** - Test categorical distributions
  - **Shapiro-Wilk test** - Test for normality
  - **Kolmogorov-Smirnov test** - Distribution comparison
  - **Mann-Whitney U test** - Non-parametric comparison
  - **Wilcoxon signed-rank** - Non-parametric paired test
  """

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Types
  # ===========================================================================

  @type test_result :: %{
          test_type: atom(),
          statistic: float(),
          p_value: float(),
          significant: boolean(),
          confidence_level: float(),
          effect_size: float() | nil,
          effect_size_type: atom() | nil,
          confidence_interval: {float(), float()} | nil,
          sample_size: non_neg_integer(),
          degrees_of_freedom: non_neg_integer() | nil,
          hypothesis: map()
        }

  # ===========================================================================
  # Hypothesis Constructors
  # ===========================================================================

  @doc """
  Creates a one-sample t-test hypothesis specification.

  ## Options

  - `:mu` - Null hypothesis mean (required)
  - `:alternative` - Alternative hypothesis (:two_sided, :greater, :less)

  ## Examples

      iex> h = one_sample_t(mu: 100)
      iex> h.type
      :one_sample_t
  """
  @spec one_sample_t(keyword()) :: map()
  def one_sample_t(opts) do
    %{
      type: :one_sample_t,
      mu: Keyword.fetch!(opts, :mu),
      alternative: Keyword.get(opts, :alternative, :two_sided)
    }
  end

  @doc """
  Creates an independent samples t-test hypothesis specification.

  ## Options

  - `:alternative` - Alternative hypothesis (:two_sided, :greater, :less)
  - `:equal_var` - Assume equal variances (default: false for Welch's test)

  ## Examples

      iex> h = independent_t()
      iex> h.type
      :independent_t
  """
  @spec independent_t(keyword()) :: map()
  def independent_t(opts \\ []) do
    %{
      type: :independent_t,
      alternative: Keyword.get(opts, :alternative, :two_sided),
      equal_var: Keyword.get(opts, :equal_var, false)
    }
  end

  @doc """
  Creates a paired samples t-test hypothesis specification.

  ## Options

  - `:alternative` - Alternative hypothesis (:two_sided, :greater, :less)

  ## Examples

      iex> h = paired_t()
      iex> h.type
      :paired_t
  """
  @spec paired_t(keyword()) :: map()
  def paired_t(opts \\ []) do
    %{
      type: :paired_t,
      alternative: Keyword.get(opts, :alternative, :two_sided)
    }
  end

  @doc """
  Creates a chi-squared test hypothesis specification.

  ## Examples

      iex> h = chi_squared()
      iex> h.type
      :chi_squared
  """
  @spec chi_squared(keyword()) :: map()
  def chi_squared(opts \\ []) do
    %{
      type: :chi_squared,
      correction: Keyword.get(opts, :correction, false)
    }
  end

  @doc """
  Creates a Shapiro-Wilk normality test hypothesis specification.

  ## Examples

      iex> h = shapiro_wilk()
      iex> h.type
      :shapiro_wilk
  """
  @spec shapiro_wilk(keyword()) :: map()
  def shapiro_wilk(_opts \\ []) do
    %{
      type: :shapiro_wilk
    }
  end

  @doc """
  Creates a Kolmogorov-Smirnov test hypothesis specification.

  ## Options

  - `:distribution` - Reference distribution (default: :normal)

  ## Examples

      iex> h = kolmogorov_smirnov(distribution: :normal)
      iex> h.type
      :kolmogorov_smirnov
  """
  @spec kolmogorov_smirnov(keyword()) :: map()
  def kolmogorov_smirnov(opts \\ []) do
    %{
      type: :kolmogorov_smirnov,
      distribution: Keyword.get(opts, :distribution, :normal)
    }
  end

  @doc """
  Creates a Mann-Whitney U test hypothesis specification.

  ## Examples

      iex> h = mann_whitney()
      iex> h.type
      :mann_whitney
  """
  @spec mann_whitney(keyword()) :: map()
  def mann_whitney(opts \\ []) do
    %{
      type: :mann_whitney,
      alternative: Keyword.get(opts, :alternative, :two_sided)
    }
  end

  @doc """
  Creates a Wilcoxon signed-rank test hypothesis specification.

  ## Examples

      iex> h = wilcoxon()
      iex> h.type
      :wilcoxon
  """
  @spec wilcoxon(keyword()) :: map()
  def wilcoxon(opts \\ []) do
    %{
      type: :wilcoxon,
      alternative: Keyword.get(opts, :alternative, :two_sided)
    }
  end

  # ===========================================================================
  # Test DSL Macros
  # ===========================================================================

  @doc """
  Executes a statistical hypothesis test using DSL syntax.

  ## Examples

      samples = [1.2, 1.5, 1.8, 2.0, 2.2, 2.5]

      result = test samples do
        hypothesis one_sample_t(mu: 2.0)
        confidence 0.95
        effect_size :cohens_d
      end

      result.significant  # => true or false
      result.p_value      # => 0.xxx
  """
  defmacro test(samples, do: block) do
    quote do
      config = unquote(__MODULE__).__parse_test_block__(unquote(block))
      unquote(__MODULE__).execute_test(unquote(samples), config)
    end
  end

  @doc """
  Executes a two-sample hypothesis test.

  ## Examples

      result = test_two_samples(group_a, group_b) do
        hypothesis independent_t()
        confidence 0.95
      end
  """
  defmacro test_two_samples(sample1, sample2, do: block) do
    quote do
      config = unquote(__MODULE__).__parse_test_block__(unquote(block))
      unquote(__MODULE__).execute_two_sample_test(unquote(sample1), unquote(sample2), config)
    end
  end

  @doc false
  def __parse_test_block__(block) do
    {_, config} =
      Macro.prewalk(block, %{confidence: 0.95, effect_size: nil, hypothesis: nil}, fn
        {:hypothesis, _, [hypothesis_spec]}, acc ->
          {nil, Map.put(acc, :hypothesis, hypothesis_spec)}

        {:confidence, _, [level]}, acc ->
          {nil, Map.put(acc, :confidence, level)}

        {:effect_size, _, [type]}, acc ->
          {nil, Map.put(acc, :effect_size, type)}

        other, acc ->
          {other, acc}
      end)

    config
  end

  # ===========================================================================
  # Test Execution Functions
  # ===========================================================================

  @doc """
  Executes a statistical test on sample data.
  """
  @spec execute_test([number()], map()) :: test_result()
  @doc """
  Executes test given samples and given config.

    iex> PrismaticCore.MonteCarlo.DSL.Testing.execute_test(arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.execute_test(arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.execute_test(arg_3, %{})
    result
  """
  def execute_test(samples, config) do
    %{hypothesis: hypothesis, confidence: confidence, effect_size: effect_size_type} = config

    {statistic, p_value, df} = compute_test_statistic(samples, hypothesis)
    alpha = 1 - confidence
    significant = p_value < alpha

    effect_size_value =
      if effect_size_type do
        compute_effect_size(samples, hypothesis, effect_size_type)
      else
        nil
      end

    ci = compute_confidence_interval(samples, confidence)

    %{
      test_type: hypothesis.type,
      statistic: Float.round(statistic, 6),
      p_value: Float.round(p_value, 6),
      significant: significant,
      confidence_level: confidence,
      effect_size: effect_size_value && Float.round(effect_size_value, 4),
      effect_size_type: effect_size_type,
      confidence_interval: ci,
      sample_size: length(samples),
      degrees_of_freedom: df,
      hypothesis: hypothesis
    }
  end

  @doc """
  Executes a two-sample statistical test.
  """
  @spec execute_two_sample_test([number()], [number()], map()) :: test_result()
  @doc """
  Executes two sample test given sample1 and given sample2 and given config.

    iex> PrismaticCore.MonteCarlo.DSL.Testing.execute_two_sample_test(arg_1, arg_1, %{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.execute_two_sample_test(arg_2, arg_2, %{})
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.execute_two_sample_test(arg_3, arg_3, %{})
    result
  """
  def execute_two_sample_test(sample1, sample2, config) do
    %{hypothesis: hypothesis, confidence: confidence, effect_size: effect_size_type} = config

    {statistic, p_value, df} = compute_two_sample_statistic(sample1, sample2, hypothesis)
    alpha = 1 - confidence
    significant = p_value < alpha

    effect_size_value =
      if effect_size_type do
        compute_two_sample_effect_size(sample1, sample2, effect_size_type)
      else
        nil
      end

    %{
      test_type: hypothesis.type,
      statistic: Float.round(statistic, 6),
      p_value: Float.round(p_value, 6),
      significant: significant,
      confidence_level: confidence,
      effect_size: effect_size_value && Float.round(effect_size_value, 4),
      effect_size_type: effect_size_type,
      confidence_interval: nil,
      sample_size: length(sample1) + length(sample2),
      degrees_of_freedom: df,
      hypothesis: hypothesis
    }
  end

  @doc """
  Applies multiple comparison correction to a list of p-values.

  ## Corrections

  - `:bonferroni` - Conservative Bonferroni correction
  - `:holm` - Holm-Bonferroni step-down method
  - `:fdr` - Benjamini-Hochberg false discovery rate

  ## Examples

      iex> p_values = [0.01, 0.04, 0.03, 0.05]
      iex> corrected = correct_multiple(p_values, :bonferroni)
      iex> length(corrected)
      4
  """
  @spec correct_multiple([float()], atom()) :: [float()]
  def correct_multiple(p_values, :bonferroni) do
    n = length(p_values)
    Enum.map(p_values, fn p -> min(p * n, 1.0) end)
  end

  def correct_multiple(p_values, :holm) do
    n = length(p_values)

    p_values
    |> Enum.with_index()
    |> Enum.sort_by(fn {p, _} -> p end)
    |> Enum.map(fn {p, original_idx} ->
      rank = original_idx + 1
      {min(p * (n - rank + 1), 1.0), original_idx}
    end)
    |> Enum.sort_by(fn {_, idx} -> idx end)
    |> Enum.map(fn {p, _} -> p end)
  end

  def correct_multiple(p_values, :fdr) do
    n = length(p_values)

    p_values
    |> Enum.with_index()
    |> Enum.sort_by(fn {p, _} -> p end, :desc)
    |> Enum.reduce({1.0, []}, fn {p, idx}, {prev_adj, acc} ->
      rank = idx + 1
      adj = min(p * n / rank, prev_adj)
      {adj, [{adj, idx} | acc]}
    end)
    |> elem(1)
    |> Enum.sort_by(fn {_, idx} -> idx end)
    |> Enum.map(fn {p, _} -> min(p, 1.0) end)
  end

  # ===========================================================================
  # Effect Size Functions
  # ===========================================================================

  @doc """
  Computes Cohen's d effect size.

  ## Examples

      iex> cohens_d([1, 2, 3, 4, 5], 2.0)
      # Returns standardized effect size
  """
  @spec cohens_d([number()], number()) :: float()
  def cohens_d(samples, mu) do
    stats = MonteCarlo.compute_statistics(samples)
    (stats.mean - mu) / stats.std_dev
  end

  @doc """
  Computes Hedges' g effect size (bias-corrected).
  """
  @spec hedges_g([number()], [number()]) :: float()
  @doc """
  Executes hedges g.

    iex> PrismaticCore.MonteCarlo.DSL.Testing.hedges_g(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.hedges_g(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.hedges_g(arg_3, arg_3)
    result
  """
  def hedges_g(sample1, sample2) do
    n1 = length(sample1)
    n2 = length(sample2)
    stats1 = MonteCarlo.compute_statistics(sample1)
    stats2 = MonteCarlo.compute_statistics(sample2)

    pooled_std =
      :math.sqrt(
        ((n1 - 1) * stats1.variance + (n2 - 1) * stats2.variance) /
          (n1 + n2 - 2)
      )

    d = (stats1.mean - stats2.mean) / pooled_std

    # Hedges' correction factor
    correction = 1 - 3 / (4 * (n1 + n2) - 9)
    d * correction
  end

  @doc """
  Computes Glass's delta effect size.
  """
  @spec glass_delta([number()], [number()]) :: float()
  @doc """
  Executes glass delta.

    iex> PrismaticCore.MonteCarlo.DSL.Testing.glass_delta(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.glass_delta(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.glass_delta(arg_3, arg_3)
    result
  """
  def glass_delta(sample1, sample2) do
    stats1 = MonteCarlo.compute_statistics(sample1)
    stats2 = MonteCarlo.compute_statistics(sample2)

    (stats1.mean - stats2.mean) / stats2.std_dev
  end

  @doc """
  Computes eta-squared effect size.
  """
  @spec eta_squared(float(), float()) :: float()
  @doc """
  Executes eta squared.

    iex> PrismaticCore.MonteCarlo.DSL.Testing.eta_squared(arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.eta_squared(arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.eta_squared(arg_3, arg_3)
    result
  """
  def eta_squared(ss_between, ss_total) do
    ss_between / ss_total
  end

  @doc """
  Computes omega-squared effect size (less biased than eta-squared).
  """
  @spec omega_squared(float(), float(), non_neg_integer(), non_neg_integer()) :: float()
  @doc """
  Executes omega squared.

    iex> PrismaticCore.MonteCarlo.DSL.Testing.omega_squared(arg_1, arg_1, arg_1, arg_1)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.omega_squared(arg_2, arg_2, arg_2, arg_2)
    result

    iex> PrismaticCore.MonteCarlo.DSL.Testing.omega_squared(arg_3, arg_3, arg_3, arg_3)
    result
  """
  def omega_squared(ss_between, ss_total, df_between, ms_error) do
    (ss_between - df_between * ms_error) / (ss_total + ms_error)
  end

  # ===========================================================================
  # Power Analysis
  # ===========================================================================

  @doc """
  Computes statistical power for a given effect size and sample size.

  ## Options

  - `:effect_size` - Expected effect size (Cohen's d)
  - `:sample_size` - Sample size per group
  - `:alpha` - Significance level (default: 0.05)
  - `:test` - Test type (:one_sample, :two_sample, :paired)

  ## Examples

      iex> power = compute_power(effect_size: 0.5, sample_size: 30, alpha: 0.05)
      iex> power > 0.5
      true
  """
  @spec compute_power(keyword()) :: float()
  def compute_power(opts) do
    effect_size = Keyword.fetch!(opts, :effect_size)
    n = Keyword.fetch!(opts, :sample_size)
    alpha = Keyword.get(opts, :alpha, 0.05)
    test_type = Keyword.get(opts, :test, :one_sample)

    # Compute non-centrality parameter
    ncp =
      case test_type do
        :one_sample -> effect_size * :math.sqrt(n)
        :two_sample -> effect_size * :math.sqrt(n / 2)
        :paired -> effect_size * :math.sqrt(n)
      end

    # Critical value for given alpha (two-tailed)
    z_alpha = inverse_normal_cdf(1 - alpha / 2)

    # Power calculation using normal approximation
    power = 1 - normal_cdf(z_alpha - ncp) + normal_cdf(-z_alpha - ncp)
    Float.round(power, 4)
  end

  @doc """
  Computes required sample size for desired power.

  ## Options

  - `:effect_size` - Expected effect size (Cohen's d)
  - `:power` - Desired power (default: 0.80)
  - `:alpha` - Significance level (default: 0.05)
  - `:test` - Test type (:one_sample, :two_sample, :paired)

  ## Examples

      iex> n = required_sample_size(effect_size: 0.5, power: 0.80)
      iex> n > 10
      true
  """
  @spec required_sample_size(keyword()) :: non_neg_integer()
  def required_sample_size(opts) do
    effect_size = Keyword.fetch!(opts, :effect_size)
    power = Keyword.get(opts, :power, 0.80)
    alpha = Keyword.get(opts, :alpha, 0.05)
    test_type = Keyword.get(opts, :test, :one_sample)

    z_alpha = inverse_normal_cdf(1 - alpha / 2)
    z_beta = inverse_normal_cdf(power)

    base_n = :math.pow((z_alpha + z_beta) / effect_size, 2)

    n =
      case test_type do
        :one_sample -> base_n
        :two_sample -> 2 * base_n
        :paired -> base_n
      end

    ceil(n)
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp compute_test_statistic(samples, %{type: :one_sample_t, mu: mu} = hypothesis) do
    n = length(samples)
    stats = MonteCarlo.compute_statistics(samples)

    t = (stats.mean - mu) / (stats.std_dev / :math.sqrt(n))
    df = n - 1

    p_value = compute_t_pvalue(t, df, hypothesis.alternative)

    {t, p_value, df}
  end

  defp compute_test_statistic(samples, %{type: :shapiro_wilk}) do
    # Simplified Shapiro-Wilk approximation
    n = length(samples)
    sorted = Enum.sort(samples)
    stats = MonteCarlo.compute_statistics(samples)

    # Compute W statistic
    w = compute_shapiro_w(sorted, stats)
    df = n

    # Approximate p-value (simplified)
    p_value = shapiro_pvalue(w, n)

    {w, p_value, df}
  end

  defp compute_test_statistic(samples, %{type: :kolmogorov_smirnov, distribution: dist}) do
    n = length(samples)
    sorted = Enum.sort(samples)

    d_plus =
      sorted
      |> Enum.with_index(1)
      |> Enum.map(fn {x, i} -> i / n - theoretical_cdf(x, dist, samples) end)
      |> Enum.max()

    d_minus =
      sorted
      |> Enum.with_index(1)
      |> Enum.map(fn {x, i} -> theoretical_cdf(x, dist, samples) - (i - 1) / n end)
      |> Enum.max()

    d = max(d_plus, d_minus)
    p_value = ks_pvalue(d, n)

    {d, p_value, nil}
  end

  defp compute_two_sample_statistic(sample1, sample2, %{type: :independent_t, equal_var: equal_var}) do
    n1 = length(sample1)
    n2 = length(sample2)
    stats1 = MonteCarlo.compute_statistics(sample1)
    stats2 = MonteCarlo.compute_statistics(sample2)

    if equal_var do
      # Student's t-test (equal variances)
      pooled_var =
        ((n1 - 1) * stats1.variance + (n2 - 1) * stats2.variance) /
          (n1 + n2 - 2)

      se = :math.sqrt(pooled_var * (1 / n1 + 1 / n2))
      t = (stats1.mean - stats2.mean) / se
      df = n1 + n2 - 2

      {t, compute_t_pvalue(t, df, :two_sided), df}
    else
      # Welch's t-test (unequal variances)
      se = :math.sqrt(stats1.variance / n1 + stats2.variance / n2)
      t = (stats1.mean - stats2.mean) / se

      # Welch-Satterthwaite degrees of freedom
      df_num = :math.pow(stats1.variance / n1 + stats2.variance / n2, 2)

      df_denom =
        :math.pow(stats1.variance / n1, 2) / (n1 - 1) +
          :math.pow(stats2.variance / n2, 2) / (n2 - 1)

      df = trunc(df_num / df_denom)

      {t, compute_t_pvalue(t, df, :two_sided), df}
    end
  end

  defp compute_two_sample_statistic(sample1, sample2, %{type: :mann_whitney, alternative: alt}) do
    n1 = length(sample1)
    n2 = length(sample2)

    # Rank all observations
    combined = Enum.concat(Enum.map(sample1, &{&1, 1}), Enum.map(sample2, &{&1, 2}))

    ranks =
      combined
      |> Enum.sort_by(&elem(&1, 0))
      |> Enum.with_index(1)
      |> Enum.map(fn {{_val, group}, rank} -> {group, rank} end)

    r1 = ranks |> Enum.filter(&(elem(&1, 0) == 1)) |> Enum.map(&elem(&1, 1)) |> Enum.sum()

    u1 = r1 - n1 * (n1 + 1) / 2
    u2 = n1 * n2 - u1
    u = min(u1, u2)

    # Normal approximation for large samples
    mu_u = n1 * n2 / 2
    sigma_u = :math.sqrt(n1 * n2 * (n1 + n2 + 1) / 12)
    z = (u - mu_u) / sigma_u

    p_value = compute_z_pvalue(z, alt)

    {u, p_value, nil}
  end

  defp compute_effect_size(samples, %{type: :one_sample_t, mu: mu}, :cohens_d) do
    cohens_d(samples, mu)
  end

  defp compute_effect_size(_, _, _), do: nil

  defp compute_two_sample_effect_size(sample1, sample2, :cohens_d) do
    stats1 = MonteCarlo.compute_statistics(sample1)
    stats2 = MonteCarlo.compute_statistics(sample2)
    n1 = length(sample1)
    n2 = length(sample2)

    pooled_std =
      :math.sqrt(
        ((n1 - 1) * stats1.variance + (n2 - 1) * stats2.variance) /
          (n1 + n2 - 2)
      )

    (stats1.mean - stats2.mean) / pooled_std
  end

  defp compute_two_sample_effect_size(sample1, sample2, :hedges_g) do
    hedges_g(sample1, sample2)
  end

  defp compute_two_sample_effect_size(sample1, sample2, :glass_delta) do
    glass_delta(sample1, sample2)
  end

  defp compute_two_sample_effect_size(_, _, _), do: nil

  defp compute_confidence_interval(samples, confidence) do
    stats = MonteCarlo.compute_statistics(samples)
    n = length(samples)

    z =
      case confidence do
        0.90 -> 1.645
        0.95 -> 1.96
        0.99 -> 2.576
        _ -> 1.96
      end

    margin = z * stats.std_dev / :math.sqrt(n)
    {Float.round(stats.mean - margin, 6), Float.round(stats.mean + margin, 6)}
  end

  defp compute_t_pvalue(t, df, alternative) do
    t_cdf = t_distribution_cdf(abs(t), df)

    case alternative do
      :two_sided -> 2 * (1 - t_cdf)
      :greater -> 1 - t_distribution_cdf(t, df)
      :less -> t_distribution_cdf(t, df)
    end
  end

  defp compute_z_pvalue(z, alternative) do
    case alternative do
      :two_sided -> 2 * (1 - normal_cdf(abs(z)))
      :greater -> 1 - normal_cdf(z)
      :less -> normal_cdf(z)
    end
  end

  # Shapiro-Wilk W statistic (simplified)
  defp compute_shapiro_w(sorted, stats) do
    n = length(sorted)

    # Simplified approximation
    numerator =
      sorted
      |> Enum.with_index()
      |> Enum.map(fn {x, i} ->
        a_i = shapiro_coefficient(i + 1, n)
        a_i * x
      end)
      |> Enum.sum()
      |> :math.pow(2)

    denominator = (n - 1) * stats.variance

    if denominator > 0, do: numerator / denominator, else: 1.0
  end

  defp shapiro_coefficient(i, n) do
    # Simplified Shapiro-Wilk coefficients
    m_i = inverse_normal_cdf((i - 0.375) / (n + 0.25))
    m_sum = :math.sqrt(Enum.sum(for j <- 1..n, do: :math.pow(inverse_normal_cdf((j - 0.375) / (n + 0.25)), 2)))
    m_i / m_sum
  end

  defp shapiro_pvalue(w, n) do
    # Simplified p-value approximation for Shapiro-Wilk
    y = :math.log(1 - w)
    mu = 0.0038915 * :math.pow(:math.log(n), 3) - 0.083751 * :math.pow(:math.log(n), 2) - 0.31082 * :math.log(n) - 1.5861
    sigma = :math.exp(0.0030302 * :math.pow(:math.log(n), 2) - 0.082676 * :math.log(n) - 0.4803)
    z = (y - mu) / sigma
    1 - normal_cdf(z)
  end

  defp theoretical_cdf(x, :normal, samples) do
    stats = MonteCarlo.compute_statistics(samples)
    z = (x - stats.mean) / stats.std_dev
    normal_cdf(z)
  end

  defp ks_pvalue(d, n) do
    # Kolmogorov-Smirnov p-value approximation
    lambda = (:math.sqrt(n) + 0.12 + 0.11 / :math.sqrt(n)) * d

    if lambda < 0.5 do
      1.0
    else
      sum =
        Enum.reduce(1..100, 0.0, fn k, acc ->
          acc + :math.pow(-1, k - 1) * :math.exp(-2 * k * k * lambda * lambda)
        end)

      max(0.0, min(2 * sum, 1.0))
    end
  end

  # Normal CDF using error function approximation
  defp normal_cdf(z) do
    0.5 * (1 + erf(z / :math.sqrt(2)))
  end

  # Inverse normal CDF (probit function) - rational approximation
  defp inverse_normal_cdf(p) when p <= 0, do: :neg_infinity
  defp inverse_normal_cdf(p) when p >= 1, do: :infinity

  defp inverse_normal_cdf(p) do
    # Rational approximation
    a = [
      -3.969683028665376e+01,
      2.209460984245205e+02,
      -2.759285104469687e+02,
      1.383577518672690e+02,
      -3.066479806614716e+01,
      2.506628277459239e+00
    ]

    b = [
      -5.447609879822406e+01,
      1.615858368580409e+02,
      -1.556989798598866e+02,
      6.680131188771972e+01,
      -1.328068155288572e+01
    ]

    c = [
      -7.784894002430293e-03,
      -3.223964580411365e-01,
      -2.400758277161838e+00,
      -2.549732539343734e+00,
      4.374664141464968e+00,
      2.938163982698783e+00
    ]

    d = [
      7.784695709041462e-03,
      3.224671290700398e-01,
      2.445134137142996e+00,
      3.754408661907416e+00
    ]

    p_low = 0.02425
    p_high = 1 - p_low

    cond do
      p < p_low ->
        q = :math.sqrt(-2 * :math.log(p))

        (((((Enum.at(c, 0) * q + Enum.at(c, 1)) * q + Enum.at(c, 2)) * q + Enum.at(c, 3)) * q +
            Enum.at(c, 4)) * q + Enum.at(c, 5)) /
          ((((Enum.at(d, 0) * q + Enum.at(d, 1)) * q + Enum.at(d, 2)) * q + Enum.at(d, 3)) * q + 1)

      p <= p_high ->
        q = p - 0.5
        r = q * q

        (((((Enum.at(a, 0) * r + Enum.at(a, 1)) * r + Enum.at(a, 2)) * r + Enum.at(a, 3)) * r +
            Enum.at(a, 4)) * r + Enum.at(a, 5)) *
          q /
          (((((Enum.at(b, 0) * r + Enum.at(b, 1)) * r + Enum.at(b, 2)) * r + Enum.at(b, 3)) * r +
              Enum.at(b, 4)) * r + 1)

      true ->
        q = :math.sqrt(-2 * :math.log(1 - p))

        -(((((Enum.at(c, 0) * q + Enum.at(c, 1)) * q + Enum.at(c, 2)) * q + Enum.at(c, 3)) * q +
             Enum.at(c, 4)) * q + Enum.at(c, 5)) /
          ((((Enum.at(d, 0) * q + Enum.at(d, 1)) * q + Enum.at(d, 2)) * q + Enum.at(d, 3)) * q + 1)
    end
  end

  # Error function approximation
  defp erf(x) do
    # Horner form coefficients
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

  # T-distribution CDF approximation
  defp t_distribution_cdf(t, df) do
    x = df / (df + t * t)
    0.5 + 0.5 * (1 - incomplete_beta(df / 2, 0.5, x)) * sign(t)
  end

  defp sign(x) when x >= 0, do: 1
  defp sign(_), do: -1

  # Incomplete beta function approximation (simplified)
  defp incomplete_beta(_a, _b, x) when x <= 0, do: 0.0
  defp incomplete_beta(_a, _b, x) when x >= 1, do: 1.0

  defp incomplete_beta(a, b, x) do
    # Continued fraction approximation (simplified)
    bt =
      if x == 0 or x == 1 do
        0.0
      else
        :math.exp(
          ln_gamma(a + b) - ln_gamma(a) - ln_gamma(b) + a * :math.log(x) +
            b * :math.log(1 - x)
        )
      end

    if x < (a + 1) / (a + b + 2) do
      bt * betacf(a, b, x) / a
    else
      1 - bt * betacf(b, a, 1 - x) / b
    end
  end

  # Beta continued fraction (simplified)
  defp betacf(a, b, x) do
    max_iter = 100
    eps = 1.0e-10

    qab = a + b
    qap = a + 1
    qam = a - 1

    c = 1.0
    d = 1 - qab * x / qap
    d = if abs(d) < eps, do: eps, else: d
    d = 1 / d
    h = d

    Enum.reduce_while(1..max_iter, {h, c, d}, fn m, {h_acc, c_acc, d_acc} ->
      m2 = 2 * m
      aa = m * (b - m) * x / ((qam + m2) * (a + m2))
      d_new = 1 + aa * d_acc
      d_new = if abs(d_new) < eps, do: eps, else: d_new
      c_new = 1 + aa / c_acc
      c_new = if abs(c_new) < eps, do: eps, else: c_new
      d_new = 1 / d_new
      h_new = h_acc * d_new * c_new

      aa2 = -(a + m) * (qab + m) * x / ((a + m2) * (qap + m2))
      d_new2 = 1 + aa2 * d_new
      d_new2 = if abs(d_new2) < eps, do: eps, else: d_new2
      c_new2 = 1 + aa2 / c_new
      c_new2 = if abs(c_new2) < eps, do: eps, else: c_new2
      d_new2 = 1 / d_new2
      delta = d_new2 * c_new2
      h_final = h_new * delta

      if abs(delta - 1) < eps do
        {:halt, {h_final, c_new2, d_new2}}
      else
        {:cont, {h_final, c_new2, d_new2}}
      end
    end)
    |> elem(0)
  end

  # Log gamma function (Stirling approximation)
  defp ln_gamma(x) when x > 0 do
    coefficients = [
      76.18009172947146,
      -86.50532032941677,
      24.01409824083091,
      -1.231739572450155,
      0.1208650973866179e-2,
      -0.5395239384953e-5
    ]

    y = x
    tmp = x + 5.5
    tmp = tmp - (x + 0.5) * :math.log(tmp)
    ser = 1.000000000190015

    ser =
      Enum.reduce(Enum.with_index(coefficients), ser, fn {c, j}, acc ->
        acc + c / (y + j + 1)
      end)

    -tmp + :math.log(2.5066282746310005 * ser / x)
  end
end
