# Prismatic Monte Carlo - Sampling Methods Benchmark Suite
#
# Comprehensive benchmarks for sampling methods and algorithms.
# Run with: mix run apps/prismatic_monte_carlo/bench/sampling_bench.exs
#
# This benchmark suite tests:
# - Sampling algorithm performance (Box-Muller, Inverse Transform, etc.)
# - Single vs batch sampling efficiency
# - Rejection sampling overhead
# - Sequential vs parallel sampling
# - Memory efficiency of different sampling approaches
#
# Key Sampling Algorithms:
# - Box-Muller Transform (Normal distribution)
# - Inverse Transform Method (Exponential, Uniform, etc.)
# - Gamma Sampling (Marsaglia and Tsang)
# - Rejection Sampling (various distributions)
# - Alias Method (discrete distributions)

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
           PRISMATIC MONTE CARLO - SAMPLING METHODS BENCHMARK SUITE
================================================================================

Testing sampling algorithm performance and efficiency.

Benchmark Categories:
  1. Sampling Algorithm Comparison
  2. Single vs Batch Sampling Efficiency
  3. Inverse Transform Method Performance
  4. Rejection Sampling Analysis
  5. Memory Efficiency Analysis
  6. Parallel vs Sequential Sampling

================================================================================
""")

# ===========================================================================
# BENCHMARK 1: Sampling Algorithm Comparison
# ===========================================================================

IO.puts("""
================================================================================
BENCHMARK 1: Sampling Algorithm Comparison
================================================================================

Comparing fundamental sampling algorithms used by different distributions.

""")

# Setup distributions that use different algorithms
normal = Normal.new(0.0, 1.0)           # Box-Muller
uniform = Uniform.new(0.0, 1.0)         # Direct
exponential = Exponential.new(1.0)      # Inverse Transform
gamma = Gamma.new(2.0, 1.0)             # Marsaglia-Tsang
beta = Beta.new(2.0, 5.0)               # Gamma ratio
cauchy = Cauchy.new(0.0, 1.0)           # Inverse Transform (tan)
student_t = StudentT.new(5.0)           # Chi-squared ratio
poisson = Poisson.new(5.0)              # Knuth's algorithm
von_mises = VonMises.new(0.0, 2.0)      # Rejection sampling

IO.puts("--- Algorithm Comparison (Single Samples) ---\n")

Benchee.run(
  %{
    "Uniform (Direct)" => fn -> Uniform.sample(uniform) end,
    "Exponential (Inverse Transform)" => fn -> Exponential.sample(exponential) end,
    "Cauchy (Inverse Transform tan)" => fn -> Cauchy.sample(cauchy) end,
    "Normal (Box-Muller)" => fn -> Normal.sample(normal) end,
    "Gamma (Marsaglia-Tsang)" => fn -> Gamma.sample(gamma) end,
    "Beta (Gamma Ratio)" => fn -> Beta.sample(beta) end,
    "StudentT (Chi-squared Ratio)" => fn -> StudentT.sample(student_t) end,
    "Poisson (Knuth)" => fn -> Poisson.sample(poisson) end,
    "VonMises (Rejection)" => fn -> VonMises.sample(von_mises) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("--- Algorithm Comparison (1000 Samples) ---\n")

Benchee.run(
  %{
    "Uniform (Direct) 1K" => fn -> Uniform.sample_n(uniform, 1000) end,
    "Exponential (Inverse Transform) 1K" => fn -> Exponential.sample_n(exponential, 1000) end,
    "Cauchy (Inverse Transform tan) 1K" => fn -> Cauchy.sample_n(cauchy, 1000) end,
    "Normal (Box-Muller) 1K" => fn -> Normal.sample_n(normal, 1000) end,
    "Gamma (Marsaglia-Tsang) 1K" => fn -> Gamma.sample_n(gamma, 1000) end,
    "Beta (Gamma Ratio) 1K" => fn -> Beta.sample_n(beta, 1000) end,
    "StudentT (Chi-squared Ratio) 1K" => fn -> StudentT.sample_n(student_t, 1000) end,
    "Poisson (Knuth) 1K" => fn -> Poisson.sample_n(poisson, 1000) end,
    "VonMises (Rejection) 1K" => fn -> VonMises.sample_n(von_mises, 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 2: Single vs Batch Sampling Efficiency
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 2: Single vs Batch Sampling Efficiency
================================================================================

Measuring overhead of single sample calls vs batch sampling.

""")

# Compare 1000 individual samples vs one batch of 1000
IO.puts("--- Single Calls (1000x) vs Batch (1x1000) ---\n")

Benchee.run(
  %{
    "Normal: 1000 single calls" => fn ->
      for _ <- 1..1000, do: Normal.sample(normal)
    end,
    "Normal: 1 batch of 1000" => fn ->
      Normal.sample_n(normal, 1000)
    end,
    "Uniform: 1000 single calls" => fn ->
      for _ <- 1..1000, do: Uniform.sample(uniform)
    end,
    "Uniform: 1 batch of 1000" => fn ->
      Uniform.sample_n(uniform, 1000)
    end,
    "Gamma: 1000 single calls" => fn ->
      for _ <- 1..1000, do: Gamma.sample(gamma)
    end,
    "Gamma: 1 batch of 1000" => fn ->
      Gamma.sample_n(gamma, 1000)
    end,
    "Poisson: 1000 single calls" => fn ->
      for _ <- 1..1000, do: Poisson.sample(poisson)
    end,
    "Poisson: 1 batch of 1000" => fn ->
      Poisson.sample_n(poisson, 1000)
    end,
    "Beta: 1000 single calls" => fn ->
      for _ <- 1..1000, do: Beta.sample(beta)
    end,
    "Beta: 1 batch of 1000" => fn ->
      Beta.sample_n(beta, 1000)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# ===========================================================================
# BENCHMARK 3: Inverse Transform Method Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 3: Inverse Transform Method Performance
================================================================================

Comparing distributions that use inverse transform sampling.

""")

# Distributions using inverse transform method
laplace = Laplace.new(0.0, 1.0)
gumbel = Gumbel.new(0.0, 1.0)
pareto = Pareto.new(1.0, 2.0)
weibull = Weibull.new(2.0, 1.0)
log_normal = LogNormal.new(0.0, 1.0)
triangular = Triangular.new(0.0, 1.0, 0.5)

Benchee.run(
  %{
    "Uniform (baseline)" => fn -> Uniform.sample_n(uniform, 1000) end,
    "Exponential (log transform)" => fn -> Exponential.sample_n(exponential, 1000) end,
    "Cauchy (tan transform)" => fn -> Cauchy.sample_n(cauchy, 1000) end,
    "Laplace (sign + log)" => fn -> Laplace.sample_n(laplace, 1000) end,
    "Gumbel (double log)" => fn -> Gumbel.sample_n(gumbel, 1000) end,
    "Pareto (power transform)" => fn -> Pareto.sample_n(pareto, 1000) end,
    "Weibull (power + log)" => fn -> Weibull.sample_n(weibull, 1000) end,
    "LogNormal (exp of Normal)" => fn -> LogNormal.sample_n(log_normal, 1000) end,
    "Triangular (sqrt transform)" => fn -> Triangular.sample_n(triangular, 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 4: Rejection Sampling Analysis
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 4: Rejection Sampling Analysis
================================================================================

Analyzing distributions that use rejection sampling methods.

""")

# VonMises uses rejection sampling, Gamma uses rejection for shape < 1
gamma_small_shape = Gamma.new(0.5, 1.0)
gamma_large_shape = Gamma.new(5.0, 1.0)

# Beta with different parameters affects rejection rate
beta_symmetric = Beta.new(2.0, 2.0)
beta_skewed = Beta.new(0.5, 2.0)
beta_peaked = Beta.new(10.0, 10.0)

# VonMises with different concentrations
von_mises_low = VonMises.new(0.0, 0.5)
von_mises_high = VonMises.new(0.0, 10.0)

Benchee.run(
  %{
    "Gamma (shape=0.5, rejection)" => fn -> Gamma.sample_n(gamma_small_shape, 1000) end,
    "Gamma (shape=5.0, direct)" => fn -> Gamma.sample_n(gamma_large_shape, 1000) end,
    "Beta (2,2) symmetric" => fn -> Beta.sample_n(beta_symmetric, 1000) end,
    "Beta (0.5,2) skewed" => fn -> Beta.sample_n(beta_skewed, 1000) end,
    "Beta (10,10) peaked" => fn -> Beta.sample_n(beta_peaked, 1000) end,
    "VonMises (kappa=0.5, low conc)" => fn -> VonMises.sample_n(von_mises_low, 1000) end,
    "VonMises (kappa=2.0, med conc)" => fn -> VonMises.sample_n(von_mises, 1000) end,
    "VonMises (kappa=10, high conc)" => fn -> VonMises.sample_n(von_mises_high, 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 5: Discrete Distribution Sampling Methods
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 5: Discrete Distribution Sampling Methods
================================================================================

Comparing sampling algorithms for discrete distributions.

""")

bernoulli = Bernoulli.new(0.5)
binomial_small = Binomial.new(10, 0.5)
binomial_large = Binomial.new(100, 0.5)
poisson_small = Poisson.new(3.0)
poisson_large = Poisson.new(50.0)
geometric = Geometric.new(0.3)
neg_binomial = NegativeBinomial.new(5, 0.4)
hypergeometric = Hypergeometric.new(50, 20, 10)
zipf = Zipf.new(1.5, 100)

Benchee.run(
  %{
    "Bernoulli (threshold)" => fn -> Bernoulli.sample_n(bernoulli, 1000) end,
    "Binomial n=10 (loop)" => fn -> Binomial.sample_n(binomial_small, 1000) end,
    "Binomial n=100 (normal approx)" => fn -> Binomial.sample_n(binomial_large, 1000) end,
    "Poisson lambda=3 (Knuth)" => fn -> Poisson.sample_n(poisson_small, 1000) end,
    "Poisson lambda=50 (normal approx)" => fn -> Poisson.sample_n(poisson_large, 1000) end,
    "Geometric (inverse transform)" => fn -> Geometric.sample_n(geometric, 1000) end,
    "NegBinomial (gamma-poisson)" => fn -> NegativeBinomial.sample_n(neg_binomial, 1000) end,
    "Hypergeometric (urn model)" => fn -> Hypergeometric.sample_n(hypergeometric, 1000) end,
    "Zipf (rejection)" => fn -> Zipf.sample_n(zipf, 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 6: Multivariate Sampling Complexity
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 6: Multivariate Sampling Complexity
================================================================================

Analyzing sampling complexity as dimensions increase.

""")

# Multinomial with increasing categories
multinomial_2 = Multinomial.new(trials: 100, probabilities: [0.5, 0.5])
multinomial_5 = Multinomial.new(trials: 100, probabilities: [0.2, 0.2, 0.2, 0.2, 0.2])
multinomial_10 = Multinomial.new(trials: 100, probabilities: List.duplicate(0.1, 10))

# Dirichlet with increasing dimensions
dirichlet_2 = Dirichlet.new(alpha: [1.0, 1.0])
dirichlet_5 = Dirichlet.new(alpha: [1.0, 1.0, 1.0, 1.0, 1.0])
dirichlet_10 = Dirichlet.new(alpha: List.duplicate(1.0, 10))

Benchee.run(
  %{
    "Multinomial 2 categories" => fn -> Multinomial.sample_n(multinomial_2, 1000) end,
    "Multinomial 5 categories" => fn -> Multinomial.sample_n(multinomial_5, 1000) end,
    "Multinomial 10 categories" => fn -> Multinomial.sample_n(multinomial_10, 1000) end,
    "Dirichlet 2 dimensions" => fn -> Dirichlet.sample_n(dirichlet_2, 1000) end,
    "Dirichlet 5 dimensions" => fn -> Dirichlet.sample_n(dirichlet_5, 1000) end,
    "Dirichlet 10 dimensions" => fn -> Dirichlet.sample_n(dirichlet_10, 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 7: Batch Size Scaling
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 7: Batch Size Scaling
================================================================================

Measuring how sampling time scales with batch size.

""")

Benchee.run(
  %{
    "Normal 10" => fn -> Normal.sample_n(normal, 10) end,
    "Normal 100" => fn -> Normal.sample_n(normal, 100) end,
    "Normal 1K" => fn -> Normal.sample_n(normal, 1_000) end,
    "Normal 10K" => fn -> Normal.sample_n(normal, 10_000) end,
    "Normal 100K" => fn -> Normal.sample_n(normal, 100_000) end,
    "Gamma 10" => fn -> Gamma.sample_n(gamma, 10) end,
    "Gamma 100" => fn -> Gamma.sample_n(gamma, 100) end,
    "Gamma 1K" => fn -> Gamma.sample_n(gamma, 1_000) end,
    "Gamma 10K" => fn -> Gamma.sample_n(gamma, 10_000) end,
    "Gamma 100K" => fn -> Gamma.sample_n(gamma, 100_000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 8: Parameter Sensitivity
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 8: Parameter Sensitivity
================================================================================

Testing how distribution parameters affect sampling performance.

""")

Benchee.run(
  %{
    # Normal with different std
    "Normal std=0.1" => fn -> Normal.sample_n(Normal.new(0, 0.1), 1000) end,
    "Normal std=1" => fn -> Normal.sample_n(Normal.new(0, 1), 1000) end,
    "Normal std=100" => fn -> Normal.sample_n(Normal.new(0, 100), 1000) end,
    # Gamma with different shapes
    "Gamma shape=0.1" => fn -> Gamma.sample_n(Gamma.new(0.1, 1), 1000) end,
    "Gamma shape=1" => fn -> Gamma.sample_n(Gamma.new(1, 1), 1000) end,
    "Gamma shape=10" => fn -> Gamma.sample_n(Gamma.new(10, 1), 1000) end,
    # StudentT with different degrees of freedom
    "StudentT df=1 (Cauchy)" => fn -> StudentT.sample_n(StudentT.new(1.0), 1000) end,
    "StudentT df=5" => fn -> StudentT.sample_n(StudentT.new(5.0), 1000) end,
    "StudentT df=30 (approx Normal)" => fn -> StudentT.sample_n(StudentT.new(30.0), 1000) end,
    # ChiSquared with different df
    "ChiSquared df=1" => fn -> ChiSquared.sample_n(ChiSquared.new(1), 1000) end,
    "ChiSquared df=5" => fn -> ChiSquared.sample_n(ChiSquared.new(5), 1000) end,
    "ChiSquared df=50" => fn -> ChiSquared.sample_n(ChiSquared.new(50), 1000) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 9: Parallel vs Sequential Sampling
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 9: Parallel vs Sequential Sampling
================================================================================

Comparing sequential sampling vs parallel sampling using Flow.

""")

# Re-alias Flow for parallel sampling
alias PrismaticMonteCarlo.Flow, as: MCFlow

# Simple simulation function for parallel testing
normal_simulation = fn _i, params ->
  Normal.sample(Normal.new(params.mean, params.std))
end

params = %{mean: 0.0, std: 1.0}

Benchee.run(
  %{
    "Sequential 10K (sample loop)" => fn ->
      for _ <- 1..10_000, do: Normal.sample(normal)
    end,
    "Sequential 10K (sample_n)" => fn ->
      Normal.sample_n(normal, 10_000)
    end,
    "Flow Parallel 10K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, params, iterations: 10_000)
    end,
    "Sequential 50K (sample_n)" => fn ->
      Normal.sample_n(normal, 50_000)
    end,
    "Flow Parallel 50K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, params, iterations: 50_000)
    end,
    "Sequential 100K (sample_n)" => fn ->
      Normal.sample_n(normal, 100_000)
    end,
    "Flow Parallel 100K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, params, iterations: 100_000)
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
# BENCHMARK 10: Box-Muller vs Ziggurat Equivalent Comparison
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 10: Normal Distribution Sampling Method Analysis
================================================================================

Comparing different approaches to Normal distribution sampling.
The built-in implementation uses Box-Muller transform.

""")

Benchee.run(
  %{
    "Normal (Box-Muller) single" => fn ->
      Normal.sample(normal)
    end,
    "Normal (Box-Muller) 1K batch" => fn ->
      Normal.sample_n(normal, 1_000)
    end,
    "Normal (Box-Muller) 10K batch" => fn ->
      Normal.sample_n(normal, 10_000)
    end,
    "Erlang rand_normal single" => fn ->
      :rand.normal()
    end,
    "Erlang rand_normal 1K" => fn ->
      for _ <- 1..1_000, do: :rand.normal()
    end,
    "Erlang rand_normal 10K" => fn ->
      for _ <- 1..10_000, do: :rand.normal()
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
# BENCHMARK 11: Direct vs Rejection Sampling
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 11: Direct vs Rejection Sampling Comparison
================================================================================

Comparing direct transformation methods vs rejection sampling.

""")

# Direct sampling methods
pareto = Pareto.new(1.0, 2.0)
weibull = Weibull.new(2.0, 1.0)

# Rejection-based sampling
von_mises_high = VonMises.new(0.0, 10.0)
gamma_small = Gamma.new(0.3, 1.0)

Benchee.run(
  %{
    "Uniform (direct) 10K" => fn ->
      Uniform.sample_n(uniform, 10_000)
    end,
    "Exponential (inverse) 10K" => fn ->
      Exponential.sample_n(exponential, 10_000)
    end,
    "Pareto (direct) 10K" => fn ->
      Pareto.sample_n(pareto, 10_000)
    end,
    "Weibull (direct) 10K" => fn ->
      Weibull.sample_n(weibull, 10_000)
    end,
    "VonMises (rejection) 10K" => fn ->
      VonMises.sample_n(von_mises_high, 10_000)
    end,
    "Gamma shape<1 (rejection) 10K" => fn ->
      Gamma.sample_n(gamma_small, 10_000)
    end,
    "Beta (gamma ratio) 10K" => fn ->
      Beta.sample_n(beta, 10_000)
    end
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
                     SAMPLING METHODS BENCHMARK COMPLETE
================================================================================

Summary:
- Compared fundamental sampling algorithms
- Measured single vs batch sampling efficiency
- Analyzed inverse transform and rejection sampling
- Tested multivariate sampling complexity
- Examined parameter sensitivity effects
- Compared parallel vs sequential sampling performance
- Analyzed Box-Muller vs Erlang native random
- Benchmarked direct vs rejection sampling methods

Key Insights:
- Direct methods (Uniform) are fastest
- Inverse transform methods have moderate overhead
- Rejection sampling overhead varies with acceptance rate
- Batch sampling is more efficient than repeated single calls
- Parameter values can significantly affect performance
- Parallel sampling shows benefit at higher iteration counts
- Erlang :rand.normal() is highly optimized
- Rejection sampling with low acceptance rates is slower

================================================================================
""")
