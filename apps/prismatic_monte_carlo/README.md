# Prismatic Monte Carlo (`prismatic_monte_carlo`) — Engine pro pravděpodobnostní simulace a kvantifikaci nejistoty

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-probabilistic%20analysis-blue.svg)]()

## Manažerské shrnutí

`prismatic_monte_carlo` je vysoce výkonný, čistě funkcionální engine pravděpodobnostních simulací uvnitř Prismatic Platform. Poskytuje 13–25 standardních pravděpodobnostních distribucí (uniform, normal, beta, gamma, weibull, pareto, poisson…), paralelní sampling přes `Flow`/`GenStage`, adaptivní detekci konvergence a metriky rizika typu Value-at-Risk (VaR) a Conditional Value-at-Risk (CVaR). Tento centralizovaný statistický základ umožňuje platformě opustit deterministická rozhodnutí — investigace OSINT pracují s intervaly spolehlivosti (ne bodovými odhady), due diligence kvantifikuje riziko, entity resolution používá pravděpodobnostní matching. Engine rozlišuje aleatorickou nejistotu (vlastní variabilita systému) od epistemické nejistoty (nedostatek znalostí), což je klíčové pro kognitivní architekturu NABLA, formace přesvědčení a zacházení s paradoxy. Volitelné napojení na `Nx`/`EXLA`/`Axon` poskytuje GPU akceleraci (25–100× zrychlení pro velké dávky) a integrace s `prismatic_mendel` (genetická evoluce parametrů), `prismatic_societies` (pravděpodobnostní konsensus) a `prismatic_mycelial_network` (distribuované simulace) propojuje statistický základ s celou platformou. PRNG je deterministický a seedovatelný — výsledky simulací jsou reprodukovatelné pro audit a debugging.

---

## Abstract

`prismatic_monte_carlo` is a high-performance, pure-functional probabilistic simulation engine within the Prismatic Platform. It provides a comprehensive suite of distribution functions and sampling algorithms, enabling rigorous uncertainty quantification, advanced risk analysis (Value-at-Risk, Conditional Value-at-Risk), and stochastic optimization. By offering these capabilities as a centralized, highly optimized service, it allows the platform to move beyond deterministic operations, facilitating robust decision-making in the face of incomplete or noisy intelligence data, and contributing to the epistemic certainty and reliability of the NABLA cognitive architecture.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

Real-world intelligence operations, financial modeling, and AI decision-making often operate in environments characterized by inherent uncertainty, incomplete information, and complex stochastic processes. Deterministic models, while simpler, frequently fail to capture the full spectrum of possible outcomes, the probability of extreme events, or the impact of noise. `prismatic_monte_carlo` addresses these fundamental challenges by integrating advanced theories from probability, statistics, and computational science:

-   **Stochastic Modeling & Probabilistic Inference:** The engine's core relies on stochastic modeling, representing variables not as single fixed values but as probability distributions. This allows for probabilistic inference—drawing conclusions about uncertain quantities by sampling from their distributions, providing a richer understanding than point estimates.
-   **Monte Carlo Simulation Principles:** It implements Monte Carlo simulation, a computational method that uses repeated random sampling to obtain numerical results for complex problems where deterministic solutions are intractable or impractical. The Law of Large Numbers ensures that the sample mean approaches the true expected value, while the Central Limit Theorem explains why sample means tend towards a normal distribution, enabling confidence interval estimation.
-   **Uncertainty Quantification (UQ) & Epistemic/Aleatoric Uncertainty:** `prismatic_monte_carlo` provides a robust framework for Uncertainty Quantification (UQ). It distinguishes between:
    -   **Aleatoric Uncertainty:** The inherent randomness or variability in a system (e.g., coin flip outcomes), often modeled by sampling from probability distributions.
    -   **Epistemic Uncertainty:** Uncertainty arising from a lack of knowledge (e.g., unknown model parameters, limited data), which can be reduced with more information. Monte Carlo methods, particularly bootstrapping and Bayesian posterior sampling, are crucial for quantifying both.
-   **Risk Metrics (VaR, CVaR) & Extreme Value Theory:** Quantifies financial and operational risks using industry-standard metrics. Value-at-Risk (VaR) measures the potential loss over a specified period for a given confidence level. Conditional Value-at-Risk (CVaR), or Expected Shortfall, provides a more robust measure by averaging losses beyond the VaR threshold, offering a coherent risk measure often preferred in extreme value theory applications.
-   **Convergence Detection in Stochastic Processes:** Implements adaptive algorithms to automatically detect when a simulation has run a sufficient number of iterations to achieve a stable statistical estimate (e.g., of the mean or variance). This optimizes computational resources by stopping simulations once a predefined statistical confidence or error tolerance is reached, avoiding unnecessary computation.

---

## 2. Architecture & Design

`prismatic_monte_carlo` functions as a dedicated, high-performance engine for probabilistic simulation, capable of executing complex stochastic models and quantifying uncertainty across the Prismatic Platform.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Simulation Inputs
        A[Simulation Function (User-defined)] --> B{Monte Carlo Engine};
        C[Distribution Parameters (user/MENDEL)] --> B;
        D[Initial State (prismatic_blackboard)] --> B;
    end

    subgraph "Prismatic Monte Carlo (prismatic_monte_carlo)"
        B -- Orchestrates --> E[Parallel Sampler Pool (GenStage/Flow)];
        E -- Draws From --> F[Distribution Functions Library];
        F -- Leverages --> G[PRNG Source (Deterministic/Seedable)];
        E -- Collects --> H[Simulation Samples];
        H -- Analyzed By --> I[Statistics & Risk Metrics Calculator];
        H -- Monitored By --> J[Convergence Monitor];
        I & J -- Generates --> K[Probabilistic Insights & Reports];
    end

    subgraph Prismatic Platform Integrations
        K -- Stores In --> L[Prismatic Blackboard];
        K -- Exposed Via --> M[Prismatic API (/api)];
        K -- Visualized In --> N[Prismatic Web (Dashboard)];
        K -- Feeds Into --> O[Prismatic Mendel (Evolution)];
        K -- Distributed Via --> P[Prismatic Mycelial Network];
        K -- Informs --> Q[Prismatic Societies (Consensus)];
        K -- Validated By --> R[Prismatic Lean4];
        K -- Guides --> S[Prismatic AI Alignment Core];
        K -- Audited By --> T[Prismatic Audit];
        K -- Checked By --> U[App AI Safety];
        K -- Traced By --> V[App AI Transparency];
        B -- Utilizes --> W[Prismatic Algorithms (Numerical Primitives)];
        B -- Relies On --> X[Prismatic Core (Utilities)];
        I -- Informs --> Y[Prismatic Nabla (Epistemic States)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style W fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style X fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Y fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **Comprehensive Distribution Library**: Implements 13 standard probability distributions (e.g., Uniform, Normal, Beta, Poisson, Weibull, Pareto), including mathematical definitions and efficient sampling algorithms.
-   **High-Performance Sampling**: Utilizes optimized sampling algorithms such as Box-Muller Transform for Normal, Marsaglia and Tsang's method for Gamma, and Inverse Transform Sampling for many others, achieving millions of samples per second.
-   **Parallel Simulation Engine**: Leverages Elixir's `GenStage` and `Flow` for highly concurrent, parallel execution of Monte Carlo simulations across all available CPU cores, providing near-linear speedups for large iteration counts.
-   **Adaptive Convergence Detection**: Automatically monitors simulation statistics (e.g., rolling mean) and stops simulations once a predefined confidence level or error tolerance is met, optimizing computational resources.
-   **Advanced Risk Metrics**: Computes industry-standard risk metrics such as Value-at-Risk (VaR) and Conditional Value-at-Risk (CVaR), along with statistical moments (skewness, kurtosis) for robust risk quantification.
-   **Epistemic Uncertainty Quantification**: Provides tools for quantifying both aleatoric (inherent randomness) and epistemic (lack of knowledge) uncertainty through techniques like bootstrap resampling and Bayesian posterior sampling.
-   **Deterministic PRNG**: Utilizes a Pseudo-Random Number Generator (PRNG) that supports seeding, ensuring reproducible simulation results for auditability and debugging.

---

## 3. Platform Integration & Usage

`prismatic_monte_carlo` is a foundational component for enabling robust, probabilistic decision-making and rigorous risk analysis across the entire Prismatic Platform's AI ecosystem.

-   **[Prismatic API (`/api`)]**: Simulation execution, risk metric computation, and access to sampled distributions are exposed via the `prismatic_api`, enabling programmatic access for various platform components and external analytical tools.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on Monte Carlo methods, probability theory, risk analysis, stochastic optimization, and uncertainty quantification, using `prismatic_monte_carlo` for practical exercises and case studies.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define new simulation models, implement custom probability distributions, visualize probabilistic outcomes, and debug complex stochastic processes.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for benchmarking simulation performance, stress-testing sampling algorithms under various data distributions, and validating the statistical accuracy of Monte Carlo results.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_monte_carlo` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents utilize probabilistic insights from Monte Carlo simulations for decision-making under uncertainty, risk assessment, and exploring a range of possible futures for optimal strategy selection.
-   **[Prismatic Algorithms (`prismatic_algorithms`)]**: `prismatic_monte_carlo` integrates closely with `prismatic_algorithms` for underlying numerical primitives, statistical computations, and advanced mathematical functions required for distribution sampling and analysis.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Serves as a dynamic, shared knowledge space for storing and sharing simulation results, risk metrics, and epistemic states among multiple agents and components.
-   **[Prismatic Mendel (`prismatic_mendel`)]**: Integrates directly with `prismatic_mendel` for evolving simulation parameters and stochastic optimization using genetic algorithms, where Monte Carlo provides fitness evaluation.
-   **[Prismatic Mycelial Network (`prismatic_mycelial_network`)]**: Facilitates the distribution of complex Monte Carlo simulations across multiple network nodes, enabling large-scale ensemble simulations and distributed uncertainty quantification.
-   **[Prismatic Societies (`prismatic_societies`)]**: Leverages probabilistic insights from Monte Carlo simulations to inform multi-agent probabilistic consensus and voting mechanisms, especially in scenarios with inherent uncertainty.
-   **[Prismatic Nabla (`prismatic_nabla`)]**: Provides a deep integration with `prismatic_nabla` for epistemic uncertainty quantification across all cognitive levels, using Monte Carlo as the probabilistic substrate for belief formation and paradox handling.
-   **[Prismatic Lean4 (`prismatic_lean4`)]**: For formal validation of uncertainty bounds and probabilistic properties within critical simulation models, as part of the Trinity Bridge verification framework.
-   **[Prismatic Bifurcation (`prismatic_bifurcation`)]**: Utilizes Monte Carlo simulations for probabilistic stability analysis in dynamic systems, exploring the likelihood of critical transitions or bifurcations under uncertain conditions.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that probabilistic decision-making and risk assessments align with human values and ethical guidelines, preventing unintended consequences from stochastic AI behaviors.
-   **[App AI Safety (`app_ai_safety`)]**: Monitors safety-critical probabilistic outcomes from simulations, enabling the identification and mitigation of extreme risks before deployment.
-   **[App AI Transparency (`app_ai_transparency`)]**: Provides comprehensive audit trails for probabilistic models, simulation parameters, and risk assessments, ensuring accountability and traceability in stochastic AI processes.

### 3.1 Quick Start

#### Basic Simulation

```elixir
# Define a simulation function: (iteration_number, parameters) -> result
simulation_fn = fn _iteration, params ->
  # Example: Simulate a market return and calculate portfolio value
  market_return = PrismaticMonteCarlo.sample(:normal, mean: params.return, std: params.vol)
  params.initial * (1 + market_return)
end

# Run the simulation with 100,000 iterations
{:ok, result} = PrismaticMonteCarlo.simulate(
  simulation_fn,
  %{initial: 1_000_000, return: 0.08, vol: 0.20}, # Simulation parameters
  iterations: 100_000,
  parallel: true # Enable parallel execution for speedup
)

# Inspect key statistics of the simulation results
IO.inspect(result.statistics.mean, label: "Mean Outcome")
IO.inspect(result.statistics.confidence_interval_95, label: "95% Confidence Interval")
```

#### Risk Analysis (Value at Risk, Expected Shortfall)

```elixir
# Assume 'result' is from a previous simulation containing a list of 'samples'
var_95 = PrismaticMonteCarlo.value_at_risk(result.samples, 0.95)
cvar_95 = PrismaticMonteCarlo.expected_shortfall(result.samples, 0.95)

IO.puts("Value at Risk (95%): $#{Float.round(var_95, 2)}")
IO.puts("Conditional Value at Risk (95%): $#{Float.round(cvar_95, 2)}")
```

#### Multi-Source OSINT Confidence Propagation

```elixir
# Simulate the propagation of confidence from multiple OSINT sources
osint_confidence_sim = fn _i, params ->
  # Sample reliability for each source (e.g., from Beta distributions)
  source_reliabilities = Enum.map(params.sources, fn source ->
    PrismaticMonteCarlo.sample(:beta, alpha: source.alpha, beta: source.beta)
  end)

  # Aggregate reliabilities (e.g., simple average or weighted average)
  Enum.sum(source_reliabilities) / length(source_reliabilities)
end

{:ok, result} = PrismaticMonteCarlo.simulate(
  osint_confidence_sim,
  %{
    sources: [
      %{type: :government, alpha: 9, beta: 1}, # High reliability
      %{type: :news, alpha: 6, beta: 4},       # Medium reliability
      %{type: :social_media, alpha: 3, beta: 7} # Lower reliability
    ]
  },
  iterations: 50_000
)

IO.inspect(result.statistics.mean, label: "Aggregated OSINT Confidence")
```

---

## 4. Key Modules

-   `PrismaticMonteCarlo.Sampler`: Provides a comprehensive API for sampling from 13 standard probability distributions (Uniform, Normal, Beta, Poisson, etc.).
-   `PrismaticMonteCarlo.Simulator`: Orchestrates Monte Carlo simulations, including parallel execution, convergence detection, and result aggregation.
-   `PrismaticMonteCarlo.Statistics`: Computes descriptive statistics (mean, median, standard deviation, skewness, kurtosis) and confidence intervals from simulation samples.
-   `PrismaticMonteCarlo.RiskMetrics`: Calculates Value-at-Risk (VaR) and Conditional Value-at-Risk (CVaR) for quantitative risk assessment.
-   `PrismaticMonteCarlo.Convergence`: Implements algorithms for adaptively detecting simulation convergence, ensuring statistical stability.
-   `PrismaticMonteCarlo.PRNG`: Manages a deterministic Pseudo-Random Number Generator, supporting seeding for reproducibility.
-   `PrismaticMonteCarlo.Telemetry`: Integrates with the platform's telemetry system for monitoring simulation performance and resource utilization.

---

## 5. References

-   [Monte Carlo Method - Wikipedia](https://en.wikipedia.org/wiki/Monte_Carlo_method)
-   [Uncertainty Quantification - NIST](https://www.nist.gov/artificial-intelligence/trustworthy-ai/uncertainty-quantification)
-   [Value at Risk (VaR) - Investopedia](https://www.investopedia.com/terms/v/valueatrisk.asp)
-   [Epistemic Uncertainty Theory - Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/uncertainty/) (conceptual link)
-   **[Back to Apps Overview](../README.md)**

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Used By

Apps that depend on this one:

- [`prismatic_bifurcation`](../prismatic_bifurcation/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Consumer`
- `Mix.Tasks.MonteCarlo`
- `PrismaticMonteCarlo`
- `PrismaticMonteCarlo.AIADIntegration`
- `PrismaticMonteCarlo.AdvancedStatistics`
- `PrismaticMonteCarlo.Application`
- `PrismaticMonteCarlo.Core.Behaviours.Convergence`
- `PrismaticMonteCarlo.Core.Behaviours.Distribution`
- `PrismaticMonteCarlo.Core.Behaviours.Estimator`
- `PrismaticMonteCarlo.Core.Behaviours.RiskMetric`
- `PrismaticMonteCarlo.Core.Behaviours.Sampler`
- `PrismaticMonteCarlo.Core.Behaviours.Simulator`
- `PrismaticMonteCarlo.Core.Lambda.Combinators`
- `PrismaticMonteCarlo.Core.Lambda.Composers`
- `PrismaticMonteCarlo.Core.Lambda.Pipelines`
- `PrismaticMonteCarlo.Core.Lambda.Transformers`
- `PrismaticMonteCarlo.Core.Meta.Inspector`
- `PrismaticMonteCarlo.Core.Meta.Registry`
- `PrismaticMonteCarlo.Core.Meta.Schema`
- `PrismaticMonteCarlo.Core.Meta.Validator`
- `PrismaticMonteCarlo.Distributions.Base`
- `PrismaticMonteCarlo.Distributions.Behaviours.Benchmark`
- `PrismaticMonteCarlo.Distributions.Behaviours.Documentable`
- `PrismaticMonteCarlo.Distributions.Behaviours.Sampler`
- `PrismaticMonteCarlo.Distributions.Behaviours.Statistical`
- `PrismaticMonteCarlo.Distributions.Bernoulli`
- `PrismaticMonteCarlo.Distributions.Beta`
- `PrismaticMonteCarlo.Distributions.Binomial`
- `PrismaticMonteCarlo.Distributions.Cauchy`
- `PrismaticMonteCarlo.Distributions.ChiSquared`
- `PrismaticMonteCarlo.Distributions.Dirichlet`
- `PrismaticMonteCarlo.Distributions.Exponential`
- `PrismaticMonteCarlo.Distributions.FDistribution`
- `PrismaticMonteCarlo.Distributions.Gamma`
- `PrismaticMonteCarlo.Distributions.Geometric`
- `PrismaticMonteCarlo.Distributions.Gumbel`
- `PrismaticMonteCarlo.Distributions.Hypergeometric`
- `PrismaticMonteCarlo.Distributions.Laplace`
- `PrismaticMonteCarlo.Distributions.LogNormal`
- `PrismaticMonteCarlo.Distributions.Multinomial`
- `PrismaticMonteCarlo.Distributions.NegativeBinomial`
- `PrismaticMonteCarlo.Distributions.Normal`
- `PrismaticMonteCarlo.Distributions.Pareto`
- `PrismaticMonteCarlo.Distributions.Poisson`
- `PrismaticMonteCarlo.Distributions.StudentT`
- `PrismaticMonteCarlo.Distributions.Triangular`
- `PrismaticMonteCarlo.Distributions.Uniform`
- `PrismaticMonteCarlo.Distributions.VonMises`
- `PrismaticMonteCarlo.Distributions.Weibull`
- `PrismaticMonteCarlo.Distributions.Zipf`
- `PrismaticMonteCarlo.EpistemicCalibration`
- `PrismaticMonteCarlo.Flow`
- `PrismaticMonteCarlo.GenStage`
- `PrismaticMonteCarlo.MendelIntegration`
- `PrismaticMonteCarlo.Mycelial`
- `PrismaticMonteCarlo.MycelialIntegration`
- `PrismaticMonteCarlo.NablaIntegration`
- `PrismaticMonteCarlo.Pipeline`
- `PrismaticMonteCarlo.Pipeline.Consumer`
- `PrismaticMonteCarlo.Pipeline.Processor`
- `PrismaticMonteCarlo.Pipeline.Producer`
- `PrismaticMonteCarlo.SocietiesIntegration`
- `PrismaticMonteCarlo.Statistics`
- `PrismaticMonteCarlo.Stream`
- `PrismaticMonteCarlo.Streaming`
- `PrismaticMonteCarlo.Tensor`
- `PrismaticMonteCarlo.TrinityIntegration`
- `PrismaticMonteCarlo.UnifiedOrchestrator`
- `Producer`
- `ProducerConsumer`
<!-- /RDME:MODULE-INDEX -->
