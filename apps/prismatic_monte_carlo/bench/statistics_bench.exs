# Prismatic Monte Carlo - Statistics Benchmark Suite
#
# Comprehensive benchmarks for statistical computations on distributions.
# Run with: mix run apps/prismatic_monte_carlo/bench/statistics_bench.exs
#
# This benchmark suite tests:
# - PDF (Probability Density Function) computation
# - CDF (Cumulative Distribution Function) computation
# - Quantile (Inverse CDF) computation
# - Mean, Variance, and Moment computations
# - Statistical properties (skewness, kurtosis, entropy)
# - Memory profiling for statistical operations
#
# All 25 distributions are tested for statistical function performance.

# Ensure Benchee is available
unless Code.ensure_loaded?(Benchee) do
  Mix.install([{:benchee, "~> 1.0"}, {:benchee_html, "~> 1.0"}])
end

alias PrismaticMonteCarlo.Distributions.{
  Bernoulli,
  Beta,
  Binomial,
  Cauchy,
  ChiSquared,
  Dirichlet,
  Exponential,
  FDistribution,
  Gamma,
  Geometric,
  Gumbel,
  Hypergeometric,
  Laplace,
  LogNormal,
  Multinomial,
  NegativeBinomial,
  Normal,
  Pareto,
  Poisson,
  StudentT,
  Triangular,
  Uniform,
  VonMises,
  Weibull,
  Zipf
}

IO.puts("""

================================================================================
           PRISMATIC MONTE CARLO - STATISTICS BENCHMARK SUITE
================================================================================

Testing statistical function performance for all 25 distributions.

Benchmark Categories:
  1. PDF Computation Performance
  2. CDF Computation Performance
  3. Quantile (Inverse CDF) Performance
  4. Mean and Variance Computation
  5. Higher Moments (Skewness, Kurtosis)
  6. Entropy Computation
  7. Batch Statistical Computations
  8. Numerical Stability Tests

================================================================================
""")

# ===========================================================================
# Distribution Setup
# ===========================================================================

IO.puts("Setting up distribution instances...\n")

# Continuous distributions
normal = Normal.new(0.0, 1.0)
uniform = Uniform.new(0.0, 1.0)
exponential = Exponential.new(1.0)
gamma = Gamma.new(2.0, 1.0)
beta = Beta.new(2.0, 5.0)
log_normal = LogNormal.new(0.0, 1.0)
weibull = Weibull.new(2.0, 1.0)
cauchy = Cauchy.new(0.0, 1.0)
pareto = Pareto.new(1.0, 2.0)
chi_squared = ChiSquared.new(4)
student_t = StudentT.new(5.0)
f_dist = FDistribution.new(5, 10)
triangular = Triangular.new(0.0, 1.0, 0.5)
laplace = Laplace.new(0.0, 1.0)
gumbel = Gumbel.new(0.0, 1.0)
von_mises = VonMises.new(0.0, 2.0)

# Discrete distributions
bernoulli = Bernoulli.new(0.5)
binomial = Binomial.new(20, 0.5)
poisson = Poisson.new(5.0)
geometric = Geometric.new(0.3)
neg_binomial = NegativeBinomial.new(5, 0.4)
hypergeometric = Hypergeometric.new(50, 20, 10)

# Multivariate/Special distributions
multinomial = Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5])
dirichlet = Dirichlet.new(alpha: [1.0, 2.0, 3.0])
zipf = Zipf.new(1.5, 100)

IO.puts("All 25 distributions initialized.\n")

# ===========================================================================
# BENCHMARK 1: PDF Computation Performance
# ===========================================================================

IO.puts("""
================================================================================
BENCHMARK 1: PDF Computation Performance
================================================================================

Testing Probability Density Function computation for all distributions.

""")

Benchee.run(
  %{
    # Continuous distributions
    "Normal.pdf" => fn -> Normal.pdf(normal, 0.5) end,
    "Uniform.pdf" => fn -> Uniform.pdf(uniform, 0.5) end,
    "Exponential.pdf" => fn -> Exponential.pdf(exponential, 0.5) end,
    "Gamma.pdf" => fn -> Gamma.pdf(gamma, 1.0) end,
    "Beta.pdf" => fn -> Beta.pdf(beta, 0.3) end,
    "LogNormal.pdf" => fn -> LogNormal.pdf(log_normal, 1.0) end,
    "Weibull.pdf" => fn -> Weibull.pdf(weibull, 0.5) end,
    "Cauchy.pdf" => fn -> Cauchy.pdf(cauchy, 0.5) end,
    "Pareto.pdf" => fn -> Pareto.pdf(pareto, 2.0) end,
    "ChiSquared.pdf" => fn -> ChiSquared.pdf(chi_squared, 3.0) end,
    "StudentT.pdf" => fn -> StudentT.pdf(student_t, 1.0) end,
    "FDistribution.pdf" => fn -> FDistribution.pdf(f_dist, 1.0) end,
    "Triangular.pdf" => fn -> Triangular.pdf(triangular, 0.5) end,
    "Laplace.pdf" => fn -> Laplace.pdf(laplace, 0.5) end,
    "Gumbel.pdf" => fn -> Gumbel.pdf(gumbel, 0.5) end,
    "VonMises.pdf" => fn -> VonMises.pdf(von_mises, 0.5) end,
    # Discrete distributions (PMF)
    "Bernoulli.pmf" => fn -> Bernoulli.pmf(bernoulli, 1) end,
    "Binomial.pmf" => fn -> Binomial.pmf(binomial, 10) end,
    "Poisson.pmf" => fn -> Poisson.pmf(poisson, 5) end,
    "Geometric.pmf" => fn -> Geometric.pmf(geometric, 3) end,
    "NegBinomial.pmf" => fn -> NegativeBinomial.pmf(neg_binomial, 10) end,
    "Hypergeom.pmf" => fn -> Hypergeometric.pmf(hypergeometric, 5) end,
    # Multivariate
    "Multinomial.pmf" => fn -> Multinomial.pmf(multinomial, [2, 3, 5]) end,
    "Dirichlet.pdf" => fn -> Dirichlet.pdf(dirichlet, [0.2, 0.3, 0.5]) end,
    "Zipf.pmf" => fn -> Zipf.pmf(zipf, 5) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 2: CDF Computation Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 2: CDF Computation Performance
================================================================================

Testing Cumulative Distribution Function computation for all distributions.

""")

Benchee.run(
  %{
    # Continuous distributions
    "Normal.cdf" => fn -> Normal.cdf(normal, 0.5) end,
    "Uniform.cdf" => fn -> Uniform.cdf(uniform, 0.5) end,
    "Exponential.cdf" => fn -> Exponential.cdf(exponential, 0.5) end,
    "Gamma.cdf" => fn -> Gamma.cdf(gamma, 1.0) end,
    "Beta.cdf" => fn -> Beta.cdf(beta, 0.3) end,
    "LogNormal.cdf" => fn -> LogNormal.cdf(log_normal, 1.0) end,
    "Weibull.cdf" => fn -> Weibull.cdf(weibull, 0.5) end,
    "Cauchy.cdf" => fn -> Cauchy.cdf(cauchy, 0.5) end,
    "Pareto.cdf" => fn -> Pareto.cdf(pareto, 2.0) end,
    "ChiSquared.cdf" => fn -> ChiSquared.cdf(chi_squared, 3.0) end,
    "StudentT.cdf" => fn -> StudentT.cdf(student_t, 1.0) end,
    "FDistribution.cdf" => fn -> FDistribution.cdf(f_dist, 1.0) end,
    "Triangular.cdf" => fn -> Triangular.cdf(triangular, 0.5) end,
    "Laplace.cdf" => fn -> Laplace.cdf(laplace, 0.5) end,
    "Gumbel.cdf" => fn -> Gumbel.cdf(gumbel, 0.5) end,
    "VonMises.cdf" => fn -> VonMises.cdf(von_mises, 0.5) end,
    # Discrete distributions
    "Bernoulli.cdf" => fn -> Bernoulli.cdf(bernoulli, 1) end,
    "Binomial.cdf" => fn -> Binomial.cdf(binomial, 10) end,
    "Poisson.cdf" => fn -> Poisson.cdf(poisson, 5) end,
    "Geometric.cdf" => fn -> Geometric.cdf(geometric, 3) end,
    "NegBinomial.cdf" => fn -> NegativeBinomial.cdf(neg_binomial, 10) end,
    "Hypergeom.cdf" => fn -> Hypergeometric.cdf(hypergeometric, 5) end,
    # Zipf
    "Zipf.cdf" => fn -> Zipf.cdf(zipf, 5) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 3: Quantile (Inverse CDF) Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 3: Quantile (Inverse CDF) Performance
================================================================================

Testing quantile function computation for all distributions.
Note: Many quantiles require numerical methods (Newton-Raphson).

""")

Benchee.run(
  %{
    # Continuous distributions with closed-form quantiles
    "Normal.quantile" => fn -> Normal.quantile(normal, 0.75) end,
    "Uniform.quantile" => fn -> Uniform.quantile(uniform, 0.75) end,
    "Exponential.quantile" => fn -> Exponential.quantile(exponential, 0.75) end,
    "Cauchy.quantile" => fn -> Cauchy.quantile(cauchy, 0.75) end,
    "Pareto.quantile" => fn -> Pareto.quantile(pareto, 0.75) end,
    "Laplace.quantile" => fn -> Laplace.quantile(laplace, 0.75) end,
    "Gumbel.quantile" => fn -> Gumbel.quantile(gumbel, 0.75) end,
    "Weibull.quantile" => fn -> Weibull.quantile(weibull, 0.75) end,
    "LogNormal.quantile" => fn -> LogNormal.quantile(log_normal, 0.75) end,
    "Triangular.quantile" => fn -> Triangular.quantile(triangular, 0.75) end,
    # Continuous distributions requiring numerical methods
    "Gamma.quantile" => fn -> Gamma.quantile(gamma, 0.75) end,
    "Beta.quantile" => fn -> Beta.quantile(beta, 0.75) end,
    "ChiSquared.quantile" => fn -> ChiSquared.quantile(chi_squared, 0.75) end,
    "StudentT.quantile" => fn -> StudentT.quantile(student_t, 0.75) end,
    "FDistribution.quantile" => fn -> FDistribution.quantile(f_dist, 0.75) end,
    # Discrete distributions
    "Bernoulli.quantile" => fn -> Bernoulli.quantile(bernoulli, 0.75) end,
    "Binomial.quantile" => fn -> Binomial.quantile(binomial, 0.75) end,
    "Poisson.quantile" => fn -> Poisson.quantile(poisson, 0.75) end,
    "Geometric.quantile" => fn -> Geometric.quantile(geometric, 0.75) end,
    "NegBinomial.quantile" => fn -> NegativeBinomial.quantile(neg_binomial, 0.75) end,
    "Zipf.quantile" => fn -> Zipf.quantile(zipf, 0.75) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 4: Mean and Variance Computation
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 4: Mean and Variance Computation
================================================================================

Testing mean and variance computation for all distributions.
These are typically O(1) operations using formulas.

""")

Benchee.run(
  %{
    # Continuous distributions
    "Normal.mean" => fn -> Normal.mean(normal) end,
    "Normal.variance" => fn -> Normal.variance(normal) end,
    "Uniform.mean" => fn -> Uniform.mean(uniform) end,
    "Uniform.variance" => fn -> Uniform.variance(uniform) end,
    "Exponential.mean" => fn -> Exponential.mean(exponential) end,
    "Exponential.variance" => fn -> Exponential.variance(exponential) end,
    "Gamma.mean" => fn -> Gamma.mean(gamma) end,
    "Gamma.variance" => fn -> Gamma.variance(gamma) end,
    "Beta.mean" => fn -> Beta.mean(beta) end,
    "Beta.variance" => fn -> Beta.variance(beta) end,
    "LogNormal.mean" => fn -> LogNormal.mean(log_normal) end,
    "LogNormal.variance" => fn -> LogNormal.variance(log_normal) end,
    # Discrete distributions
    "Bernoulli.mean" => fn -> Bernoulli.mean(bernoulli) end,
    "Bernoulli.variance" => fn -> Bernoulli.variance(bernoulli) end,
    "Binomial.mean" => fn -> Binomial.mean(binomial) end,
    "Binomial.variance" => fn -> Binomial.variance(binomial) end,
    "Poisson.mean" => fn -> Poisson.mean(poisson) end,
    "Poisson.variance" => fn -> Poisson.variance(poisson) end,
    # Multivariate (returns vectors)
    "Multinomial.mean" => fn -> Multinomial.mean(multinomial) end,
    "Multinomial.variance" => fn -> Multinomial.variance(multinomial) end,
    "Dirichlet.mean" => fn -> Dirichlet.mean(dirichlet) end,
    "Dirichlet.variance" => fn -> Dirichlet.variance(dirichlet) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 5: Higher Moments (Skewness, Kurtosis)
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 5: Higher Moments (Skewness, Kurtosis)
================================================================================

Testing skewness and kurtosis computation.

""")

Benchee.run(
  %{
    "Normal.skewness" => fn -> Normal.skewness(normal) end,
    "Normal.kurtosis" => fn -> Normal.kurtosis(normal) end,
    "Uniform.skewness" => fn -> Uniform.skewness(uniform) end,
    "Uniform.kurtosis" => fn -> Uniform.kurtosis(uniform) end,
    "Exponential.skewness" => fn -> Exponential.skewness(exponential) end,
    "Exponential.kurtosis" => fn -> Exponential.kurtosis(exponential) end,
    "Gamma.skewness" => fn -> Gamma.skewness(gamma) end,
    "Gamma.kurtosis" => fn -> Gamma.kurtosis(gamma) end,
    "Beta.skewness" => fn -> Beta.skewness(beta) end,
    "Beta.kurtosis" => fn -> Beta.kurtosis(beta) end,
    "LogNormal.skewness" => fn -> LogNormal.skewness(log_normal) end,
    "LogNormal.kurtosis" => fn -> LogNormal.kurtosis(log_normal) end,
    "Bernoulli.skewness" => fn -> Bernoulli.skewness(bernoulli) end,
    "Bernoulli.kurtosis" => fn -> Bernoulli.kurtosis(bernoulli) end,
    "Poisson.skewness" => fn -> Poisson.skewness(poisson) end,
    "Poisson.kurtosis" => fn -> Poisson.kurtosis(poisson) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 6: Entropy Computation
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 6: Entropy Computation
================================================================================

Testing entropy computation for various distributions.

""")

Benchee.run(
  %{
    "Normal.entropy" => fn -> Normal.entropy(normal) end,
    "Uniform.entropy" => fn -> Uniform.entropy(uniform) end,
    "Exponential.entropy" => fn -> Exponential.entropy(exponential) end,
    "Gamma.entropy" => fn -> Gamma.entropy(gamma) end,
    "Beta.entropy" => fn -> Beta.entropy(beta) end,
    "LogNormal.entropy" => fn -> LogNormal.entropy(log_normal) end,
    "Cauchy.entropy" => fn -> Cauchy.entropy(cauchy) end,
    "Laplace.entropy" => fn -> Laplace.entropy(laplace) end,
    "Bernoulli.entropy" => fn -> Bernoulli.entropy(bernoulli) end,
    "Poisson.entropy" => fn -> Poisson.entropy(poisson) end,
    "Dirichlet.entropy" => fn -> Dirichlet.entropy(dirichlet) end,
    "Multinomial.entropy" => fn -> Multinomial.entropy(multinomial) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 7: Batch Statistical Computations
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 7: Batch Statistical Computations
================================================================================

Testing batch computation of PDF/CDF over multiple points.

""")

# Create test points
test_points = Enum.map(1..100, fn i -> i / 100 end)
discrete_points = Enum.to_list(0..20)

Benchee.run(
  %{
    "Normal.pdf batch (100 pts)" => fn ->
      Enum.map(test_points, &Normal.pdf(normal, &1))
    end,
    "Normal.cdf batch (100 pts)" => fn ->
      Enum.map(test_points, &Normal.cdf(normal, &1))
    end,
    "Beta.pdf batch (100 pts)" => fn ->
      Enum.map(test_points, &Beta.pdf(beta, &1))
    end,
    "Beta.cdf batch (100 pts)" => fn ->
      Enum.map(test_points, &Beta.cdf(beta, &1))
    end,
    "Gamma.pdf batch (100 pts)" => fn ->
      Enum.map(Enum.map(test_points, &(&1 * 5)), &Gamma.pdf(gamma, &1))
    end,
    "Gamma.cdf batch (100 pts)" => fn ->
      Enum.map(Enum.map(test_points, &(&1 * 5)), &Gamma.cdf(gamma, &1))
    end,
    "Binomial.pmf batch (21 pts)" => fn ->
      Enum.map(discrete_points, &Binomial.pmf(binomial, &1))
    end,
    "Binomial.cdf batch (21 pts)" => fn ->
      Enum.map(discrete_points, &Binomial.cdf(binomial, &1))
    end,
    "Poisson.pmf batch (21 pts)" => fn ->
      Enum.map(discrete_points, &Poisson.pmf(poisson, &1))
    end,
    "Poisson.cdf batch (21 pts)" => fn ->
      Enum.map(discrete_points, &Poisson.cdf(poisson, &1))
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 8: Quantile at Multiple Probabilities
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 8: Quantile at Multiple Probabilities
================================================================================

Testing quantile computation at multiple probability levels.

""")

probabilities = [0.01, 0.05, 0.10, 0.25, 0.50, 0.75, 0.90, 0.95, 0.99]

Benchee.run(
  %{
    "Normal quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &Normal.quantile(normal, &1))
    end,
    "Exponential quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &Exponential.quantile(exponential, &1))
    end,
    "Gamma quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &Gamma.quantile(gamma, &1))
    end,
    "Beta quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &Beta.quantile(beta, &1))
    end,
    "StudentT quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &StudentT.quantile(student_t, &1))
    end,
    "ChiSquared quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &ChiSquared.quantile(chi_squared, &1))
    end,
    "Binomial quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &Binomial.quantile(binomial, &1))
    end,
    "Poisson quantiles (9 probs)" => fn ->
      Enum.map(probabilities, &Poisson.quantile(poisson, &1))
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 9: Numerical Method Complexity
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 9: Numerical Method Complexity Analysis
================================================================================

Comparing closed-form vs numerical quantile methods.

""")

Benchee.run(
  %{
    # Closed-form quantiles (fast)
    "Uniform.quantile (closed)" => fn -> Uniform.quantile(uniform, 0.95) end,
    "Exponential.quantile (closed)" => fn -> Exponential.quantile(exponential, 0.95) end,
    "Cauchy.quantile (closed)" => fn -> Cauchy.quantile(cauchy, 0.95) end,
    "Pareto.quantile (closed)" => fn -> Pareto.quantile(pareto, 0.95) end,
    "Weibull.quantile (closed)" => fn -> Weibull.quantile(weibull, 0.95) end,
    # Numerical quantiles (Newton-Raphson)
    "Normal.quantile (numerical)" => fn -> Normal.quantile(normal, 0.95) end,
    "Gamma.quantile (numerical)" => fn -> Gamma.quantile(gamma, 0.95) end,
    "Beta.quantile (numerical)" => fn -> Beta.quantile(beta, 0.95) end,
    "ChiSquared.quantile (numerical)" => fn -> ChiSquared.quantile(chi_squared, 0.95) end,
    "StudentT.quantile (numerical)" => fn -> StudentT.quantile(student_t, 0.95) end,
    "FDistribution.quantile (numerical)" => fn -> FDistribution.quantile(f_dist, 0.95) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 10: Extreme Value Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 10: Extreme Value Performance
================================================================================

Testing statistical functions at extreme parameter/input values.

""")

Benchee.run(
  %{
    # Normal at extreme z-scores
    "Normal.pdf(z=0)" => fn -> Normal.pdf(normal, 0.0) end,
    "Normal.pdf(z=3)" => fn -> Normal.pdf(normal, 3.0) end,
    "Normal.pdf(z=6)" => fn -> Normal.pdf(normal, 6.0) end,
    "Normal.cdf(z=-3)" => fn -> Normal.cdf(normal, -3.0) end,
    "Normal.cdf(z=3)" => fn -> Normal.cdf(normal, 3.0) end,
    # Tail quantiles
    "Normal.quantile(0.001)" => fn -> Normal.quantile(normal, 0.001) end,
    "Normal.quantile(0.999)" => fn -> Normal.quantile(normal, 0.999) end,
    "Exponential.quantile(0.001)" => fn -> Exponential.quantile(exponential, 0.001) end,
    "Exponential.quantile(0.999)" => fn -> Exponential.quantile(exponential, 0.999) end,
    # Gamma with extreme shape
    "Gamma(0.1,1).pdf(0.1)" => fn -> Gamma.pdf(Gamma.new(0.1, 1), 0.1) end,
    "Gamma(100,1).pdf(100)" => fn -> Gamma.pdf(Gamma.new(100, 1), 100) end,
    # Beta near boundaries
    "Beta.pdf(0.001)" => fn -> Beta.pdf(beta, 0.001) end,
    "Beta.pdf(0.999)" => fn -> Beta.pdf(beta, 0.999) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 11: Complete Statistics Suite
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 11: Complete Statistics Suite
================================================================================

Computing all statistics for selected distributions.

""")

Benchee.run(
  %{
    "Normal all stats" => fn ->
      %{
        mean: Normal.mean(normal),
        variance: Normal.variance(normal),
        std_dev: Normal.std_dev(normal),
        skewness: Normal.skewness(normal),
        kurtosis: Normal.kurtosis(normal),
        entropy: Normal.entropy(normal),
        mode: Normal.mode(normal),
        median: Normal.median(normal)
      }
    end,
    "Gamma all stats" => fn ->
      %{
        mean: Gamma.mean(gamma),
        variance: Gamma.variance(gamma),
        std_dev: Gamma.std_dev(gamma),
        skewness: Gamma.skewness(gamma),
        kurtosis: Gamma.kurtosis(gamma),
        entropy: Gamma.entropy(gamma),
        mode: Gamma.mode(gamma)
      }
    end,
    "Beta all stats" => fn ->
      %{
        mean: Beta.mean(beta),
        variance: Beta.variance(beta),
        std_dev: Beta.std_dev(beta),
        skewness: Beta.skewness(beta),
        kurtosis: Beta.kurtosis(beta),
        entropy: Beta.entropy(beta),
        mode: Beta.mode(beta),
        median: Beta.median(beta)
      }
    end,
    "Poisson all stats" => fn ->
      %{
        mean: Poisson.mean(poisson),
        variance: Poisson.variance(poisson),
        skewness: Poisson.skewness(poisson),
        kurtosis: Poisson.kurtosis(poisson),
        entropy: Poisson.entropy(poisson),
        mode: Poisson.mode(poisson),
        median: Poisson.median(poisson)
      }
    end,
    "Dirichlet all stats" => fn ->
      %{
        mean: Dirichlet.mean(dirichlet),
        variance: Dirichlet.variance(dirichlet),
        covariance: Dirichlet.covariance_matrix(dirichlet),
        entropy: Dirichlet.entropy(dirichlet),
        mode: Dirichlet.mode(dirichlet),
        concentration: Dirichlet.concentration(dirichlet)
      }
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 12: Risk Metrics Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 12: Risk Metrics Performance (VaR, CVaR)
================================================================================

Testing Value at Risk and Conditional VaR computation performance.

""")

alias PrismaticMonteCarlo, as: MC

# Generate sample datasets of different sizes
samples_1k = Normal.sample_n(normal, 1_000)
samples_10k = Normal.sample_n(normal, 10_000)
samples_100k = Normal.sample_n(normal, 100_000)

Benchee.run(
  %{
    "VaR 95% (1K samples)" => fn -> MC.value_at_risk(samples_1k, 0.95) end,
    "VaR 99% (1K samples)" => fn -> MC.value_at_risk(samples_1k, 0.99) end,
    "VaR 95% (10K samples)" => fn -> MC.value_at_risk(samples_10k, 0.95) end,
    "VaR 99% (10K samples)" => fn -> MC.value_at_risk(samples_10k, 0.99) end,
    "VaR 95% (100K samples)" => fn -> MC.value_at_risk(samples_100k, 0.95) end,
    "VaR 99% (100K samples)" => fn -> MC.value_at_risk(samples_100k, 0.99) end,
    "CVaR 95% (1K samples)" => fn -> MC.expected_shortfall(samples_1k, 0.95) end,
    "CVaR 99% (1K samples)" => fn -> MC.expected_shortfall(samples_1k, 0.99) end,
    "CVaR 95% (10K samples)" => fn -> MC.expected_shortfall(samples_10k, 0.95) end,
    "CVaR 99% (10K samples)" => fn -> MC.expected_shortfall(samples_10k, 0.99) end,
    "CVaR 95% (100K samples)" => fn -> MC.expected_shortfall(samples_100k, 0.95) end,
    "CVaR 99% (100K samples)" => fn -> MC.expected_shortfall(samples_100k, 0.99) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 13: Percentile Calculations
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 13: Percentile Calculations Performance
================================================================================

Testing percentile computation at various levels.

""")

percentiles_5 = [0.05, 0.25, 0.50, 0.75, 0.95]
percentiles_9 = [0.01, 0.05, 0.10, 0.25, 0.50, 0.75, 0.90, 0.95, 0.99]
percentiles_many = for i <- 1..99, do: i / 100

Benchee.run(
  %{
    "5 percentiles (1K)" => fn ->
      Enum.map(percentiles_5, fn p ->
        sorted = Enum.sort(samples_1k)
        idx = round(p * length(sorted))
        Enum.at(sorted, max(0, idx - 1))
      end)
    end,
    "9 percentiles (1K)" => fn ->
      Enum.map(percentiles_9, fn p ->
        sorted = Enum.sort(samples_1k)
        idx = round(p * length(sorted))
        Enum.at(sorted, max(0, idx - 1))
      end)
    end,
    "5 percentiles (10K)" => fn ->
      Enum.map(percentiles_5, fn p ->
        sorted = Enum.sort(samples_10k)
        idx = round(p * length(sorted))
        Enum.at(sorted, max(0, idx - 1))
      end)
    end,
    "9 percentiles (10K)" => fn ->
      Enum.map(percentiles_9, fn p ->
        sorted = Enum.sort(samples_10k)
        idx = round(p * length(sorted))
        Enum.at(sorted, max(0, idx - 1))
      end)
    end,
    "99 percentiles (10K)" => fn ->
      sorted = Enum.sort(samples_10k)
      Enum.map(percentiles_many, fn p ->
        idx = round(p * length(sorted))
        Enum.at(sorted, max(0, idx - 1))
      end)
    end,
    "5 percentiles (100K)" => fn ->
      Enum.map(percentiles_5, fn p ->
        sorted = Enum.sort(samples_100k)
        idx = round(p * length(sorted))
        Enum.at(sorted, max(0, idx - 1))
      end)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 14: Sample Statistics Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 14: Sample Statistics Performance
================================================================================

Testing computation of statistics from sample data.

""")

Benchee.run(
  %{
    "compute_statistics (1K)" => fn -> MC.compute_statistics(samples_1k) end,
    "compute_statistics (10K)" => fn -> MC.compute_statistics(samples_10k) end,
    "compute_statistics (100K)" => fn -> MC.compute_statistics(samples_100k) end,
    "histogram 20 bins (1K)" => fn -> MC.histogram(samples_1k, 20) end,
    "histogram 50 bins (10K)" => fn -> MC.histogram(samples_10k, 50) end,
    "histogram 100 bins (100K)" => fn -> MC.histogram(samples_100k, 100) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("""

================================================================================
                      STATISTICS BENCHMARK COMPLETE
================================================================================

Summary:
- Tested PDF/PMF computation for all 25 distributions
- Tested CDF computation for all distributions
- Tested quantile (inverse CDF) computation
- Measured mean, variance, and higher moment performance
- Analyzed batch statistical computation efficiency
- Compared closed-form vs numerical method complexity
- Benchmarked risk metrics (VaR, CVaR)
- Tested percentile calculation performance
- Measured sample statistics computation

Key Insights:
- Closed-form statistics (mean, variance) are O(1)
- PDF/CDF complexity varies by distribution
- Numerical quantiles (Newton-Raphson) have higher overhead
- Special functions (gamma, beta) add computational cost
- Multivariate distributions have vector-valued statistics
- VaR/CVaR scale with sample size due to sorting
- Percentile computation dominated by sort operation

================================================================================
""")
