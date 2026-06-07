# AI Metacognitive — Engine metakognitivní analýzy (`app_ai_metacognitive`)

## 🇨🇿 Manažerské shrnutí

Tato aplikace je metakognitivní analytický engine pro AI systémy — provádí druhořádové reasoning o samotném procesu uvažování AI agentů, neboli „myšlení o myšlení". Aplikace umožňuje AI sebereflexi, introspekci jistoty, a odhady nejistoty, čímž zásadně zvyšuje vysvětlitelnost a důvěryhodnost AI rozhodnutí. Analyzuje reasoning traces (stopy uvažování) na kvalitu, koherenci, úplnost a strukturální integritu, detekuje cyklické argumentace, chybějící závislosti a důkazní mezery. Identifikuje 8 kognitivních biasů (confirmation, overconfidence, anchoring, availability, survivorship, framing, recency, hindsight) s konfidenčními skóre, vahami závažnosti a doporučenými strategiemi mitigace.

V praxi aplikace přijímá reasoning trace (sekvenci kroků typu observation/inference/conclusion s konfidencí a odkazy na důkazy), spustí pipeline kontrolu na kognitivní biasy, kvantifikuje nejistotu rozdělenou na epistemickou (redukovatelnou dalšími daty) a aleatorickou (inherentní náhodnost), buduje sebemodel z historie trace (silné stránky, slabiny, kalibrace), a validuje řetězec uvažování. Aplikace integruje napříč pilíři s NABLA (vynucování 7 axiomů včetně plurality signálů a povinné provenance), s alignment core (zarovnání hodnot), s aplikací AI safety (validace uvažování před safety-kritickými rozhodnutími), a s AI interpretability (kontrola koherence pro vysvětlení modelu). Skrze mycelial bridge se metakognitivní poznatky šíří napříč distribuovanou sítí AI agentů — samoreflexe není centralizovaným úzkým hrdlem, ale emergentní vlastností celé platformy. Pro provozovatele to znamená měřitelnou kontrolu nad tím, jak AI agenti reálně myslí.

## Original English content

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)

## Abstract

`app_ai_metacognitive` is a critical component for introspective AI governance within the Prismatic Platform. It functions as a second-order reasoning analysis engine, enabling AI systems to reason about their own reasoning processes. This module facilitates the detection of cognitive biases, quantifies uncertainty, builds dynamic self-models, and analyzes reasoning patterns, thereby profoundly enhancing AI explainability, trustworthiness, and adherence to foundational principles such as the NABLA axioms. It is a key enabler for advanced [AI Alignment Problem](#ai-alignment-problem) detection and self-correction.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

For Artificial Intelligence systems to achieve higher levels of autonomy, reliability, and human alignment, they must possess capabilities beyond mere first-order task execution. They need to understand, monitor, and regulate their own cognitive processes. `app_ai_metacognitive` addresses this by applying principles from metacognition, cognitive psychology, and epistemology to AI:

-   **Metacognition in AI:** Defined as "cognition about cognition" or "thinking about thinking," metacognition in AI involves self-awareness (monitoring one's own internal states), self-regulation (controlling one's own processes), and self-reflection (evaluating one's own performance). These capabilities are crucial for AI systems to detect their own errors, adapt learning strategies, and reason about their own limitations.
-   **Cognitive Biases in AI:** AI systems are susceptible to cognitive biases, often inherited from training data or emergent from algorithmic processes, which can lead to systematically flawed decision-making. This module leverages research into human cognitive biases to design detection signals and mitigation strategies applicable to AI reasoning traces, enhancing fairness and accuracy.
-   **Uncertainty Quantification (UQ):** Differentiating between various forms of uncertainty (e.g., epistemic uncertainty, reducible with more data/knowledge; aleatoric uncertainty, inherent randomness) is vital for robust AI. `app_ai_metacognitive` provides mechanisms to quantify these components, allowing AI to communicate its confidence and limitations more effectively.
-   **Self-Modeling in AI:** Enables AI systems to construct and maintain internal representations of their own architecture, current state, capabilities, and past performance. This self-model is dynamic, updating from reasoning traces, and is critical for self-diagnosis, adaptation, and complex planning.
-   **Epistemology in AI:** Investigates the nature of knowledge, justification, and belief within AI systems. By analyzing reasoning traces for evidence gaps, circularity, or missing dependencies, the module contributes to the epistemological soundness of AI's conclusions.
-   **AI Alignment & Ethics:** Metacognition is foundational for addressing the [AI Alignment Problem](#ai-alignment-problem). By enabling AI to introspect and self-regulate, it becomes possible to detect deviations from human values, self-correct, and adhere to ethical guidelines and foundational principles (like the [NABLA axioms](#nabla-infinity)) without constant external oversight.

---

## 2. Architecture & Design

`app_ai_metacognitive` functions as an introspective layer within the Prismatic Platform, analyzing the reasoning processes of AI agents and providing critical insights into their cognitive behavior.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Prismatic Platform
        A[AI Agent (prismatic_agents)] -- Reasoning Traces/Telemetry --> B{Metacognitive Analyzer};
        C[Prismatic Web (UI)] -- Queries Insights --> B;
    end

    subgraph "AI Metacognitive (app_ai_metacognitive)"
        B -- Ingests --> D[Reasoning Analysis Engine];
        D -- Detects --> E[Bias Detection Module];
        D -- Quantifies --> F[Uncertainty Quantification Module];
        D -- Builds --> G[Self-Modeling Component];
        D -- Validates --> H[Nabla Axiom Enforcer];
        D -- Generates --> I[Metacognitive Insights];
        I -- Propagates Via --> J[Mycelial Bridge];
    end

    subgraph Prismatic Platform Services
        I -- Visualized In --> C;
        I -- Exposed Via --> K[Prismatic API (/api)];
        I -- Audited By --> L[Prismatic AI Alignment Core];
        I -- Used In --> M[Prismatic IDE];
        I -- Monitored In --> N[Prismatic Labs (/labs)];
        D -- Core Utils --> O[Prismatic Core];
        A -- Benefits From --> I;
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **Reasoning Analysis**: Comprehensive analysis of AI reasoning traces for quality, coherence, completeness, and structural integrity, detecting circular reasoning, missing dependencies, and evidence gaps.
-   **Bias Detection**: Identifies 8 key cognitive biases (Confirmation, Overconfidence, Anchoring, Availability, Survivorship, Framing, Recency, Hindsight) with associated confidence scores, severity weights, and suggested mitigations.
-   **Uncertainty Quantification**: Separates and quantifies epistemic (reducible) and aleatoric (inherent) uncertainty components within AI decisions, enhancing reliability.
-   **Self-Modeling**: Dynamically builds and refines internal self-models from AI reasoning trace history, identifying an agent's strengths, weaknesses, and preferred cognitive patterns.
-   **Reasoning Validation**: Advanced mechanisms to detect logical fallacies, inconsistencies, and structural issues within AI's problem-solving processes.
-   **NABLA Axiom Compliance**: Continuously validates AI operations and reasoning against the 7 foundational [NABLA axioms](#nabla-infinity), ensuring adherence to core principles.

---

## 3. Platform Integration & Usage

`app_ai_metacognitive` provides crucial self-awareness and self-regulation capabilities, fostering more robust, transparent, and aligned AI systems within the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Metacognitive insights (e.g., detected biases, uncertainty scores, self-model reports) are exposed via the `prismatic_api`, enabling programmatic access and integration with other governance systems.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers specialized modules on AI psychology, metacognition, cognitive biases in AI, and advanced techniques for building self-aware and self-regulating AI systems.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to visualize AI reasoning traces, debug detected biases, and refine agent architectures based on metacognitive insights, facilitating the development of more robust AI.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for simulating complex AI thought processes, stress-testing bias detection algorithms under various conditions, and validating the accuracy of uncertainty quantification.
-   **[Prismatic Core (`prismatic_core`)]**: `app_ai_metacognitive` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents managed by `prismatic_agents` are instrumented to provide their reasoning traces to `app_ai_metacognitive`, becoming subjects of introspective analysis for continuous self-improvement and alignment.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Metacognitive insights are directly fed into `prismatic_ai_alignment_core` to enhance [AI Alignment Problem](#ai-alignment-problem) detection, self-correction mechanisms, and the overall ethical governance of AI behavior.
-   **[App AI Interpretability (`app_ai_interpretability`)]**: Collaborates with interpretability modules by providing a deeper analysis of the underlying reasoning that leads to particular explanations or decisions, thereby enriching transparency.

### 3.1 Quick Start

```bash
# Run tests
mix test --app ai_metacognitive

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

---

## 4. Key Modules

-   `AppAiMetacognitive.Analyzer`: Coordinates the core analysis functions, processing reasoning traces.
-   `AppAiMetacognitive.BiasDetection`: Implements algorithms for identifying the 8 listed cognitive biases.
-   `AppAiMetacognitive.UncertaintyQuantification`: Separates and quantifies epistemic and aleatoric uncertainties.
-   `AppAiMetacognitive.SelfModel`: Constructs and maintains dynamic self-models of AI agents.
-   `AppAiMetacognitive.ReasoningValidation`: Detects logical fallacies, inconsistencies, and evidence gaps.
-   `AppAiMetacognitive.NablaAxiomEnforcer`: Validates reasoning processes against the NABLA axioms.
-   `AppAiMetacognitive.MycelialBridge`: Facilitates the propagation of metacognitive insights across the platform.

---

## 5. References

-   [Metacognition - Wikipedia](https://en.wikipedia.org/wiki/Metacognition)
-   [Cognitive Biases in AI - Towards Data Science](https://towardsdatascience.com/cognitive-biases-in-ai-a8b9821a719c) (placeholder, link may vary)
-   [Uncertainty Quantification in AI - NIST](https://www.nist.gov/artificial-intelligence/trustworthy-ai/uncertainty-quantification) (placeholder, link may vary)
-   [AI Alignment Problem - 80,000 Hours](https://80000hours.org/problem-profiles/ai-alignment/)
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

- [`prismatic_ai_alignment_core`](../prismatic_ai_alignment_core/README.md)

### Sibling Apps — AI Safety & Alignment

- [`prismatic_ai_alignment_core`](../prismatic_ai_alignment_core/README.md)
- [`ai_compliance_audit`](../ai_compliance_audit/README.md)
- [`ai_drift`](../ai_drift/README.md)
- [`app_ai_evo_monitor`](../app_ai_evo_monitor/README.md)
- [`app_ai_interpretability`](../app_ai_interpretability/README.md)
- `app_ai_metacognitive` _(this app)_
- [`app_ai_safety`](../app_ai_safety/README.md)
- [`app_ai_transparency`](../app_ai_transparency/README.md)
- [`app_ai_value_align`](../app_ai_value_align/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `AppAiMetacognitive`
- `AppAiMetacognitive.Analyzer`
- `AppAiMetacognitive.Application`
- `AppAiMetacognitive.AxiomEnforcer`
- `AppAiMetacognitive.BiasDetection`
- `AppAiMetacognitive.MycelialBridge`
- `AppAiMetacognitive.ReasoningPatterns`
- `AppAiMetacognitive.SelfModel`
- `AppAiMetacognitive.UncertaintyQuantification`
<!-- /RDME:MODULE-INDEX -->
