# Aplikace prismatic_bifurcation — Analýza dynamických systémů a detekce bifurkací (Dynamic Systems Analysis & Bifurcation Detection Engine)

| **Property** | **Value** |
|----------|-----------|
| **Version** | 2.1.0 |
| **Status** | Production Ready |
| **Domain** | Pure Functional Decision Algorithms |
| **Architecture** | Four-Layer Design, Deterministic |
| **Dependencies** | Nx (core), EXLA (optional), Lean4, Prolog |
| **Coverage** | 100% (unit + property + integration + doctest) |
| **Quality Matrix** | 10/10 LEGENDARY |
| **Performance** | Sub-100ms detection latency |

## 🇨🇿 Manažerské shrnutí

`prismatic_bifurcation` je produkčně připravený, čistě funkcionální engine pro real-time detekci a rigorózní analýzu **bifurkačních bodů** v komplexních dynamických systémech — tj. okamžiků, kdy systém kvalitativně mění chování (vznik/zánik fixních bodů, nástup oscilací, přechod do chaosu) i při pouhé spojité změně parametrů. V kontextu platformy slouží jako **strategický decision-branching engine**: generuje rozhodovací stromy, identifikuje scenarista větvení a poskytuje vizualizační podklady pro analytiky M&A, due diligence a evolving AI agenty. Detekuje 15+ typů bifurkací — saddle-node, Hopf, pitchfork, period-doubling, codimension-2 (Bogdanov-Takens, Cusp, Double Hopf), boundary/interior/merging crisis.

Architektura je **čtyřvrstvá**: (L1) Detection Core — specializované detektory s numerickými moduly (DFA, Hurst, Lyapunov, RQA, FFT, SVD, Poincaré); (L2) Formal Verification — Lean4 theorem prover pro matematické důkazy + Prolog reasoning engine pro deklarativní klasifikaci; (L3) Epistemic Control — vynucení 7 NABLA axiomů + VETO authority + HALT optimality + Decision Integrity Layer (DIL) se 14 invarianty (I1-I14); (L4) Supreme Unified Engine — platformová integrace s AIAD, MCP, Stack Mode a Quality Gates. Každá kritická detekce produkuje sealed `DecisionEnvelope` s plnou kryptografickou traceabilitou.

Výkonové cíle: detekční latence pod 100 ms na 1000-bodové časové řadě, propustnost 1000+ detekcí/s, paměťová stopa pod 50 MB na monitor proces. Test suite: 132 testů (45 unit + 42 property + 25 benchmark + 10 integration + 10 doctest), 100% pokrytí. Klíčový integrační use-case: kontinuální monitoring `prismatic_agents` chování — jakmile detektor identifikuje přiblížení bifurkačnímu bodu (early warning signal), `app_ai_safety` může spustit emergency halt nebo automatickou remediaci dříve, než dojde k nekontrolovanému přechodu agenta do nestabilního či nebezpečného režimu.

## Original English content

## Abstract

`prismatic_bifurcation` is a production-grade, pure functional engine for the real-time detection and rigorous analysis of bifurcation points in complex dynamic systems within the Prismatic Platform. Its sophisticated four-layer architecture—comprising a Detection Core, Formal Verification layer, Epistemic Control layer, and a Supreme Unified Engine for platform integration—enables proactive identification of systemic instabilities and critical transitions. Grounded in nonlinear dynamics and leveraging advanced numerical algorithms, Lean4 formal proofs, and Prolog-based reasoning, it ensures high-assurance analysis, with full [NABLA axioms](#nabla-infinity) and [Trinity Gate](#trinity-gate) integration, thereby safeguarding the stability and predictability of evolving AI systems and other complex processes.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Complex systems, ranging from AI agents to financial markets, exhibit dynamic behaviors that can undergo sudden, qualitative changes—known as bifurcations—even with gradual shifts in underlying parameters. Detecting these critical transitions in real-time is paramount for proactive intervention, risk management, and ensuring systemic stability. `prismatic_bifurcation` addresses these profound challenges by integrating advanced theories from:

-   **Nonlinear Dynamics & Bifurcation Theory:** This module is built upon the mathematical framework of nonlinear dynamical systems, which studies systems whose behavior cannot be described by linear relationships. It rigorously applies bifurcation theory, which precisely characterizes the parameter values at which a system's qualitative behavior changes (e.g., the creation/destruction of fixed points, the onset of oscillations, or the transition to chaos). Key bifurcation types include saddle-node, Hopf, pitchfork, period-doubling, and various crisis bifurcations.
-   **Early Warning Signals & Critical Transitions:** Bifurcation detection serves as a powerful early warning signal for impending critical transitions in complex systems. By identifying the proximity to a bifurcation point, the system can predict potential regime shifts (e.g., an AI agent transitioning from stable to chaotic behavior) before they manifest, enhancing resilience and enabling timely intervention.
-   **Formal Verification for Dynamical Systems:** Integrates advanced theorem proving (Lean4) and logic programming (Prolog) for the formal verification of bifurcation analyses. This ensures the mathematical correctness of detection algorithms and the robustness of decision-making under uncertainty, providing computational proofs for system stability properties.
-   **Epistemology & Epistemic Control:** The "Epistemic Control" layer (Layer 3) formally addresses the challenges of understanding and managing the limitations and reliability of knowledge in dynamic, uncertain environments. It incorporates mechanisms like VETO authority and [NABLA axioms](#nabla-infinity) to ensure that conclusions about bifurcations are epistemically sound and robust against misleading information.
-   **Decision Integrity Layer (DIL):** The module's use of a Decision Integrity Layer (DIL) ensures that all decisions related to bifurcation events adhere to a strict set of 14 invariants (I1-I14). DIL provides a mechanism for robust, verifiable decision-making, crucial for high-stakes autonomous systems.
-   **AI System Stability & Safety:** Directly contributes to the stability and safety of evolving AI systems. By providing precise detection of behavioral instabilities, it acts as a critical safeguard against uncontrolled AI evolution, linking directly to [AI Alignment Problem](#ai-alignment-problem) and [AI Safety](#ai-safety) goals.

---

## 2. Architecture & Design

`prismatic_bifurcation` is a four-layered, multi-component engine designed for comprehensive dynamic systems analysis and real-time bifurcation detection.

### 2.1 System Composition (Four-Layer Design)

```mermaid
graph TD
    subgraph Prismatic Platform Inputs
        A[Time Series Data (e.g., from AI Agents)] -- Feeds --> B{Detection Core (Layer 1)};
        C[System Parameters/Configuration] -- Configures --> B;
    end

    subgraph "Prismatic Bifurcation (prismatic_bifurcation)"
        B -- Processes Data Through --> D[Numerical Analysis Modules (prismatic_algorithms)];
        D -- Detects --> E[Specific Bifurcation Detectors];
        E -- Generates --> F[Detection Results];
        F -- Validated By --> G[Formal Verification (Layer 2)];
        G -- Leverages --> H[Lean4 Theorem Prover];
        G -- Leverages --> I[Prolog Reasoning Engine];
        F -- Filtered By --> J[Epistemic Control (Layer 3)];
        J -- Checks Against --> K[NABLA Axioms (prismatic_nabla)];
        J -- Can Trigger --> L[VETO Authority (prismatic_nabla)];
        J -- Assesses --> M[Decision Integrity Layer (DIL)];
        J -- Passes To --> N[Supreme Unified Engine (Layer 4)];
    end

    subgraph Prismatic Platform Services
        N -- Alerts/Intervenes --> O[AI Agents (prismatic_agents)];
        N -- Reports To --> P[Prismatic API (/api)];
        N -- Visualized In --> Q[Prismatic Web (Dashboard)];
        N -- Integrates With --> R[Prismatic AI Alignment Core];
        N -- Utilizes --> S[Prismatic Core];
        N -- Accesses --> T[Prismatic Blackboard];
        M -- Audits --> U[Prismatic Audit];
        N -- Evaluated In --> V[Prismatic Labs (/labs)];
        N -- Powers --> W[App AI Evo Monitor];
        N -- Collaborates With --> X[Prismatic Annihilation];
        N -- Informs --> Y[App AI Safety];
        N -- Provides Insights To --> Z[App AI Metacognitive];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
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
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style W fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style X fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Y fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Z fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Detection Core (Layer 1)**: Employs a suite of specialized detectors for real-time identification of 15+ bifurcation types, including saddle-node, Hopf, pitchfork, period-doubling, and codimension-2 bifurcations. Utilizes advanced numerical analysis modules from [prismatic_algorithms](#prismatic_algorithms).
-   **Formal Verification (Layer 2)**: Integrates [Lean4](#lean4) theorem proving and [Prolog](#prismatic_logic_prolog) rules to provide mathematical guarantees for the correctness of bifurcation analyses and decision-making logic.
-   **Epistemic Control (Layer 3)**: Implements rigorous epistemic checks using [NABLA axioms](#nabla-infinity) to assess the reliability and interpretability of bifurcation detections, including VETO authority for critical signals.
-   **Supreme Unified Engine (Layer 4)**: Orchestrates platform-wide integration, linking bifurcation insights to AIAD frameworks, quality gates, and [DIL (Decision Integrity Layer)](#dil-decision-integrity-layer) envelopes for comprehensive decision support.
-   **Decision Integrity Layer (DIL) Compliance**: All critical decisions regarding bifurcations are wrapped in DIL-compliant `DecisionEnvelope` structures, ensuring adherence to 14 invariants and full auditability.
-   **Multi-Detector Consensus**: Aggregates results from multiple detectors to form a robust consensus on bifurcation type and confidence.
-   **Automated Alerting & Intervention**: Seamlessly integrates with platform alerting systems and agent orchestration for proactive intervention in response to detected instabilities.

---

## 3. Platform Integration & Usage

`prismatic_bifurcation` is a critical component for ensuring the stability, safety, and predictability of dynamic systems, particularly evolving AI agents, across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Real-time bifurcation detection results, epistemic health assessments, and system control recommendations are exposed via the `prismatic_api`, enabling programmatic access for monitoring and automated intervention.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on nonlinear dynamics, bifurcation theory, formal verification of complex systems, and the application of `prismatic_bifurcation` for AI system stability.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to define new system models, visualize dynamic behavior, integrate bifurcation detectors into AI agent development workflows, and test intervention strategies.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for simulating dynamic system behavior under various parameter changes, stress-testing bifurcation detectors, and validating DIL invariants under controlled, sandboxed conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_bifurcation` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents feed continuous telemetry and state changes to `prismatic_bifurcation` for real-time analysis and receive alerts or intervention signals upon detection of critical instabilities.
-   **[Prismatic Monte Carlo (`prismatic_monte_carlo`)]**: Utilizes probabilistic simulations for uncertainty quantification in dynamic systems, complementing bifurcation analysis with risk assessments for potential state transitions.
-   **[Prismatic Nabla (`prismatic_nabla`)]**: Provides the foundational epistemic engine for Layer 3 (Epistemic Control) and integrates with the [Trinity Gate](#trinity-gate), making `prismatic_nabla` a critical dependency for advanced validation.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)]**: Acts as the symbolic reasoning engine for Layer 2 (Formal Verification), executing bifurcation rules and declarative logical checks.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Functions as a shared knowledge space, coordinating event streams and contributing to DIL's state management during complex decision processes.
-   **[Prismatic Algorithms (`prismatic_algorithms`)]**: `prismatic_bifurcation` extensively consumes algorithms from `prismatic_algorithms` for numerical analysis, signal processing, and mathematical operations required for detection.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Bifurcation detection serves as a critical early warning signal for potential [AI Alignment Problem](#ai-alignment-problem) issues, particularly those arising from unexpected changes in AI system behavior or goal pursuit.
-   **[App AI Evo Monitor (`app_ai_evo_monitor`)]**: Works in close integration with `app_ai_evo_monitor` to provide a holistic view of AI system evolution, with `prismatic_bifurcation` focusing on qualitative changes.
-   **[App AI Safety (`app_ai_safety`)]**: Critical bifurcations trigger safety protocols within `app_ai_safety`, potentially leading to emergency halts or automated remediation to prevent unsafe AI system states.
-   **[App AI Metacognitive (`app_ai_metacognitive`)]**: Metacognitive analysis of AI's reasoning processes can provide context for detected bifurcations, helping to understand the internal mechanisms leading to state transitions.
-   **[App AI Transparency (`app_ai_transparency`)]**: Maintains audit trails of all bifurcation detection events, analyses, and triggered interventions, ensuring full accountability and traceability.
-   **[Prismatic Annihilation (`prismatic_annihilation`)]**: Collaborates with `prismatic_annihilation` to detect and defend against epistemological attacks that could induce artificial or malicious bifurcations in knowledge systems.

### 3.1 Installation

Add to your `mix.exs`:

```elixir
def deps do
  [
    {:prismatic_bifurcation, in_umbrella: true}
  ]
end
```text

### 3.2 Quick Start

#### Basic Usage

```elixir
# Create a detector for Hopf bifurcations
detector = PrismaticBifurcation.detector(:hopf,
  frequency_threshold: 0.05,
  amplitude_threshold: 0.01
)

# Analyze time series data (e.g., AI agent's internal state variable)
{:ok, result} = PrismaticBifurcation.detect(detector, time_series)

# Check result
case result.bifurcation_type do
  :hopf ->
    IO.puts("Hopf bifurcation detected with confidence #{result.confidence}")
  :none ->
    IO.puts("No bifurcation detected")
end
```elixir

#### Multi-Detector Analysis

```elixir
# Define a set of detectors for a comprehensive analysis
detectors = [
  PrismaticBifurcation.detector(:saddle_node),
  PrismaticBifurcation.detector(:hopf),
  PrismaticBifurcation.detector(:crisis),
  PrismaticBifurcation.detector(:period_doubling)
]

# Analyze the time series across multiple bifurcation types
{:ok, consensus} = PrismaticBifurcation.Detection.multi_detect(detectors, time_series)

IO.puts("Primary: #{consensus.primary_detection.bifurcation_type}")
IO.puts("Consensus confidence: #{consensus.consensus_confidence}")
```text

#### Supreme Unified Engine (Full Platform Integration)

```elixir
alias PrismaticBifurcation.Supreme.UnifiedEngine

# Start the unified engine with formal verification and epistemic control enabled
{:ok, engine} = UnifiedEngine.start_link(
  enable_lean4: true,
  enable_prolog: true,
  enable_nabla: true,
  enable_stack_mode: true
)

# Perform a full analysis with a DIL envelope for robust decision-making
context = %{
  source: :production,
  session_id: "sess_123",
  agent_id: "bifurcation_monitor",
  epistemic_level: 5,
  confidence_threshold: 0.85,
  require_formal_verification: true,
  require_prolog_reasoning: true
}

{:ok, envelope} = UnifiedEngine.analyze_dil(engine, time_series, context)

# Envelope contains:
# - detection: Bifurcation detection results
# - formal_verification: Lean4 proof status
# - prolog_reasoning: Declarative classification
# - epistemic_analysis: NABLA axiom compliance
# - stack_mode_action: :continue | :checkpoint | :hard_stop | :fork_required
# - veto_decision: VETO authority evaluation
# - halt_recommendation: HALT optimality analysis
# - platform_impact: Severity and affected systems
```text

---

## 4. Module Reference

### 4.1 Layer 1: Detection Core

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `PrismaticBifurcation` | Main API entry point for detection and monitoring. | `detector/2`, `detect/3`, `monitor/3` |
| `PrismaticBifurcation.State` | Mathematical representation of system state. | `new/1`, `evolve/2`, `distance/2` |
| `PrismaticBifurcation.Attractor` | Analysis of system attractors and their stability. | `characterize/2`, `stability/1` |
| `PrismaticBifurcation.Types` | Definitions and classification of bifurcation types. | `classify/1`, `validate/1` |
| `PrismaticBifurcation.Detection` | Orchestrates multi-detector analysis and consensus. | `analyze/3`, `multi_detect/2` |

#### Detectors (Specialized Algorithms)

| Detector | Bifurcation Type | Detection Method |
|----------|------------------|------------------|
| `Detectors.SaddleNode` | Fixed point creation/annihilation | Eigenvalue analysis, Jacobian matrix. |
| `Detectors.Pitchfork` | Symmetry-breaking (subcritical/supercritical) | Nonlinear stability analysis, normal forms. |
| `Detectors.Hopf` | Onset of oscillations | Eigenvalue analysis, Fourier Transform, phase coherence. |
| `Detectors.Crisis` | Chaotic attractor destruction | Boundary analysis, Lyapunov exponents. |
| `Detectors.Codimension2` | Higher-order (e.g., Bogdanov-Takens, Cusp) | Multi-parameter space analysis, unfolding. |
| `Detectors.PeriodDoubling` | Route to chaos (Feigenbaum cascade) | Floquet multiplier analysis, return maps. |

#### Numerical Analysis Modules (Leveraging [prismatic_algorithms](#prismatic_algorithms))

| Module | Purpose | Key Algorithms |
|--------|---------|----------------|
| `Numerical.Statistics` | Higher-order moments & descriptive statistics. | Skewness, Kurtosis, Jarque-Bera tests. |
| `Numerical.DFA` | Long-range correlation detection. | Detrended Fluctuation Analysis (DFA). |
| `Numerical.Hurst` | Self-similarity and long-term memory. | R/S analysis, DFA, Variance methods. |
| `Numerical.SVD` | Matrix decomposition and pseudoinverse. | Full/Truncated SVD, Moore-Penrose pseudoinverse. |
| `Numerical.Entropy` | Complexity measures of time series. | Sample, Permutation, Spectral entropy. |
| `Numerical.RQA` | Recurrence plots for dynamic system analysis. | Recurrence plots, Determinism (DET), Laminarity (LAM). |
| `Numerical.CorrelationDimension` | Fractal dimension of chaotic attractors. | Grassberger-Procaccia algorithm. |
| `Numerical.Poincare` | Phase space analysis & first return maps. | Poincare sections, fixed points, stability analysis. |
| `Numerical.FFT` | Frequency domain analysis. | Fast Fourier Transform, Power spectrum, Windowing. |
| `Numerical.Hilbert` | Signal envelope and instantaneous phase. | Hilbert transform. |
| `Numerical.Lyapunov` | Chaos detection via exponent estimation. | Largest Lyapunov exponent, Lyapunov spectrum. |
| `Numerical.Matrix` | Fundamental matrix operations. | Multiply, Inverse, Eigenvalues. |

### 4.2 Layer 2: Formal Verification

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `Lean4.VerificationBridge` | Interface to [Lean4](#lean4) theorem prover for mathematical proofs. | `verify_bifurcation_type/2`, `verify_trinity_gate/1` |
| `Prolog.BifurcationRules` | Declarative logic rules for reasoning about bifurcations. | `classify_bifurcation/2`, `should_veto?/2` |
| `Mathematical.FormalVerification` | Orchestrates mathematical proofs for invariants and properties. | `prove_invariant/2` |
| `Mathematical.NxIntegration` | Provides seamless integration with [Nx](#nx) tensors for numerical computations in formal contexts. | `to_tensor/1`, `from_tensor/1` |

### 4.3 Layer 3: Epistemic Control

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `Epistemic` | High-level interpretation and analysis of bifurcation events. | `analyze_shift/2`, `confidence/1` |
| `Epistemic.VetoAuthority` | Implements a VETO mechanism for blocking unreliable or dangerous detections based on epistemic criteria. | `evaluate_veto/1` |
| `Decision.HaltDecision` | Optimizes and evaluates emergency halt decisions based on bifurcation analysis. | `evaluate_halt_optimality/2` |
| `Nabla.AxiomEnforcement` | Ensures compliance with the 7 [NABLA axioms](#nabla-infinity) for all bifurcation detections and decisions. | `enforce_all/1`, `check_axiom/2` |

### 4.4 Layer 4: Supreme Unified Engine (Platform Integration)

| Module | Description | Key Functions |
|--------|-------------|---------------|
| `Supreme.UnifiedEngine` | Coordinates full platform integration for analysis and intervention. | `analyze/3`, `analyze_dil/3`, `platform_status/1` |
| `Supreme.AIADIntegration` | Integrates with the AIAD framework for agent deployment and coordination. | `coordinate/2` |
| `Supreme.MCPServices` | Manages [MCP (Model Context Protocol)](#mcp-model-context-protocol) for consistent LLM context. | `register_tools/0` |
| `Supreme.StackModeIntegration` | Manages conversation stacks and hard stops in human-AI interaction. | `register_frame/3`, `check_hard_stop/2` |
| `Supreme.QualityGateIntegration` | Enforces platform quality gates for bifurcation-related decisions. | `validate/1` |
| `Supreme.NablaPipelineIntegration` | Integrates with NABLA's 16-level epistemic pipeline for deep analysis. | `process/2` |

### 4.5 Decision Integrity Layer (DIL)

All critical decisions flow through DIL-compliant `DecisionEnvelope` structures with 14 invariants:

| ID | Invariant | Description |
|----|-----------|-------------|
| I1 | Confidence Bounds | `0.0 <= confidence <= 1.0` |
| I2 | Uncertainty Bounds | `0.0 <= uncertainty <= 1.0` |
| I3 | Epistemic Cap | `confidence + uncertainty <= 1.0` |
| I4 | Temporal Ordering | `created_at <= validated_at <= published_at` |
| I5 | Source Provenance | Non-empty source identification |
| I6 | Decision Type Valid | Type in allowed enumeration |
| I7 | Payload Presence | Non-nil payload when decision made |
| I8 | Lineage Chain | Valid parent references |
| I9 | Semantic Consistency | Payload matches decision_type |
| I10 | Evidence Support | Confidence backed by evidence when > 0.8 |
| I11 | Uncertainty Sourced | Uncertainty has identified source |
| I12 | Version Monotonicity | Version strictly increases |
| I13 | Signature Valid | Cryptographic integrity when signed |
| I14 | Immutability Post-Seal | No mutations after sealing |

### 4.6 Supported Bifurcation Types

#### Codimension-1 Bifurcations
These are the most common and fundamental types, where the system's behavior changes due to a single parameter crossing a critical value.

| Type | Mathematical Signature | Detection Method |
|------|------------------------|------------------|
| **Saddle-Node** | An eigenvalue crosses the imaginary axis at zero. | Eigenvalue analysis of the Jacobian matrix. |
| **Transcritical** | Fixed points exchange stability as an eigenvalue crosses zero. | Based on `Detectors.SaddleNode` logic, observing exchange. |
| **Pitchfork** | A single fixed point splits into three as an eigenvalue crosses zero. | Symmetry-breaking analysis, normal forms. |
| **Hopf** | A pair of complex conjugate eigenvalues crosses the imaginary axis. | Fourier Transform, phase coherence, Floquet analysis. |
| **Period-Doubling** | A limit cycle (oscillation) doubles its period, route to chaos. | Floquet multiplier analysis, return maps. |

#### Codimension-2 Bifurcations
These involve the simultaneous crossing of two parameters at critical values, leading to richer and more complex dynamics.

| Type | Characteristics | Detection Method |
|------|-----------------|-----------|
| **Bogdanov-Takens** | Double-zero eigenvalue, leading to complex dynamics. | `Detectors.Codimension2` |
| **Cusp** | Associated with the merging of two saddle-node curves. | `Detectors.Codimension2` |
| **Double Hopf** | Two pairs of pure imaginary eigenvalues, leading to quasi-periodic behavior. | `Detectors.Codimension2` |
| **Hopf-Saddle-Node** | Involves the interaction of a Hopf and a saddle-node bifurcation. | `Detectors.Codimension2` |

#### Crisis Bifurcations
These represent sudden changes in the size or structure of a chaotic attractor, often leading to dramatic shifts in system behavior.

| Type | Characteristics | Detection Method |
|------|-----------------|-----------|
| **Boundary Crisis** | A chaotic attractor collides with an unstable fixed point/limit cycle on its basin boundary. | Boundary analysis, phase space reconstruction. |
| **Interior Crisis** | A chaotic attractor undergoes a sudden expansion or contraction within its basin. | Lyapunnov exponents, recurrence quantification analysis. |
| **Merging Crisis** | Multiple chaotic attractors merge into a single, larger attractor. | Attractor basin analysis, phase space geometry. |

---

## 5. Testing

### 5.1 Test Suite Overview

| Category | Files | Coverage | Purpose |
|----------|-------|----------|---------|
| Unit Tests | 45 | 100% | Function-level correctness testing for all algorithms and components. |
| Property Tests | 42 | 100% | Verification of mathematical invariants and edge cases using property-based testing. |
| Benchmark Tests | 25 | Performance | Continuous performance regression detection. |
| Integration Tests | 10 | Cross-module | Cross-module interaction and end-to-end pipeline validation. |
| Doctest Tests | 10 | Documentation | Ensures code examples in documentation are functional and correct. |
| **Total** | **132** | **100%** | Comprehensive validation of the engine's reliability and accuracy. |

### 5.2 Running Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Property-based tests only
mix test --only property

# Specific detector (e.g., Hopf bifurcation detector)
mix test test/prismatic_bifurcation/detectors/hopf_test.exs

# Benchmarks
mix bench.bifurcation
```text

---

## 6. Performance

### 6.1 Benchmarks (Example: 1000-point Time Series Analysis)

| Algorithm | Time (Typical) | Memory (Typical) |
|-----------|----------------|------------------|
| Statistics.skewness | ~0.5ms | ~8KB |
| DFA.dfa_exponent | ~10ms | ~50KB |
| Hurst.estimate | ~15ms | ~60KB |
| Entropy.sample_entropy | ~50ms | ~100KB |
| RQA.analyze | ~100ms | ~4MB |
| CorrelationDimension.grassberger_procaccia | ~150ms | ~500KB |
| SVD.decompose (100x100 matrix) | ~20ms | ~200KB |
| Poincare.find_intersections | ~5ms | ~20KB |
| PeriodDoubling.detect | ~30ms | ~100KB |

### 6.2 Detection Benchmarks

-   **Single Detection**: ~10-50ms (achieves target <100ms detection latency).
-   **Multi-Detector Analysis**: ~50-200ms.
-   **Real-time Monitoring**: <100ms latency for continuous stream analysis.
-   **Memory Usage**: <50MB per monitor process (efficient resource utilization).
-   **Throughput**: >1000 detections/second (scalable for high-frequency data streams).

---

## 7. Configuration

### Application Configuration

```elixir
config :prismatic_bifurcation,
  # Engine defaults
  default_confidence_threshold: 0.80, # Minimum confidence for a valid detection
  max_monitors: 100,                  # Maximum number of concurrent system monitors
  resource_limits: %{                 # Resource limits for spawned detector processes
    memory: 1_000_000_000,            # 1GB
    cpu: 0.8                          # 80% of a CPU core
  },

  # Platform integration
  blackboard_integration: true,       # Enable integration with Prismatic Blackboard
  auto_publish_detections: true,      # Automatically publish detections to PubSub
  audit_retention_hours: 24,          # How long to retain audit records of detections

  # Verification settings
  enable_lean4: true,                 # Enable Lean4 formal verification bridge
  enable_prolog: true,                # Enable Prolog reasoning engine
  enable_nabla: true,                 # Enable NABLA epistemic control layer
  enable_stack_mode: true             # Enable conversation stack mode for decisions
```

---

## 8. Dependencies

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities and types.
-   **[Prismatic Nabla (`prismatic_nabla`)](#prismatic_nabla)**: Provides Trinity Gate, epistemic engine, and NABLA axioms.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)](#prismatic_logic_prolog)**: For Prolog-based formal verification and reasoning.
-   **[Prismatic Blackboard (`prismatic_blackboard`)](#prismatic_blackboard)**: Shared knowledge state for DIL and epistemic control.
-   **[Prismatic Algorithms (`prismatic_algorithms`)](#prismatic_algorithms)**: Comprehensive library of numerical analysis algorithms.
-   **[Prismatic Evil (`prismatic_evil`)](#prismatic_evil)**: Dark epistemic pattern correlation for context.
-   **[Prismatic Safety (`prismatic_safety`)](#prismatic_safety)**: Quality Floor Guardian integration.
-   `jason` - JSON encoding/decoding.
-   `nimble_pool` - Connection pooling.
-   `libgraph` - Graph operations.
-   `telemetry` - Metrics and observability.

---

## 9. References

-   [Nonlinear Dynamics and Chaos - Strogatz, S. H.](https://www.amazon.com/Nonlinear-Dynamics-Chaos-Applications-Physics/dp/0738204556) (classic textbook)
-   [Elements of Applied Bifurcation Theory - Kuznetsov, Y. A.](https://www.springer.com/gp/book/9780387953213)
-   [Early Warning Signals for Critical Transitions - Scheffer, M. et al.](https://science.sciencemag.org/content/338/6105/344) (conceptual paper on critical transitions)
-   [Formal Methods in AI - Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/formal-methods-ai/)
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

## Supplementary Trees

- [`bench/`](./bench/README.md)

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_blackboard`](../prismatic_blackboard/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_logic_prolog`](../prismatic_logic_prolog/README.md)
- [`prismatic_monte_carlo`](../prismatic_monte_carlo/README.md)

### Used By

Apps that depend on this one:

- [`prismatic`](../prismatic/README.md)
- [`prismatic_algorithms`](../prismatic_algorithms/README.md)
- [`prismatic_manipulation`](../prismatic_manipulation/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Complex`
- `Mix.Tasks.Bench.Bifurcation`
- `PrismaticBifurcation`
- `PrismaticBifurcation.Alerting`
- `PrismaticBifurcation.Application`
- `PrismaticBifurcation.Attractor`
- `PrismaticBifurcation.BlackboardAdapter`
- `PrismaticBifurcation.Core.Behaviours.Detector`
- `PrismaticBifurcation.DIL`
- `PrismaticBifurcation.DIL.BidirectionalValidator`
- `PrismaticBifurcation.DIL.MycelialPropagation`
- `PrismaticBifurcation.DIL.NablaEpistemic`
- `PrismaticBifurcation.DIL.OrchestrateIntegration`
- `PrismaticBifurcation.DataPipeline`
- `PrismaticBifurcation.Decision`
- `PrismaticBifurcation.Decision.HaltDecision`
- `PrismaticBifurcation.DecisionEnvelope`
- `PrismaticBifurcation.DecisionEnvelope.Audit`
- `PrismaticBifurcation.DecisionEnvelope.Invariants`
- `PrismaticBifurcation.DecisionEnvelope.ValidationError`
- `PrismaticBifurcation.DecisionEnvelope.Validator`
- `PrismaticBifurcation.Detection`
- `PrismaticBifurcation.Detectors.Codimension2`
- `PrismaticBifurcation.Detectors.Crisis`
- `PrismaticBifurcation.Detectors.Hopf`
- `PrismaticBifurcation.Detectors.NeimarkSacker`
- `PrismaticBifurcation.Detectors.PeriodDoubling`
- `PrismaticBifurcation.Detectors.Pitchfork`
- `PrismaticBifurcation.Detectors.SaddleNode`
- `PrismaticBifurcation.Detectors.Transcritical`
- `PrismaticBifurcation.Engine`
- `PrismaticBifurcation.Engine.Supervisor`
- `PrismaticBifurcation.Ensemble`
- `PrismaticBifurcation.Epistemic`
- `PrismaticBifurcation.Epistemic.VetoAuthority`
- `PrismaticBifurcation.Infrastructure.PerformanceMonitor`
- `PrismaticBifurcation.Infrastructure.RealtimeValidator`
- `PrismaticBifurcation.Lean4.VerificationBridge`
- `PrismaticBifurcation.Mathematical.FormalVerification`
- `PrismaticBifurcation.Mathematical.NxIntegration`
- `PrismaticBifurcation.Mycelial.AdaptiveDetectorSelector`
- `PrismaticBifurcation.Mycelial.CrossDetectorLearning`
- `PrismaticBifurcation.Mycelial.DistributedConsensus`
- `PrismaticBifurcation.Nabla.AxiomEnforcement`
- `PrismaticBifurcation.Numerical.CorrelationDimension`
- `PrismaticBifurcation.Numerical.DFA`
- `PrismaticBifurcation.Numerical.Entropy`
- `PrismaticBifurcation.Numerical.FFT`
- `PrismaticBifurcation.Numerical.Hilbert`
- `PrismaticBifurcation.Numerical.Hurst`
- `PrismaticBifurcation.Numerical.Lyapunov`
- `PrismaticBifurcation.Numerical.Matrix`
- `PrismaticBifurcation.Numerical.Poincare`
- `PrismaticBifurcation.Numerical.RQA`
- `PrismaticBifurcation.Numerical.SVD`
- `PrismaticBifurcation.Numerical.Statistics`
- `PrismaticBifurcation.Numerical.TakensEmbedding`
- `PrismaticBifurcation.Prolog.BifurcationRules`
- `PrismaticBifurcation.State`
- `PrismaticBifurcation.Supreme`
- `PrismaticBifurcation.Supreme.AIADIntegration`
- `PrismaticBifurcation.Supreme.MCPServices`
- `PrismaticBifurcation.Supreme.NABLAPipelineIntegration`
- `PrismaticBifurcation.Supreme.QualityGateIntegration`
- `PrismaticBifurcation.Supreme.StackModeIntegration`
- `PrismaticBifurcation.Supreme.UnifiedEngine`
- `PrismaticBifurcation.Types`
- `PrismaticBifurcation.Wavelet.BifurcationBridge`
- `PrismaticBifurcation.Wavelet.DWT`
- `PrismaticBifurcation.Wavelet.WeakSignals`
<!-- /RDME:MODULE-INDEX -->
