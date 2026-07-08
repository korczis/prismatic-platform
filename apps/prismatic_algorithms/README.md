# Aplikace prismatic_algorithms — Knihovna čistých algoritmů (Prismatic Algorithms - Pure Functional Decision Algorithms Library)

## 🇨🇿 Manažerské shrnutí

**prismatic_algorithms** je komplexní knihovna čistých funkcionálních, deterministických algoritmů pro robustní matematické výpočty napříč Prismatic Platform. Striktně dodržuje principy lambda kalkulu — referenční transparentnost, explicitní vstupy a výstupy, absenci vedlejších efektů. Pokrývá deset algoritmických domén: preprocessing (normalizace, embeddingy), redukci dimenzionality (SVD, PCA), kalibraci pravděpodobností (Platt scaling, isotonic regression), kvantifikaci nejistoty (bootstrap, dekompozice epistemic/aleatoric), citlivostní analýzu (Sobolovy indexy), generování counterfactuals, integritu rozhodnutí, multi-kriteriální agregaci (Pareto, veto), detekci driftu (PSI, KL/JS divergence) a atribuci (LOO, additive). Postavena na Nx s volitelnou EXLA akcelerací pro hardwarový speedup 5–25× při zachování numerické přesnosti.

Z manažerského pohledu poskytuje prismatic_algorithms matematickou páteř pro důvěryhodnou AI a auditovatelná rozhodnutí. Determinismus znamená, že stejné vstupy vždy produkují identické výstupy — kritická vlastnost pro reprodukovatelnost vědeckých výsledků, debugging a regulatorní compliance (GDPR, EU AI Act, SOX). Algoritmy jsou navrženy s ohledem na numerickou stabilitu (kontrola conditional number, Newton-Raphson s adaptivním learning rate, ochrana proti zero-variance), což zajišťuje spolehlivé výsledky i v citlivých aplikacích jako risk management, threat assessment či financial intelligence.

Strategická hodnota knihovny spočívá v podpoře problematiky AI Alignment a Explainable AI (XAI). Domény jako kalibrace, kvantifikace nejistoty, sensitivity analysis a counterfactual generation poskytují matematický základ pro pochopení, kvantifikaci a vysvětlování AI rozhodnutí — nezbytné pro budování důvěry a transparentnosti. 100% pokrytí testy (unit + property + integration + benchmark) garantuje matematickou korektnost. Tato knihovna je sdílenou hodnotou pro app_ai_drift, app_ai_interpretability, app_ai_metacognitive a všechny komponenty vyžadující rigorózní statistické zpracování.

## Original English content

# Prismatic Algorithms (`prismatic_algorithms`) - Pure Functional Decision Algorithms Library

| **Field** | **Value** |
|-----------|-----------|
| **Version** | 0.1.0 |
| **Status** | Production Ready |
| **Domain** | Pure Functional Decision Algorithms |
| **Architecture** | Lambda-Calculus-Style, Deterministic |
| **Dependencies** | Nx (core), EXLA (optional) |
| **Coverage** | 100% (unit + property + integration) |
| **Performance** | Optimized with EXLA compilation |

## Abstract

`prismatic_algorithms` is a comprehensive library of pure functional, deterministic algorithms designed for robust, high-performance mathematical computations across the Prismatic Platform. Adhering strictly to lambda-calculus principles, it ensures complete referential transparency, explicit inputs/outputs, and absence of side effects. This library provides foundational components for advanced Artificial Intelligence, statistical analysis, decision intelligence, and formal verification, guaranteeing numerical precision, deterministic execution, and auditability crucial for mission-critical applications and the [AI Alignment Problem](#ai-alignment-problem).

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Reliable and trustworthy AI and advanced analytical systems demand algorithms that are not only efficient but also predictable, verifiable, and free from hidden complexities. Traditional imperative programming paradigms often introduce challenges in maintaining determinism, ensuring correctness, and scaling computations. `prismatic_algorithms` addresses these by rigorously applying principles from theoretical computer science and numerical analysis:

-   **Pure Functional Programming Paradigms:** At its core, the library embraces pure functional programming, where algorithms are implemented as mathematical functions: for the same input, they always produce the same output, with no side effects. This guarantees [Referential Transparency](#referential-transparency), simplifies reasoning about program correctness, enhances testability, and naturally supports parallel and distributed computation. This directly stems from lambda calculus, the foundational model for computation.
-   **Determinism & Reproducibility in Scientific Computing:** In AI and scientific research, the ability to reproduce results is paramount for validity and debugging. All algorithms within `prismatic_algorithms` are strictly deterministic, ensuring that a given set of inputs will always yield identical outputs, irrespective of execution environment or timing, which is critical for auditability and regulatory compliance.
-   **Numerical Analysis & Stability:** Algorithms are designed with numerical stability in mind, employing robust methods to handle floating-point arithmetic, prevent error accumulation, and manage edge cases. This focus ensures high numerical precision and reliable results, even in sensitive applications. Hardware acceleration via [EXLA](#exla) further enhances performance without compromising precision.
-   **Machine Learning Interpretability & Robustness:** Many of the algorithm domains (e.g., "Calibration," "Uncertainty Quantification," "Sensitivity Analysis," "Counterfactual Generation," "Attribution & Explainability") provide the mathematical backbone for building trustworthy AI. These algorithms are crucial for understanding why an AI makes a particular decision, quantifying its confidence, assessing its vulnerabilities (linking to [AI Safety](#ai-safety) and [AI Alignment Problem](#ai-alignment-problem)), and generating explanations that foster transparency.

---

## 2. Architecture & Design

`prismatic_algorithms` is structured as a hierarchical library of pure functional modules, built upon the [Nx](#nx) numerical computation library, with optional acceleration via [EXLA](#exla).

### 2.1 System Composition

```mermaid
graph TD
    subgraph Prismatic Platform
        A[App AI Drift] --> B{Prismatic Algorithms};
        C[App AI Interpretability] --> B;
        D[App AI Metacognitive] --> B;
        E[Prismatic Agents] --> B;
        F[Prismatic API] --> B;
    end

    subgraph "Prismatic Algorithms Library"
        B -- Provides --> G[Preprocessing Functions];
        B -- Provides --> H[Dimensionality Reduction Functions];
        B -- Provides --> I[Calibration Functions];
        B -- Provides --> J[Uncertainty Quantification Functions];
        B -- Provides --> K[Sensitivity Analysis Functions];
        B -- Provides --> L[Counterfactual Generation Functions];
        B -- Provides --> M[Integrity & Stability Functions];
        B -- Provides --> N[Multi-Criteria Aggregation Functions];
        B -- Provides --> O[Drift Detection Functions];
        B -- Provides --> P[Attribution & Explainability Functions];
        G & H & I & J & K & L & M & N & O & P -- Built On --> Q[Nx (Numerical Backend)];
        Q -- Optionally Accelerated By --> R[EXLA (Hardware Acceleration)];
    end

    subgraph Core Platform Services
        Q & R -- Relies On --> S[Prismatic Core (Utilities)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Core Philosophy

-   **🎯 Pure Functions**: Input → Output, no side effects, enhancing predictability and testability.
-   **🔒 Deterministic**: Same input always produces same output, crucial for reproducibility and debugging.
-   **⚡ Referential Transparency**: Functions can be replaced with their outputs without changing program behavior, simplifying optimization and reasoning.
-   **🚫 No Global State**: All inputs and dependencies are explicit, avoiding hidden interactions and promoting modularity.
-   **📊 Type Safety**: Comprehensive typespecs and validation ensure correct input/output contracts.
-   **🧮 Numerical Precision**: Robust handling of floating-point arithmetic and edge cases guarantees numerical stability.

### 2.3 Algorithm Domains

-   **Preprocessing**: Data normalization, embedding techniques for various data types.
-   **Dimensionality Reduction**: Singular Value Decomposition (SVD), Principal Component Analysis (PCA) for feature space compression.
-   **Calibration**: Platt Scaling, Isotonic Regression for probabilistic model calibration.
-   **Uncertainty Quantification**: Bootstrap methods, uncertainty decomposition (epistemic/aleatoric split).
-   **Sensitivity Analysis**: Local and global methods (e.g., Sobol Indices) for understanding input-output relationships.
-   **Counterfactual Generation**: Minimal perturbation methods for generating actionable counterfactual explanations.
-   **Integrity & Stability**: Threshold analysis, decision boundary stability, margin-based confidence.
-   **Multi-Criteria Aggregation**: Pareto optimality, veto rules, non-linear aggregation for complex decision-making.
-   **Drift Detection**: Population Stability Index (PSI), KL divergence, Jensen-Shannon divergence for data/concept drift.
-   **Attribution & Explainability**: Leave-One-Out (LOO), additive models for feature importance and contributions.

---

## 3. Platform Integration & Usage

`prismatic_algorithms` provides the mathematical and computational bedrock for advanced analytical and AI capabilities across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: High-level analytical services (e.g., drift detection, explainability queries) built on these algorithms can be exposed via the `prismatic_api` for programmatic access.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced courses on functional programming for numerical methods, linear algebra, advanced statistics, and specific algorithms implemented here, with hands-on labs.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to rapidly prototype and test new algorithms, integrate them into AI models, and debug complex numerical computations with interactive tools.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for benchmarking algorithm performance, testing numerical stability under various data conditions, and simulating complex decision scenarios to validate correctness and efficiency.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_algorithms` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents utilize these algorithms for their core decision-making processes, data analysis, pattern recognition, and adaptive control, benefiting from their determinism and performance.
-   **[App AI Drift (`app_ai_drift`)]**: Directly consumes the "Drift Detection" algorithms (e.g., PSI, KL divergence) for real-time monitoring of AI model behavior and data shifts.
-   **[App AI Interpretability (`app_ai_interpretability`)]**: Integrates "Attribution & Explainability" (e.g., LOO, additive models) and "Counterfactual Generation" algorithms to provide human-understandable explanations for AI decisions.
-   **[App AI Metacognitive (`app_ai_metacognitive`)]**: Leverages "Uncertainty Quantification" and "Sensitivity Analysis" algorithms to enable AI systems to reason about their own knowledge, biases, and decision confidence.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: These algorithms provide the mathematical foundation for formal verification, risk assessment, and value model integration, crucial for building aligned and safe AI systems.
-   **[Prismatic Storage (`prismatic_storage`)]**: Algorithms often consume and produce large datasets, interacting seamlessly with `prismatic_storage` for efficient data access and persistence.

### 3.1 Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_algorithms, in_umbrella: true}
  ]
end
```text

### 3.2 Quick Start

#### Data preprocessing
```elixir
# Data preprocessing
{:ok, normalized_data} = PrismaticAlgorithms.normalize(data, :zscore)
```elixir

#### Model calibration
```elixir
# Model calibration
{:ok, calibration_model} = PrismaticAlgorithms.platt_scaling(scores, labels)
{:ok, calibrated_probs} = PrismaticAlgorithms.Calibration.Platt.predict(calibration_model, new_scores)
```text

#### Dimensionality reduction
```elixir
# Dimensionality reduction
{:ok, {pca_model, transformed}} = PrismaticAlgorithms.pca_reduce(data, n_components: 10)
```text

#### Uncertainty quantification
```elixir
# Uncertainty quantification
{:ok, variance_estimate} = PrismaticAlgorithms.bootstrap_variance(predictions, n_bootstrap: 1000, seed: 42)
```text

#### Drift detection
```elixir
# Drift detection
{:ok, psi_score} = PrismaticAlgorithms.population_stability_index(reference_dist, current_dist)
```text

### 3.3 Backend Configuration

```elixir
# Use pure Nx backend (default)
PrismaticAlgorithms.set_backend(:nx_only)

# Use EXLA for performance (requires EXLA dependency)
PrismaticAlgorithms.set_backend(:exla)
PrismaticAlgorithms.compile()  # JIT compile for performance
```text

---

## 4. Key Modules

-   `PrismaticAlgorithms.Preprocessing`: Modules for data normalization and embedding.
-   `PrismaticAlgorithms.Reduction`: Dimensionality reduction techniques (SVD, PCA).
-   `PrismaticAlgorithms.Calibration`: Probabilistic model calibration (Platt, Isotonic).
-   `PrismaticAlgorithms.Uncertainty`: Uncertainty quantification (Bootstrap, Decomposition).
-   `PrismaticAlgorithms.Sensitivity`: Local and global sensitivity analysis.
-   `PrismaticAlgorithms.Counterfactuals`: Algorithms for generating constrained counterfactual explanations.
-   `PrismaticAlgorithms.Integrity`: Functions for decision boundary stability and confidence regions.
-   `PrismaticAlgorithms.Aggregation`: Multi-criteria aggregation methods (Pareto, Veto).
-   `PrismaticAlgorithms.Drift`: Drift detection algorithms (PSI, KL, Jensen-Shannon).
-   `PrismaticAlgorithms.Attribution`: Feature attribution and explainability methods.
-   `PrismaticAlgorithms.Core`: Common utility functions, numerical stability safeguards.

---

## 5. Performance Characteristics

### 5.1 EXLA Acceleration

| Algorithm Domain | Speedup | Memory Usage | Precision |
|------------------|---------|--------------|-----------|
| **Matrix Operations** | 5-15x | -30% | Float32/64 |
| **SVD/PCA** | 10-25x | -20% | High precision |
| **Calibration** | 3-8x | -15% | Numerically stable |
| **Bootstrap** | 2-5x | Constant | Full precision |

### 5.2 Scalability

| Data Size | Nx Backend | EXLA Backend | Memory Peak |
|-----------|------------|--------------|-------------|
| **1K samples** | <1ms | <1ms | <10MB |
| **10K samples** | ~10ms | ~2ms | ~50MB |
| **100K samples** | ~100ms | ~20ms | ~200MB |
| **1M samples** | ~1s | ~200ms | ~1GB |

---

## 6. Mathematical Guarantees

### 6.1 Numerical Stability

-   **SVD**: Condition number monitoring with fallback strategies for robust decomposition.
-   **Calibration**: Newton-Raphson with adaptive learning rates, protecting against ill-conditioned optimization.
-   **Normalization**: Zero-variance protection and robust outlier handling for stable data scaling.
-   **Bootstrap**: Stratified sampling for distribution preservation, ensuring valid statistical inference.

### 6.2 Algorithm Correctness

-   **Monotonicity**: Isotonic regression maintains ordering, preserving inherent data relationships.
-   **Convergence**: All iterative methods have proven convergence criteria, ensuring solutions are found reliably.
-   **Idempotency**: Normalization and transformation operations are idempotent where applicable, providing predictable behavior on repeated application.
-   **Invariants**: All algorithms preserve mathematical invariants (documented in property tests), ensuring foundational properties are upheld.

---

## 7. Testing & Quality Assurance

### 7.1 Test Coverage

| Type | Coverage | Description |
|------|----------|-------------|
| **Unit Tests** | 100% | Function-level correctness testing for all algorithms. |
| **Property Tests** | 100% | Mathematical invariant verification using property-based testing (e.g., StreamData) to explore edge cases. |
| **Integration Tests** | 100% | Cross-module interaction testing and end-to-end algorithm pipeline validation. |
| **Benchmark Tests** | 100% | Continuous performance regression detection for critical algorithms and domains. |

### 7.2 Quality Gates

```bash
# Compile with zero warnings
mix compile --warnings-as-errors --force

# Strict linting
mix credo --strict

# Static analysis
mix dialyzer

# Test suite with coverage
mix test --cover

# Property testing
mix test --only property
```

---

## 8. References

-   [Pure Functional Programming - Wikipedia](https://en.wikipedia.org/wiki/Pure_function)
-   [Lambda Calculus - Wikipedia](https://en.wikipedia.org/wiki/Lambda_calculus)
-   [Numerical Stability - Wikipedia](https://en.wikipedia.org/wiki/Numerical_stability)
-   [Explainable AI (XAI) - IBM](https://www.ibm.com/watson/explainable-ai) (placeholder, link may vary)
-   **[Back to Apps Overview](../README.md)**

---
---
---
---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)

## Source Layout

Auto-scaffolded navigation to source folders:

- [`lib/`](./lib/README.md) — see for module/test layout
- [`test/`](./test/README.md) — see for module/test layout

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_bifurcation`](../prismatic_bifurcation/README.md)
- [`prismatic_blackboard`](../prismatic_blackboard/README.md)

### Used By

Apps that depend on this one:

- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`ai_drift`](../ai_drift/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticAlgorithms`
- `PrismaticAlgorithms.Adapters.BifurcationAdapter`
- `PrismaticAlgorithms.Adapters.BlackboardAdapter`
- `PrismaticAlgorithms.Adapters.StreamingAdapter`
- `PrismaticAlgorithms.Aggregation`
- `PrismaticAlgorithms.Attribution`
- `PrismaticAlgorithms.Backend`
- `PrismaticAlgorithms.Backend.Behaviour`
- `PrismaticAlgorithms.Backend.EXLA`
- `PrismaticAlgorithms.Backend.NxOnly`
- `PrismaticAlgorithms.Calibration`
- `PrismaticAlgorithms.Calibration.Isotonic`
- `PrismaticAlgorithms.Calibration.Metrics`
- `PrismaticAlgorithms.Calibration.Platt`
- `PrismaticAlgorithms.Core.Matrix`
- `PrismaticAlgorithms.Core.Validate`
- `PrismaticAlgorithms.Core.Vector`
- `PrismaticAlgorithms.Counterfactual`
- `PrismaticAlgorithms.Drift`
- `PrismaticAlgorithms.Integrity`
- `PrismaticAlgorithms.Preprocessing`
- `PrismaticAlgorithms.Preprocessing.Embed`
- `PrismaticAlgorithms.Preprocessing.Normalize`
- `PrismaticAlgorithms.Reduction`
- `PrismaticAlgorithms.Reduction.PCA`
- `PrismaticAlgorithms.Reduction.SVD`
- `PrismaticAlgorithms.Sensitivity`
- `PrismaticAlgorithms.Uncertainty`
<!-- /RDME:MODULE-INDEX -->
