# CLAUDE.md - Prismatic Monte Carlo

**Version**: 2.0.0
**Last Updated**: 2025-12-18

---

## Overview

`prismatic_monte_carlo` is a high-performance probabilistic simulation engine providing Monte Carlo methods for risk analysis, uncertainty quantification, and stochastic optimization. This dedicated umbrella application serves as the statistical computation foundation for the Prismatic Platform.

## Why Prismatic Monte Carlo?

### Strategic Value for Prismatic Platform

1. **Probabilistic Decision Intelligence**
   - OSINT investigations require confidence intervals, not point estimates
   - Due diligence assessments need risk quantification
   - Entity verification demands probability-based matching

2. **Unified Statistical Foundation**
   - Single source of truth for all probabilistic computations
   - Consistent statistical methods across 55+ apps
   - Standardized risk metrics (VaR, CVaR, Sharpe)

3. **Integration Architecture**
   - **MENDEL Integration**: Genetic algorithm parameter evolution
   - **Mycelial Network**: Distributed simulation patterns
   - **Societies Voting**: Probabilistic consensus mechanisms
   - **AIAD Coordination**: Multi-agent simulation workflows

4. **Performance at Scale**
   - Flow-based parallel processing (10-100x speedup)
   - GenStage backpressure handling for large simulations
   - Real-time streaming for live dashboards
   - Convergence detection for optimal iteration counts

---

## Architecture

### Module Structure

```
prismatic_monte_carlo/
lib/
  prismatic_monte_carlo.ex                 # Main API facade
  prismatic_monte_carlo/
    application.ex                          # OTP Application

    # Core Protocols (6)
    core/protocols/
      sampleable.ex                         # Sample generation
      statistical.ex                        # Statistical analysis
      transformable.ex                      # Distribution transforms
      composable.ex                         # Functional composition
      streamable.ex                         # Streaming support
      inspectable.ex                        # Runtime introspection

    # Core Behaviours (6)
    core/behaviours/
      distribution.ex                       # Distribution interface
      sampler.ex                            # Sampling strategies
      estimator.ex                          # Statistical estimators
      simulator.ex                          # Simulation engines
      risk_metric.ex                        # Risk calculations
      convergence.ex                        # Convergence detection

    # Meta Layer
    core/meta/
      registry.ex                           # Distribution registry
      inspector.ex                          # Runtime inspection
      schema.ex                             # Type schemas
      validator.ex                          # Parameter validation

    # Lambda Combinators
    core/lambda/
      combinators.ex                        # Functional composition

    # Distributions (25 implementations)
    distributions/
      uniform.ex, normal.ex, exponential.ex, gamma.ex, beta.ex,
      log_normal.ex, weibull.ex, cauchy.ex, pareto.ex,
      chi_squared.ex, student_t.ex, f_distribution.ex, triangular.ex,
      laplace.ex, gumbel.ex, bernoulli.ex, binomial.ex, poisson.ex,
      geometric.ex, negative_binomial.ex, hypergeometric.ex, zipf.ex,
      multinomial.ex, dirichlet.ex, von_mises.ex

    # Processing Engines
    flow.ex                                 # Parallel processing with Flow
    gen_stage.ex                            # Backpressure pipeline
    streaming.ex                            # Real-time streaming

    # Tensor/GPU Integration
    tensor.ex                               # Nx/EXLA/Axon integration

    # Mycelial Integration
    mycelial.ex                             # Distributed computing

    # Platform Integrations
    mendel_integration.ex                   # Genetic evolution
    societies_integration.ex                # Voting consensus
    aiad_integration.ex                     # Agent coordination

  mix/tasks/
    monte_carlo.ex                          # CLI interface
```

### Supervision Tree

```elixir
PrismaticMonteCarlo.Supervisor
  PrismaticMonteCarlo.StreamingSupervisor (DynamicSupervisor)
    StreamingSimulation[id_1]
    StreamingSimulation[id_2]
    ...
```

---

## Complete Distribution Catalog (25 Distributions)

### Continuous Distributions (15)

| Distribution | Module | Parameters | Support | Description |
|--------------|--------|-----------|---------|-------------|
| `uniform` | `Uniform` | `min`, `max` | [min, max] | Uniform distribution |
| `normal` | `Normal` | `mean`, `std` | (-inf, inf) | Gaussian distribution |
| `exponential` | `Exponential` | `rate` | [0, inf) | Memoryless decay |
| `gamma` | `Gamma` | `shape`, `scale` | [0, inf) | Shape and scale params |
| `beta` | `Beta` | `alpha`, `beta` | [0, 1] | Probability modeling |
| `log_normal` | `LogNormal` | `mu`, `sigma` | (0, inf) | Exp of normal |
| `weibull` | `Weibull` | `shape`, `scale` | [0, inf) | Reliability analysis |
| `cauchy` | `Cauchy` | `location`, `scale` | (-inf, inf) | Heavy-tailed, no mean |
| `pareto` | `Pareto` | `scale`, `shape` | [scale, inf) | Power-law tail |
| `chi_squared` | `ChiSquared` | `df` | [0, inf) | Degrees of freedom |
| `student_t` | `StudentT` | `df` | (-inf, inf) | Heavy tails |
| `f_distribution` | `FDistribution` | `df1`, `df2` | [0, inf) | F-test statistic |
| `triangular` | `Triangular` | `min`, `mode`, `max` | [min, max] | Peak at mode |
| `laplace` | `Laplace` | `location`, `scale` | (-inf, inf) | Double exponential |
| `gumbel` | `Gumbel` | `location`, `scale` | (-inf, inf) | Extreme values |

### Discrete Distributions (7)

| Distribution | Module | Parameters | Support | Description |
|--------------|--------|-----------|---------|-------------|
| `bernoulli` | `Bernoulli` | `p` | {0, 1} | Single trial |
| `binomial` | `Binomial` | `n`, `p` | {0, ..., n} | n trials |
| `poisson` | `Poisson` | `lambda` | {0, 1, 2, ...} | Count events |
| `geometric` | `Geometric` | `p` | {1, 2, 3, ...} | First success |
| `negative_binomial` | `NegativeBinomial` | `r`, `p` | {0, 1, 2, ...} | r successes |
| `hypergeometric` | `Hypergeometric` | `population`, `successes`, `draws` | {0, ..., draws} | Without replacement |
| `zipf` | `Zipf` | `s`, `n` | {1, ..., n} | Power-law rank |

### Multivariate Distributions (2)

| Distribution | Module | Parameters | Support | Description |
|--------------|--------|-----------|---------|-------------|
| `multinomial` | `Multinomial` | `n`, `probs` | Vector | Multi-category trials |
| `dirichlet` | `Dirichlet` | `alpha` | Simplex | Probability vectors |

### Circular Distributions (1)

| Distribution | Module | Parameters | Support | Description |
|--------------|--------|-----------|---------|-------------|
| `von_mises` | `VonMises` | `mu`, `kappa` | [-pi, pi] | Directional data |

---

## Core Protocols (6)

### 1. Sampleable Protocol

Defines the sampling interface for all distributions.

```elixir
defprotocol PrismaticMonteCarlo.Core.Protocols.Sampleable do
  @doc "Generate a single sample from the distribution"
  @spec sample(t()) :: number()
  def sample(distribution)

  @doc "Generate n samples from the distribution"
  @spec sample_n(t(), pos_integer()) :: [number()]
  def sample_n(distribution, n)

  @doc "Generate samples as a stream"
  @spec sample_stream(t()) :: Enumerable.t()
  def sample_stream(distribution)
end

# Usage
alias PrismaticMonteCarlo.Distributions.Normal
dist = Normal.new(mean: 0, std: 1)
Sampleable.sample(dist)        # Single sample
Sampleable.sample_n(dist, 100) # 100 samples
Sampleable.sample_stream(dist) |> Enum.take(50) # Lazy stream
```

### 2. Statistical Protocol

Provides statistical properties of distributions.

```elixir
defprotocol PrismaticMonteCarlo.Core.Protocols.Statistical do
  @spec mean(t()) :: float()
  def mean(distribution)

  @spec variance(t()) :: float()
  def variance(distribution)

  @spec std_dev(t()) :: float()
  def std_dev(distribution)

  @spec pdf(t(), number()) :: float()
  def pdf(distribution, x)

  @spec cdf(t(), number()) :: float()
  def cdf(distribution, x)

  @spec quantile(t(), float()) :: number()
  def quantile(distribution, p)

  @spec entropy(t()) :: float()
  def entropy(distribution)

  @spec skewness(t()) :: float()
  def skewness(distribution)

  @spec kurtosis(t()) :: float()
  def kurtosis(distribution)
end

# Usage
dist = Normal.new(mean: 100, std: 15)
Statistical.mean(dist)         # 100.0
Statistical.variance(dist)     # 225.0
Statistical.pdf(dist, 100)     # PDF at x=100
Statistical.cdf(dist, 115)     # P(X <= 115)
Statistical.quantile(dist, 0.95) # 95th percentile
```

### 3. Transformable Protocol

Enables distribution transformations.

```elixir
defprotocol PrismaticMonteCarlo.Core.Protocols.Transformable do
  @spec shift(t(), number()) :: t()
  def shift(distribution, amount)

  @spec scale(t(), number()) :: t()
  def scale(distribution, factor)

  @spec truncate(t(), number(), number()) :: t()
  def truncate(distribution, min, max)

  @spec transform(t(), (number() -> number())) :: t()
  def transform(distribution, func)
end

# Usage
dist = Normal.new(mean: 0, std: 1)
shifted = Transformable.shift(dist, 100)    # Mean now 100
scaled = Transformable.scale(dist, 2)       # Std now 2
truncated = Transformable.truncate(dist, -2, 2)
```

### 4. Composable Protocol

Enables functional composition of distributions.

```elixir
defprotocol PrismaticMonteCarlo.Core.Protocols.Composable do
  @spec compose(t(), t(), (number(), number() -> number())) :: t()
  def compose(dist1, dist2, combiner)

  @spec mixture(t(), t(), float()) :: t()
  def mixture(dist1, dist2, weight)

  @spec convolve(t(), t()) :: t()
  def convolve(dist1, dist2)
end

# Usage
normal1 = Normal.new(mean: 0, std: 1)
normal2 = Normal.new(mean: 10, std: 2)

# Mixture: 70% normal1, 30% normal2
mixed = Composable.mixture(normal1, normal2, 0.7)

# Sum distribution (convolution)
summed = Composable.convolve(normal1, normal2)
```

### 5. Streamable Protocol

Enables streaming and flow integration.

```elixir
defprotocol PrismaticMonteCarlo.Core.Protocols.Streamable do
  @spec to_flow(t(), keyword()) :: Flow.t()
  def to_flow(distribution, opts)

  @spec to_gen_stage(t(), keyword()) :: GenStage.t()
  def to_gen_stage(distribution, opts)

  @spec batch_sample(t(), pos_integer(), keyword()) :: [number()]
  def batch_sample(distribution, batch_size, opts)
end

# Usage
flow = Streamable.to_flow(dist, stages: 4, max_demand: 1000)
samples = flow |> Flow.map(&process_sample/1) |> Enum.to_list()
```

### 6. Inspectable Protocol

Runtime introspection capabilities.

```elixir
defprotocol PrismaticMonteCarlo.Core.Protocols.Inspectable do
  @spec info(t()) :: map()
  def info(distribution)

  @spec params(t()) :: map()
  def params(distribution)

  @spec type(t()) :: atom()
  def type(distribution)

  @spec validate(t()) :: :ok | {:error, term()}
  def validate(distribution)
end

# Usage
info = Inspectable.info(dist)
# %{module: Normal, type: :continuous, params: %{mean: 0, std: 1}, ...}

Inspectable.validate(dist) # :ok or {:error, reason}
```

---

## Core Behaviours (6)

### 1. Distribution Behaviour

Base behaviour for all distribution implementations.

```elixir
@callback new(keyword()) :: t()
@callback sample(t()) :: number()
@callback sample_n(t(), pos_integer()) :: [number()]
@callback mean(t()) :: float()
@callback variance(t()) :: float()
@callback pdf(t(), number()) :: float()
@callback cdf(t(), number()) :: float()
@callback quantile(t(), float()) :: number()
@callback valid?(t()) :: boolean()
@callback support(t()) :: {number() | :neg_infinity, number() | :infinity}

# Implementation example
defmodule MyCustomDistribution do
  @behaviour PrismaticMonteCarlo.Core.Behaviours.Distribution

  defstruct [:alpha, :beta]

  @impl true
  def new(opts) do
    %__MODULE__{alpha: opts[:alpha], beta: opts[:beta]}
  end

  @impl true
  def sample(%__MODULE__{} = dist) do
    # Custom sampling implementation
  end

  # ... other callbacks
end
```

### 2. Sampler Behaviour

Strategies for generating samples (inverse CDF, rejection, MCMC, etc.).

```elixir
@callback sample(distribution :: term(), opts :: keyword()) :: number()
@callback sample_n(distribution :: term(), n :: pos_integer(), opts :: keyword()) :: [number()]
@callback strategy_name() :: atom()
@callback supports_distribution?(module()) :: boolean()

# Implementations
# - InverseCDFSampler: Uses inverse CDF method
# - RejectionSampler: Rejection sampling
# - MCMCSampler: Markov Chain Monte Carlo
# - ImportanceSampler: Importance sampling
```

### 3. Estimator Behaviour

Statistical estimators for analyzing samples.

```elixir
@callback estimate(samples :: [number()], opts :: keyword()) :: map()
@callback confidence_interval(samples :: [number()], level :: float()) :: {float(), float()}
@callback standard_error(samples :: [number()]) :: float()
@callback bias(samples :: [number()], true_value :: number()) :: float()

# Usage
alias PrismaticMonteCarlo.Core.Behaviours.Estimator
Estimator.estimate(samples, method: :mle)
Estimator.confidence_interval(samples, 0.95)
```

### 4. Simulator Behaviour

Monte Carlo simulation engines.

```elixir
@callback simulate(simulation_fn :: function(), params :: map(), opts :: keyword()) ::
  {:ok, result()} | {:error, term()}
@callback parallel_simulate(simulation_fn :: function(), params :: map(), opts :: keyword()) ::
  {:ok, result()} | {:error, term()}
@callback stream_simulate(simulation_fn :: function(), params :: map(), opts :: keyword()) ::
  {:ok, stream_id()} | {:error, term()}

# Implementations
# - SequentialSimulator: Single-threaded
# - ParallelSimulator: Multi-core with Flow
# - StreamingSimulator: Real-time with GenStage
# - DistributedSimulator: Cluster-wide with Mycelial
```

### 5. RiskMetric Behaviour

Risk measurement calculations.

```elixir
@callback value_at_risk(samples :: [number()], confidence :: float()) :: float()
@callback expected_shortfall(samples :: [number()], confidence :: float()) :: float()
@callback sharpe_ratio(samples :: [number()], opts :: keyword()) :: float()
@callback sortino_ratio(samples :: [number()], opts :: keyword()) :: float()
@callback max_drawdown(samples :: [number()]) :: float()
@callback tail_risk(samples :: [number()], threshold :: number()) :: float()

# Usage
alias PrismaticMonteCarlo, as: MC
var_99 = MC.value_at_risk(samples, 0.99)
cvar_99 = MC.expected_shortfall(samples, 0.99)
sharpe = MC.sharpe_ratio(samples, risk_free_rate: 0.02)
```

### 6. Convergence Behaviour

Convergence detection strategies.

```elixir
@callback converged?(samples :: [number()], opts :: keyword()) :: boolean()
@callback convergence_metric(samples :: [number()]) :: float()
@callback optimal_iterations(samples :: [number()], target_precision :: float()) :: pos_integer()

# Strategies
# - StandardErrorConvergence: Based on SE of mean
# - GewekedConvergence: Geweke diagnostic
# - GelmanRubinConvergence: For multiple chains
# - EffectiveSampleSize: ESS-based convergence
```

---

## Lambda Combinators

Functional composition for building complex distributions.

```elixir
alias PrismaticMonteCarlo.Core.Lambda.Combinators

# Basic combinators
Combinators.map(dist, fn x -> x * 2 end)
Combinators.filter(dist, fn x -> x > 0 end)
Combinators.flat_map(dist, fn x -> Normal.new(mean: x, std: 1) end)

# Composition
Combinators.pipe(dist, [
  &Combinators.scale(&1, 2),
  &Combinators.shift(&1, 10),
  &Combinators.truncate(&1, 0, 100)
])

# Mixture models
Combinators.mixture([
  {Normal.new(mean: 0, std: 1), 0.5},
  {Normal.new(mean: 10, std: 2), 0.3},
  {Exponential.new(rate: 0.1), 0.2}
])

# Conditional distributions
Combinators.conditional(
  condition: fn -> :rand.uniform() > 0.5 end,
  if_true: Normal.new(mean: 100, std: 10),
  if_false: Normal.new(mean: 50, std: 5)
)

# Join/flatten nested distributions
nested = Combinators.map(dist, fn x -> Normal.new(mean: x, std: 1) end)
flattened = Combinators.join(nested)
```

---

## Meta Layer

### Registry

Self-describing, introspectable distribution registry.

```elixir
alias PrismaticMonteCarlo.Core.Meta.Registry

# List all distributions
Registry.list_all()
# [:uniform, :normal, :exponential, :gamma, :beta, ...]

# Get distribution metadata
Registry.get(:normal)
# %{module: PrismaticMonteCarlo.Distributions.Normal,
#   type: :continuous,
#   params: [:mean, :std],
#   description: "Gaussian/Normal distribution...",
#   support: {:neg_infinity, :infinity},
#   constraints: [mean: :any, std: {:gt, 0}]}

# Filter by type
Registry.continuous()  # All continuous distributions
Registry.discrete()    # All discrete distributions
Registry.multivariate() # All multivariate distributions
Registry.circular()    # All circular distributions

# Search by keyword
Registry.search("normal")  # [:normal, :log_normal]

# Get specific metadata
Registry.module_for(:normal)     # PrismaticMonteCarlo.Distributions.Normal
Registry.params_for(:normal)     # [:mean, :std]
Registry.type_for(:normal)       # :continuous
Registry.support_for(:normal)    # {:neg_infinity, :infinity}
Registry.constraints_for(:normal) # [mean: :any, std: {:gt, 0}]

# Runtime registration of custom distributions
Registry.register(:my_custom, MyCustomDistribution,
  type: :continuous,
  params: [:alpha, :beta],
  description: "My custom distribution"
)

# Statistics
Registry.stats()
# %{total: 25, continuous: 15, discrete: 7, multivariate: 2, circular: 1, ...}
```

### Inspector

Runtime introspection for distribution instances.

```elixir
alias PrismaticMonteCarlo.Core.Meta.Inspector

# Get comprehensive info
dist = Normal.new(mean: 100, std: 15)
Inspector.info(dist)
# %{module: Normal, type: :continuous, params: %{mean: 100, std: 15},
#   valid: :ok, capabilities: [:sampling, :pdf, :cdf, :quantile, :statistics]}

# Validate distribution
Inspector.validate(dist)  # :ok
Inspector.valid?(dist)    # true
Inspector.validation_errors(invalid_dist)  # [{:std, :must_be_positive}]

# Detect capabilities
Inspector.capabilities(dist)
# [:sampling, :batch_sampling, :pdf, :cdf, :quantile, :statistics, :validation]

Inspector.has_capability?(dist, :pdf)  # true
Inspector.with_capability(:entropy)    # List all dists with entropy

# Deep inspection
Inspector.deep_inspect(dist)
# Includes computed statistics, numerical properties, memory footprint

# Compare distributions
Inspector.compare(dist1, dist2)
# %{same_type: true, same_module: true, param_diff: %{std: {1.0, 2.0}}}

# Module introspection
Inspector.introspect_module(Normal)
# %{module: Normal, exports: [...], behaviours: [...], has_struct: true}
```

---

## Tensor/GPU Support (Nx/EXLA/Axon)

GPU-accelerated Monte Carlo operations via Nx ecosystem.

```elixir
alias PrismaticMonteCarlo.Tensor

# Check availability
Tensor.nx_available?()    # true
Tensor.exla_available?()  # true (if EXLA installed)
Tensor.axon_available?()  # true (if Axon installed)
Tensor.best_backend()     # EXLA.Backend or Nx.BinaryBackend

# Tensor sampling (GPU-accelerated)
{:ok, tensor} = Tensor.sample_tensor(:normal, {10000}, mean: 0, std: 1)
{:ok, tensor} = Tensor.sample_tensor(:uniform, {1000, 100}, min: 0, max: 1, backend: :exla)
{:ok, tensor} = Tensor.sample_tensor(:beta, {5000}, alpha: 2, beta: 5, type: :f32)

# Supported tensor distributions
# :uniform, :normal, :exponential, :beta, :gamma, :poisson, :bernoulli,
# :truncated_normal, :log_normal, :cauchy, :laplace, :gumbel

# Multi-distribution sampling
specs = [
  {:returns, :normal, {1000}, mean: 0.08, std: 0.15},
  {:volatility, :log_normal, {1000}, mu: -2, sigma: 0.5},
  {:default, :bernoulli, {1000}, p: 0.02}
]
{:ok, tensors} = Tensor.sample_multi(specs)

# Tensor statistics
stats = Tensor.tensor_statistics(tensor)
# %{mean: 0.001, variance: 0.99, std_dev: 0.995, min: -3.5, max: 3.2,
#   median: 0.01, sum: 10.5, shape: {10000}, dtype: {:f, 32},
#   percentiles: %{p5: -1.64, p25: -0.67, p50: 0.01, p75: 0.68, p95: 1.65}}

# Covariance and correlation matrices
cov = Tensor.covariance_matrix(multivariate_tensor)
corr = Tensor.correlation_matrix(multivariate_tensor)

# Tensor simulation
sim_fn = fn params ->
  noise = Nx.random_normal(params.shape, 0.0, params.volatility)
  Nx.multiply(params.base_value, Nx.add(1.0, noise))
end

{:ok, result} = Tensor.tensor_simulate(
  sim_fn,
  %{base_value: 100.0, volatility: 0.15, shape: {10000}},
  iterations: 1000,
  backend: :exla
)

# Parallel tensor simulations
param_sets = [
  %{mean: 0.0, std: 1.0},
  %{mean: 1.0, std: 1.0},
  %{mean: 0.0, std: 2.0}
]
{:ok, results} = Tensor.parallel_tensor_simulate(sim_fn, param_sets)

# Risk metrics on tensors
var = Tensor.tensor_var(returns, 0.95)
cvar = Tensor.tensor_cvar(returns, 0.95)
sharpe = Tensor.tensor_sharpe(returns, risk_free: 0.0001)

# Axon Neural Monte Carlo (MC Dropout, Bayesian NN)
model = Axon.input("x", shape: {nil, 10})
  |> Axon.dense(64, activation: :relu)
  |> Axon.dropout(rate: 0.2)
  |> Axon.dense(1)

{:ok, result} = Tensor.axon_monte_carlo(
  model,
  %{},  # params (empty for random init)
  samples: 100,
  input_data: input_tensor,
  dropout_active: true  # MC Dropout for uncertainty
)

result.predictions      # All MC samples
result.mean_prediction  # Mean prediction
result.uncertainty      # Prediction uncertainty (std across samples)

# Convert between lists and tensors
tensor = Tensor.list_to_tensor(samples, type: :f32)
list = Tensor.tensor_to_list(tensor)

# Backend management
Tensor.set_backend(:exla)
Tensor.backend_info()
```

### Performance Characteristics (Tensor/GPU)

| Operation | CPU (10K samples) | GPU (10K samples) | Speedup |
|-----------|-------------------|-------------------|---------|
| Normal sampling | ~50ms | ~2ms | 25x |
| Beta sampling | ~200ms | ~8ms | 25x |
| Statistics | ~100ms | ~4ms | 25x |

---

## Mycelial Integration

Distributed Monte Carlo simulations across the Prismatic Mycelial Network.

```elixir
alias PrismaticMonteCarlo.Mycelial

# Create patterns for network propagation
dist_pattern = Mycelial.create_distribution_pattern(:normal, mean: 100, std: 15,
  domain: "risk_modeling", tags: ["financial"])

sim_pattern = Mycelial.create_simulation_pattern(
  &risk_simulator/2,
  %{volatility: 0.2, horizon: 252},
  iterations: 50_000,
  parallel: true
)

risk_pattern = Mycelial.create_risk_pattern(:var,
  confidence: 0.99,
  method: :historical
)

workflow_pattern = Mycelial.create_workflow_pattern("risk_analysis", [
  %{name: "sampling", type: :distribution, config: %{distribution: :normal}},
  %{name: "simulation", type: :simulation, depends_on: ["sampling"]},
  %{name: "risk", type: :risk_metric, config: %{metric: :var}, depends_on: ["simulation"]}
])

# Spore management (reusable simulation units)
spore = Mycelial.sporulate(pattern)
{:ok, result} = Mycelial.germinate(spore)

# Dormant storage and awakening
{:ok, dormant_id} = Mycelial.make_dormant(spore)
{:ok, awakened} = Mycelial.awaken(dormant_id)

# List and filter spores
spores = Mycelial.list_spores(type: :simulation, domain: "finance")

# Network propagation
{:ok, prop_id} = Mycelial.propagate(pattern, ttl: 7200, priority: :high)

# Subscribe to patterns
:ok = Mycelial.subscribe(:distribution)
:ok = Mycelial.subscribe(:all, fn pattern -> process_pattern(pattern) end)

# Distributed sampling across nodes
{:ok, result} = Mycelial.distributed_sample(:normal, 100_000,
  nodes: [:node1@host, :node2@host],
  mean: 0,
  std: 1,
  strategy: :equal  # or :weighted, :adaptive
)
result.samples             # Combined samples
result.node_contributions  # Per-node counts
result.total_count
result.execution_time_ms

# Network consensus for risk metrics
{:ok, consensus} = Mycelial.consensus_risk_metric(samples, :var,
  confidence: 0.99,
  nodes: [node() | Node.list()],
  consensus_method: :median  # or :mean, :weighted
)
consensus.value           # Consensus VaR
consensus.confidence      # Agreement level
consensus.node_values     # Per-node values

# Network status
Mycelial.network_status()
# %{node: :mynode@host, spores: %{active: 5, dormant: 10},
#   patterns_by_type: %{distribution: 3, simulation: 2}, ...}

# Pattern verification
Mycelial.verify_pattern(pattern, checksum)
```

---

## Flow-Based Parallel Processing

Massively parallel simulations using Elixir Flow.

```elixir
alias PrismaticMonteCarlo.Flow, as: MCFlow

# Basic parallel simulation
{:ok, result} = MCFlow.simulate(
  simulation_fn,
  params,
  iterations: 1_000_000,
  stages: System.schedulers_online(),
  max_demand: 1000
)

# Windowed simulation with periodic statistics
{:ok, windows} = MCFlow.windowed_simulate(
  simulation_fn,
  params,
  iterations: 100_000,
  window_size: 10_000
)
# Returns list of window statistics for convergence monitoring

# Custom reducer for streaming aggregation
{:ok, result} = MCFlow.reduce_simulate(
  simulation_fn,
  params,
  fn sample, acc ->
    # Online mean/variance update
    Map.update(acc, :sum, sample, &(&1 + sample))
  end,
  %{sum: 0, count: 0},
  iterations: 50_000
)

# Sensitivity analysis with Flow parallelization
{:ok, results} = MCFlow.sensitivity_analysis(
  simulation_fn,
  base_params,
  :volatility,
  [0.1, 0.15, 0.2, 0.25, 0.3],
  iterations: 5000
)

# Lazy Flow stream for on-demand sampling
stream = MCFlow.stream(simulation_fn, params, stages: 4)
stream |> Enum.take(10000) |> process_samples()
```

---

## GenStage Pipeline

Backpressure-aware simulation pipeline.

```elixir
alias PrismaticMonteCarlo.GenStage, as: MCStage

# Start pipeline
{:ok, pipeline} = MCStage.start_pipeline(
  simulation_fn,
  params,
  producer_rate: 1000,     # samples/second
  consumer_count: 4,
  buffer_size: 5000
)

# Subscribe to results
MCStage.subscribe(pipeline, self())

# Receive results with backpressure
receive do
  {:monte_carlo_sample, sample} -> process_sample(sample)
end

# Stop pipeline
MCStage.stop_pipeline(pipeline)
```

---

## Streaming Simulations

Real-time streaming for dashboards and live monitoring.

```elixir
alias PrismaticMonteCarlo.Streaming

# Start streaming simulation
{:ok, stream_id} = Streaming.start_stream(
  simulation_fn,
  params,
  batch_size: 100,
  interval_ms: 50,
  pubsub_topic: "monte_carlo:dashboard"
)

# Subscribe to updates
Streaming.subscribe(stream_id)

# Receive periodic updates
receive do
  {:monte_carlo_update, ^stream_id, update} ->
    IO.puts("Running mean: #{update.statistics.mean}")
    IO.puts("Samples processed: #{update.total_samples}")
    IO.puts("Convergence: #{update.convergence_metric}")
end

# Get current state
state = Streaming.get_state(stream_id)

# Stop streaming
Streaming.stop_stream(stream_id)
```

---

## Platform Integrations

### MENDEL Genetic Evolution

```elixir
alias PrismaticMonteCarlo.MendelIntegration

# Evolve simulation parameters
{:ok, result} = MendelIntegration.evolve_simulation_params(
  initial_params,
  fitness_fn,
  generations: 50,
  population_size: 100,
  mutation_rate: 0.1,
  crossover_rate: 0.8,
  simulation_fn: sim_fn,
  mc_iterations: 5_000,
  param_bounds: %{
    volatility: {0.05, 0.50},
    return: {-0.10, 0.30}
  }
)

result.best_params
result.best_fitness
result.evolution_history
```

### Societies Voting

```elixir
alias PrismaticMonteCarlo.SocietiesIntegration

# Multi-agent probabilistic consensus
{:ok, result} = SocietiesIntegration.society_simulate(
  %{simulation_fn: sim_fn, params: params},
  "investment-committee",
  voting: :weighted,
  decision_threshold: 100,
  quorum: 0.6,
  agents: 5,
  iterations: 50_000
)

result.decision          # :approve, :reject, :no_consensus
result.confidence
result.agent_votes
result.deliberation_notes
```

### AIAD Workflow Coordination

```elixir
alias PrismaticMonteCarlo.AIADIntegration

# Create coordinated workflow
workflow = AIADIntegration.create_workflow("risk_analysis", [
  %{name: "data_prep", agents: ["data_agent"]},
  %{name: "simulation", agents: ["sim_agent_1", "sim_agent_2"]},
  %{name: "aggregation", agents: ["aggregator"]}
])

# Execute coordinated simulation
{:ok, result} = AIADIntegration.coordinated_simulate(
  %{simulation_fn: sim_fn, params: params, iterations: 100_000},
  %{workflow: workflow, timeout: 60_000}
)
```

---

## Basic Usage Examples

### Distribution Sampling

```elixir
alias PrismaticMonteCarlo, as: MC

# Single samples
MC.sample(:normal, mean: 100, std: 15)
MC.sample(:beta, alpha: 2, beta: 5)
MC.sample(:triangular, min: 0, mode: 50, max: 100)

# Batch sampling
samples = MC.sample_n(:normal, 10_000, mean: 0, std: 1)
```

### Monte Carlo Simulation

```elixir
simulation_fn = fn _iteration, params ->
  market_return = MC.sample(:normal, mean: params.return, std: params.vol)
  params.initial * (1 + market_return)
end

{:ok, result} = MC.simulate(
  simulation_fn,
  %{initial: 1_000_000, return: 0.08, vol: 0.20},
  iterations: 100_000,
  parallel: true
)

result.statistics.mean
result.statistics.percentile_5
```

### Risk Metrics

```elixir
samples = MC.sample_n(:normal, 50_000, mean: 0, std: 0.2)

var_95 = MC.value_at_risk(samples, 0.95)
cvar_95 = MC.expected_shortfall(samples, 0.95)
sharpe = MC.sharpe_ratio(samples, risk_free_rate: 0.02)
```

---

## Use Cases in Prismatic Platform

### 1. OSINT Confidence Scoring

```elixir
# Simulate entity match confidence with uncertainty
{:ok, result} = MC.simulate(
  fn _i, params ->
    base_score = params.match_score
    noise = MC.sample(:normal, mean: 0, std: params.uncertainty)
    max(0, min(1, base_score + noise))
  end,
  %{match_score: 0.75, uncertainty: 0.1},
  iterations: 10_000
)

confidence_interval = {
  result.statistics.percentile_5,
  result.statistics.percentile_95
}
```

### 2. Due Diligence Risk Assessment

```elixir
# Monte Carlo risk assessment for M&A target
{:ok, result} = MC.simulate(
  fn _i, params ->
    revenue = MC.sample(:log_normal, mean: params.base_revenue, std: params.rev_vol)
    costs = MC.sample(:normal, mean: params.base_costs, std: params.cost_vol)
    synergies = MC.sample(:triangular,
      min: params.syn_min, mode: params.syn_mode, max: params.syn_max)
    revenue - costs + synergies
  end,
  %{
    base_revenue: 100_000_000,
    rev_vol: 0.15,
    base_costs: 80_000_000,
    cost_vol: 0.10,
    syn_min: 5_000_000,
    syn_mode: 10_000_000,
    syn_max: 20_000_000
  },
  iterations: 100_000
)

var_95 = MC.value_at_risk(result.samples, 0.95)
probability_of_loss = Enum.count(result.samples, &(&1 < 0)) / length(result.samples)
```

### 3. Entity Resolution Disambiguation

```elixir
# Probabilistic entity matching with multiple signals
{:ok, result} = MC.simulate(
  fn _i, params ->
    name_sim = MC.sample(:beta, alpha: params.name_alpha, beta: params.name_beta)
    addr_sim = MC.sample(:beta, alpha: params.addr_alpha, beta: params.addr_beta)
    id_sim = MC.sample(:bernoulli, p: params.id_match_prob)

    # Weighted combination
    0.4 * name_sim + 0.3 * addr_sim + 0.3 * id_sim
  end,
  %{
    name_alpha: 8, name_beta: 2,  # Strong name match
    addr_alpha: 5, addr_beta: 5,  # Medium address match
    id_match_prob: 0.7            # 70% ID match probability
  },
  iterations: 50_000
)

is_match = result.statistics.mean > 0.7 && result.statistics.percentile_5 > 0.5
```

---

## Testing

### Run All Tests

```bash
cd apps/prismatic_monte_carlo
mix test
```

### Property-Based Tests

```bash
mix test test/prismatic_monte_carlo/property_test.exs
mix test test/prismatic_monte_carlo/advanced_property_tests_test.exs
```

### Integration Tests

```bash
mix test --only integration
```

### Performance Benchmarks

```bash
mix monte_carlo benchmark
```

---

## Configuration

```elixir
# config/config.exs
config :prismatic_monte_carlo,
  default_iterations: 10_000,
  default_parallel: true,
  convergence_threshold: 0.01,
  streaming_batch_size: 100,
  pubsub: Prismatic.PubSub,
  tensor_backend: :auto  # :exla, :binary, :auto

# config/test.exs
config :prismatic_monte_carlo,
  default_iterations: 100,  # Faster tests
  default_parallel: false
```

---

## Dependencies

```elixir
# mix.exs
defp deps do
  [
    {:flow, "~> 1.2"},           # Parallel processing
    {:gen_stage, "~> 1.2"},      # Backpressure handling
    {:phoenix_pubsub, "~> 2.1"}, # Event broadcasting
    {:jason, "~> 1.4"},          # JSON encoding
    {:stream_data, "~> 1.0", only: [:dev, :test]},  # Property testing

    # Optional - Tensor/GPU support
    {:nx, "~> 0.7", optional: true},
    {:exla, "~> 0.7", optional: true},
    {:axon, "~> 0.6", optional: true}
  ]
end
```

---

## Performance Characteristics

### Throughput

| Mode | Samples/sec | Memory/1M samples |
|------|-------------|-------------------|
| Sequential | 50K | 80 MB |
| Parallel (8 cores) | 400K | 120 MB |
| GenStage | 100K (backpressure) | 40 MB |
| Streaming | 50K (real-time) | 20 MB |
| GPU (EXLA) | 5M+ | 200 MB |

### Scalability

- Linear scaling up to 16 cores
- Sub-linear scaling beyond (memory bandwidth)
- Convergence detection reduces unnecessary iterations by 30-50%
- GPU acceleration provides 25-100x speedup for large batches

---

## CLI Interface

```bash
# Basic simulation
mix monte_carlo simulate -d normal -m 100 -s 15 -n 10000

# Risk analysis
mix monte_carlo risk --var 0.99 --cvar 0.99 --iterations 50000

# Sensitivity analysis
mix monte_carlo sensitivity --param volatility --range 0.1:0.3:0.05

# Performance benchmark
mix monte_carlo benchmark

# JSON output
mix monte_carlo simulate -d normal -n 10000 -o json

# List available distributions
mix monte_carlo list
```

---

## Migration from prismatic_core

If you were using Monte Carlo from `prismatic_core`:

```elixir
# Before
alias PrismaticCore.MonteCarlo

# After
alias PrismaticMonteCarlo, as: MonteCarlo
```

All API functions remain identical.

---

## Links

- **[Main Project Documentation](../../CLAUDE.md)** - Overall platform
- **[PrismaticCore Monte Carlo](../prismatic_core/CLAUDE.md)** - Core integration
- **[MENDEL Genetics](../prismatic/CLAUDE.md)** - Genetic algorithms
- **[Mycelial Network](../../.aiad/guides/)** - Pattern propagation
- **[AIAD Standard](../../.aiad/README.md)** - AI-Assisted Development

---

_Prismatic Monte Carlo: Statistical Foundation for Intelligent Decision-Making_

**Version**: 2.0.0
**Last Updated**: 2025-12-18

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
