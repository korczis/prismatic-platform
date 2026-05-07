# Prismatic Monte Carlo - Distributions Benchmark Suite
#
# Comprehensive benchmarks for all 25 probability distributions.
# Run with: mix run apps/prismatic_monte_carlo/bench/distributions_bench.exs
#
# This benchmark suite tests:
# - Single sample performance for each distribution
# - Batch sampling performance (sample_n)
# - Memory profiling for all distributions
# - Comparison across distribution families
#
# Distribution Categories:
# - Continuous: Normal, Uniform, Exponential, Gamma, Beta, LogNormal, Weibull,
#               Cauchy, Pareto, ChiSquared, StudentT, FDistribution, Triangular,
#               Laplace, Gumbel, VonMises
# - Discrete: Bernoulli, Binomial, Poisson, Geometric, NegativeBinomial, Hypergeometric
# - Multivariate: Multinomial, Dirichlet, Zipf (univariate but special)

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
           PRISMATIC MONTE CARLO - DISTRIBUTIONS BENCHMARK SUITE
================================================================================

Testing all 25 probability distributions for sampling performance.

Benchmark Categories:
  1. Single Sample Performance (all 25 distributions)
  2. Batch Sampling Performance (1,000 samples per call)
  3. Large Batch Sampling (10,000 samples per call)
  4. Distribution Family Comparisons
  5. Memory Profiling

================================================================================
""")

# ===========================================================================
# Distribution Setup - Create instances of all 25 distributions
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
# BENCHMARK 1: Single Sample Performance (All 25 Distributions)
# ===========================================================================

IO.puts("""
================================================================================
BENCHMARK 1: Single Sample Performance
================================================================================

Testing single sample generation speed for all 25 distributions.

""")

Benchee.run(
  %{
    # Continuous distributions
    "Normal.sample" => fn -> Normal.sample(normal) end,
    "Uniform.sample" => fn -> Uniform.sample(uniform) end,
    "Exponential.sample" => fn -> Exponential.sample(exponential) end,
    "Gamma.sample" => fn -> Gamma.sample(gamma) end,
    "Beta.sample" => fn -> Beta.sample(beta) end,
    "LogNormal.sample" => fn -> LogNormal.sample(log_normal) end,
    "Weibull.sample" => fn -> Weibull.sample(weibull) end,
    "Cauchy.sample" => fn -> Cauchy.sample(cauchy) end,
    "Pareto.sample" => fn -> Pareto.sample(pareto) end,
    "ChiSquared.sample" => fn -> ChiSquared.sample(chi_squared) end,
    "StudentT.sample" => fn -> StudentT.sample(student_t) end,
    "FDistribution.sample" => fn -> FDistribution.sample(f_dist) end,
    "Triangular.sample" => fn -> Triangular.sample(triangular) end,
    "Laplace.sample" => fn -> Laplace.sample(laplace) end,
    "Gumbel.sample" => fn -> Gumbel.sample(gumbel) end,
    "VonMises.sample" => fn -> VonMises.sample(von_mises) end,
    # Discrete distributions
    "Bernoulli.sample" => fn -> Bernoulli.sample(bernoulli) end,
    "Binomial.sample" => fn -> Binomial.sample(binomial) end,
    "Poisson.sample" => fn -> Poisson.sample(poisson) end,
    "Geometric.sample" => fn -> Geometric.sample(geometric) end,
    "NegativeBinomial.sample" => fn -> NegativeBinomial.sample(neg_binomial) end,
    "Hypergeometric.sample" => fn -> Hypergeometric.sample(hypergeometric) end,
    # Multivariate/Special distributions
    "Multinomial.sample" => fn -> Multinomial.sample(multinomial) end,
    "Dirichlet.sample" => fn -> Dirichlet.sample(dirichlet) end,
    "Zipf.sample" => fn -> Zipf.sample(zipf) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 2: Batch Sampling Performance (1,000 samples)
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 2: Batch Sampling Performance (1,000 samples)
================================================================================

Testing batch sample generation for all 25 distributions.

""")

batch_size = 1_000

Benchee.run(
  %{
    # Continuous distributions
    "Normal.sample_n(1K)" => fn -> Normal.sample_n(normal, batch_size) end,
    "Uniform.sample_n(1K)" => fn -> Uniform.sample_n(uniform, batch_size) end,
    "Exponential.sample_n(1K)" => fn -> Exponential.sample_n(exponential, batch_size) end,
    "Gamma.sample_n(1K)" => fn -> Gamma.sample_n(gamma, batch_size) end,
    "Beta.sample_n(1K)" => fn -> Beta.sample_n(beta, batch_size) end,
    "LogNormal.sample_n(1K)" => fn -> LogNormal.sample_n(log_normal, batch_size) end,
    "Weibull.sample_n(1K)" => fn -> Weibull.sample_n(weibull, batch_size) end,
    "Cauchy.sample_n(1K)" => fn -> Cauchy.sample_n(cauchy, batch_size) end,
    "Pareto.sample_n(1K)" => fn -> Pareto.sample_n(pareto, batch_size) end,
    "ChiSquared.sample_n(1K)" => fn -> ChiSquared.sample_n(chi_squared, batch_size) end,
    "StudentT.sample_n(1K)" => fn -> StudentT.sample_n(student_t, batch_size) end,
    "FDistribution.sample_n(1K)" => fn -> FDistribution.sample_n(f_dist, batch_size) end,
    "Triangular.sample_n(1K)" => fn -> Triangular.sample_n(triangular, batch_size) end,
    "Laplace.sample_n(1K)" => fn -> Laplace.sample_n(laplace, batch_size) end,
    "Gumbel.sample_n(1K)" => fn -> Gumbel.sample_n(gumbel, batch_size) end,
    "VonMises.sample_n(1K)" => fn -> VonMises.sample_n(von_mises, batch_size) end,
    # Discrete distributions
    "Bernoulli.sample_n(1K)" => fn -> Bernoulli.sample_n(bernoulli, batch_size) end,
    "Binomial.sample_n(1K)" => fn -> Binomial.sample_n(binomial, batch_size) end,
    "Poisson.sample_n(1K)" => fn -> Poisson.sample_n(poisson, batch_size) end,
    "Geometric.sample_n(1K)" => fn -> Geometric.sample_n(geometric, batch_size) end,
    "NegativeBinomial.sample_n(1K)" => fn -> NegativeBinomial.sample_n(neg_binomial, batch_size) end,
    "Hypergeometric.sample_n(1K)" => fn -> Hypergeometric.sample_n(hypergeometric, batch_size) end,
    # Multivariate/Special distributions
    "Multinomial.sample_n(1K)" => fn -> Multinomial.sample_n(multinomial, batch_size) end,
    "Dirichlet.sample_n(1K)" => fn -> Dirichlet.sample_n(dirichlet, batch_size) end,
    "Zipf.sample_n(1K)" => fn -> Zipf.sample_n(zipf, batch_size) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 3: Large Batch Sampling (10,000 samples)
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 3: Large Batch Sampling (10,000 samples)
================================================================================

Testing large batch sample generation for all 25 distributions.

""")

large_batch_size = 10_000

Benchee.run(
  %{
    # Continuous distributions
    "Normal.sample_n(10K)" => fn -> Normal.sample_n(normal, large_batch_size) end,
    "Uniform.sample_n(10K)" => fn -> Uniform.sample_n(uniform, large_batch_size) end,
    "Exponential.sample_n(10K)" => fn -> Exponential.sample_n(exponential, large_batch_size) end,
    "Gamma.sample_n(10K)" => fn -> Gamma.sample_n(gamma, large_batch_size) end,
    "Beta.sample_n(10K)" => fn -> Beta.sample_n(beta, large_batch_size) end,
    "LogNormal.sample_n(10K)" => fn -> LogNormal.sample_n(log_normal, large_batch_size) end,
    "Weibull.sample_n(10K)" => fn -> Weibull.sample_n(weibull, large_batch_size) end,
    "Cauchy.sample_n(10K)" => fn -> Cauchy.sample_n(cauchy, large_batch_size) end,
    "Pareto.sample_n(10K)" => fn -> Pareto.sample_n(pareto, large_batch_size) end,
    "ChiSquared.sample_n(10K)" => fn -> ChiSquared.sample_n(chi_squared, large_batch_size) end,
    "StudentT.sample_n(10K)" => fn -> StudentT.sample_n(student_t, large_batch_size) end,
    "FDistribution.sample_n(10K)" => fn -> FDistribution.sample_n(f_dist, large_batch_size) end,
    "Triangular.sample_n(10K)" => fn -> Triangular.sample_n(triangular, large_batch_size) end,
    "Laplace.sample_n(10K)" => fn -> Laplace.sample_n(laplace, large_batch_size) end,
    "Gumbel.sample_n(10K)" => fn -> Gumbel.sample_n(gumbel, large_batch_size) end,
    "VonMises.sample_n(10K)" => fn -> VonMises.sample_n(von_mises, large_batch_size) end,
    # Discrete distributions
    "Bernoulli.sample_n(10K)" => fn -> Bernoulli.sample_n(bernoulli, large_batch_size) end,
    "Binomial.sample_n(10K)" => fn -> Binomial.sample_n(binomial, large_batch_size) end,
    "Poisson.sample_n(10K)" => fn -> Poisson.sample_n(poisson, large_batch_size) end,
    "Geometric.sample_n(10K)" => fn -> Geometric.sample_n(geometric, large_batch_size) end,
    "NegativeBinomial.sample_n(10K)" => fn -> NegativeBinomial.sample_n(neg_binomial, large_batch_size) end,
    "Hypergeometric.sample_n(10K)" => fn -> Hypergeometric.sample_n(hypergeometric, large_batch_size) end,
    # Multivariate/Special distributions
    "Multinomial.sample_n(10K)" => fn -> Multinomial.sample_n(multinomial, large_batch_size) end,
    "Dirichlet.sample_n(10K)" => fn -> Dirichlet.sample_n(dirichlet, large_batch_size) end,
    "Zipf.sample_n(10K)" => fn -> Zipf.sample_n(zipf, large_batch_size) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 4: Distribution Family Comparisons
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 4: Distribution Family Comparisons
================================================================================

Comparing performance within distribution families.

""")

# Comparison: Location-Scale Family
IO.puts("--- Location-Scale Family Comparison ---\n")

Benchee.run(
  %{
    "Normal(0,1)" => fn -> Normal.sample_n(Normal.new(0, 1), 1000) end,
    "Cauchy(0,1)" => fn -> Cauchy.sample_n(Cauchy.new(0, 1), 1000) end,
    "Laplace(0,1)" => fn -> Laplace.sample_n(Laplace.new(0, 1), 1000) end,
    "Gumbel(0,1)" => fn -> Gumbel.sample_n(Gumbel.new(0, 1), 1000) end,
    "Uniform(0,1)" => fn -> Uniform.sample_n(Uniform.new(0, 1), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# Comparison: Gamma Family (includes Exponential, Chi-squared)
IO.puts("--- Gamma Family Comparison ---\n")

Benchee.run(
  %{
    "Exponential(1)" => fn -> Exponential.sample_n(Exponential.new(1.0), 1000) end,
    "Gamma(1,1)" => fn -> Gamma.sample_n(Gamma.new(1, 1), 1000) end,
    "Gamma(2,1)" => fn -> Gamma.sample_n(Gamma.new(2, 1), 1000) end,
    "Gamma(5,1)" => fn -> Gamma.sample_n(Gamma.new(5, 1), 1000) end,
    "ChiSquared(4)" => fn -> ChiSquared.sample_n(ChiSquared.new(4), 1000) end,
    "Weibull(2,1)" => fn -> Weibull.sample_n(Weibull.new(2, 1), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# Comparison: Beta Family
IO.puts("--- Beta Family Comparison ---\n")

Benchee.run(
  %{
    "Beta(1,1) [Uniform]" => fn -> Beta.sample_n(Beta.new(1, 1), 1000) end,
    "Beta(2,2) [Symmetric]" => fn -> Beta.sample_n(Beta.new(2, 2), 1000) end,
    "Beta(2,5) [Skewed]" => fn -> Beta.sample_n(Beta.new(2, 5), 1000) end,
    "Beta(0.5,0.5) [U-shaped]" => fn -> Beta.sample_n(Beta.new(0.5, 0.5), 1000) end,
    "Beta(10,10) [Peaked]" => fn -> Beta.sample_n(Beta.new(10, 10), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# Comparison: Discrete Counting Distributions
IO.puts("--- Discrete Counting Distributions Comparison ---\n")

Benchee.run(
  %{
    "Bernoulli(0.5)" => fn -> Bernoulli.sample_n(Bernoulli.new(0.5), 1000) end,
    "Binomial(20,0.5)" => fn -> Binomial.sample_n(Binomial.new(20, 0.5), 1000) end,
    "Poisson(5)" => fn -> Poisson.sample_n(Poisson.new(5.0), 1000) end,
    "Poisson(50)" => fn -> Poisson.sample_n(Poisson.new(50.0), 1000) end,
    "Geometric(0.3)" => fn -> Geometric.sample_n(Geometric.new(0.3), 1000) end,
    "NegBinomial(5,0.4)" => fn -> NegativeBinomial.sample_n(NegativeBinomial.new(5, 0.4), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# Comparison: Heavy-Tailed Distributions
IO.puts("--- Heavy-Tailed Distributions Comparison ---\n")

Benchee.run(
  %{
    "Cauchy(0,1)" => fn -> Cauchy.sample_n(Cauchy.new(0, 1), 1000) end,
    "StudentT(3)" => fn -> StudentT.sample_n(StudentT.new(3.0), 1000) end,
    "StudentT(10)" => fn -> StudentT.sample_n(StudentT.new(10.0), 1000) end,
    "Pareto(1,2)" => fn -> Pareto.sample_n(Pareto.new(1, 2), 1000) end,
    "LogNormal(0,1)" => fn -> LogNormal.sample_n(LogNormal.new(0, 1), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# Comparison: Multivariate Distributions
IO.puts("--- Multivariate Distributions Comparison ---\n")

Benchee.run(
  %{
    "Multinomial(10, [0.2,0.3,0.5])" => fn -> Multinomial.sample_n(Multinomial.new(trials: 10, probabilities: [0.2, 0.3, 0.5]), 1000) end,
    "Multinomial(100, [0.25,0.25,0.25,0.25])" => fn -> Multinomial.sample_n(Multinomial.new(trials: 100, probabilities: [0.25, 0.25, 0.25, 0.25]), 1000) end,
    "Dirichlet([1,1,1])" => fn -> Dirichlet.sample_n(Dirichlet.new(alpha: [1, 1, 1]), 1000) end,
    "Dirichlet([2,3,5])" => fn -> Dirichlet.sample_n(Dirichlet.new(alpha: [2, 3, 5]), 1000) end,
    "Dirichlet([10,10,10,10])" => fn -> Dirichlet.sample_n(Dirichlet.new(alpha: [10, 10, 10, 10]), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# ===========================================================================
# BENCHMARK 5: Large Batch Sampling (100,000 samples)
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 5: Very Large Batch Sampling (100,000 samples)
================================================================================

Testing very large batch sample generation for all 25 distributions.

""")

very_large_batch = 100_000

Benchee.run(
  %{
    # Continuous distributions
    "Normal.sample_n(100K)" => fn -> Normal.sample_n(normal, very_large_batch) end,
    "Uniform.sample_n(100K)" => fn -> Uniform.sample_n(uniform, very_large_batch) end,
    "Exponential.sample_n(100K)" => fn -> Exponential.sample_n(exponential, very_large_batch) end,
    "Gamma.sample_n(100K)" => fn -> Gamma.sample_n(gamma, very_large_batch) end,
    "Beta.sample_n(100K)" => fn -> Beta.sample_n(beta, very_large_batch) end,
    "LogNormal.sample_n(100K)" => fn -> LogNormal.sample_n(log_normal, very_large_batch) end,
    "Weibull.sample_n(100K)" => fn -> Weibull.sample_n(weibull, very_large_batch) end,
    "Cauchy.sample_n(100K)" => fn -> Cauchy.sample_n(cauchy, very_large_batch) end,
    "Pareto.sample_n(100K)" => fn -> Pareto.sample_n(pareto, very_large_batch) end,
    "ChiSquared.sample_n(100K)" => fn -> ChiSquared.sample_n(chi_squared, very_large_batch) end,
    "StudentT.sample_n(100K)" => fn -> StudentT.sample_n(student_t, very_large_batch) end,
    "FDistribution.sample_n(100K)" => fn -> FDistribution.sample_n(f_dist, very_large_batch) end,
    "Triangular.sample_n(100K)" => fn -> Triangular.sample_n(triangular, very_large_batch) end,
    "Laplace.sample_n(100K)" => fn -> Laplace.sample_n(laplace, very_large_batch) end,
    "Gumbel.sample_n(100K)" => fn -> Gumbel.sample_n(gumbel, very_large_batch) end,
    "VonMises.sample_n(100K)" => fn -> VonMises.sample_n(von_mises, very_large_batch) end,
    # Discrete distributions
    "Bernoulli.sample_n(100K)" => fn -> Bernoulli.sample_n(bernoulli, very_large_batch) end,
    "Binomial.sample_n(100K)" => fn -> Binomial.sample_n(binomial, very_large_batch) end,
    "Poisson.sample_n(100K)" => fn -> Poisson.sample_n(poisson, very_large_batch) end,
    "Geometric.sample_n(100K)" => fn -> Geometric.sample_n(geometric, very_large_batch) end,
    "NegativeBinomial.sample_n(100K)" => fn -> NegativeBinomial.sample_n(neg_binomial, very_large_batch) end,
    "Hypergeometric.sample_n(100K)" => fn -> Hypergeometric.sample_n(hypergeometric, very_large_batch) end,
    # Multivariate/Special distributions
    "Multinomial.sample_n(100K)" => fn -> Multinomial.sample_n(multinomial, very_large_batch) end,
    "Dirichlet.sample_n(100K)" => fn -> Dirichlet.sample_n(dirichlet, very_large_batch) end,
    "Zipf.sample_n(100K)" => fn -> Zipf.sample_n(zipf, very_large_batch) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 6: Scaling Analysis
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 6: Scaling Analysis
================================================================================

Testing how sampling performance scales with batch size.

""")

Benchee.run(
  %{
    "Normal 100" => fn -> Normal.sample_n(normal, 100) end,
    "Normal 1K" => fn -> Normal.sample_n(normal, 1_000) end,
    "Normal 10K" => fn -> Normal.sample_n(normal, 10_000) end,
    "Normal 100K" => fn -> Normal.sample_n(normal, 100_000) end,
    "Gamma 100" => fn -> Gamma.sample_n(gamma, 100) end,
    "Gamma 1K" => fn -> Gamma.sample_n(gamma, 1_000) end,
    "Gamma 10K" => fn -> Gamma.sample_n(gamma, 10_000) end,
    "Gamma 100K" => fn -> Gamma.sample_n(gamma, 100_000) end,
    "Poisson 100" => fn -> Poisson.sample_n(poisson, 100) end,
    "Poisson 1K" => fn -> Poisson.sample_n(poisson, 1_000) end,
    "Poisson 10K" => fn -> Poisson.sample_n(poisson, 10_000) end,
    "Poisson 100K" => fn -> Poisson.sample_n(poisson, 100_000) end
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
                        DISTRIBUTIONS BENCHMARK COMPLETE
================================================================================

Summary:
- Tested all 25 probability distributions
- Measured single sample and batch sampling performance
- Compared distribution families
- Analyzed scaling behavior with batch size

For detailed HTML reports, run with:
  formatters: [{Benchee.Formatters.HTML, file: "bench/output/distributions.html"}]

================================================================================
""")
