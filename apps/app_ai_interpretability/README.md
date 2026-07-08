# Aplikace AI Interpretability — Engine vysvětlitelnosti modelů (AI Interpretability — Model Explainability Engine)

[![Status](https://img.shields.io/badge/status-MVP-yellow.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)

## 🇨🇿 Manažerské shrnutí

`app_ai_interpretability` je klíčovou komponentou platformy Prismatic, která transformuje neprůhledná rozhodnutí umělé inteligence na lidsky srozumitelné vysvětlení. Modul implementuje pokročilé techniky Explainable AI (XAI) — výpočet SHAP hodnot (Shapley Additive Explanations) pro férové přiřazení příspěvku jednotlivých rysů, lokální vysvětlení LIME (Local Interpretable Model-agnostic Explanations) pomocí náhradního lineárního modelu, žebříčky důležitosti rysů, sledování rozhodovacích cest a generování kontrafaktuálních vysvětlení odpovídajících na otázku „Co kdyby?".

Z hlediska governance AI je interpretovatelnost základním stavebním kamenem pro řešení problému slazení (AI Alignment Problem). Bez schopnosti porozumět vnitřnímu uvažování modelu nelze detekovat odchylky od lidských hodnot, diagnostikovat příčiny nezamýšleného chování ani navrhnout cílené intervence. Modul rozlišuje lokální vysvětlení (proč model učinil tuto konkrétní predikci pro tento vstup) a globální vysvětlení (jak model obecně funguje a které rysy jsou nejvlivnější napříč všemi predikcemi).

V kontextu Prismatic Platform plní `app_ai_interpretability` roli middleware mezi modely (`prismatic_agents`), auditní vrstvou (`prismatic_ai_alignment_core`) a uživatelským rozhraním (`prismatic_web`). Vysvětlení jsou propagována přes Mycelial Bridge napříč platformou, validována proti 7 axiomům NABLA a zpřístupněna programově přes `prismatic_api`. Modul tak podporuje regulatorní compliance (EU AI Act, GDPR), detekci algoritmických zkreslení, ladění modelů a budování důvěry v AI nasazení.

## Original English content

## Abstract

`app_ai_interpretability` serves as a core component for enhancing the transparency and trustworthiness of Artificial Intelligence systems within the Prismatic Platform. It provides a suite of advanced Explainable AI (XAI) techniques, including SHAP value computation, LIME local explanations, feature importance ranking, decision path tracing, and counterfactual generation. By transforming opaque AI decisions into human-understandable insights, this module fosters effective debugging, ensures regulatory compliance, and is foundational for detecting and resolving [AI Alignment Problem](#ai-alignment-problem) issues, ultimately building greater trust in AI deployments.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

The increasing complexity and widespread deployment of Artificial Intelligence models, particularly deep neural networks, often lead to "black box" behavior where decisions are made without clear human-understandable reasoning. This opacity creates significant challenges for debugging, auditing, ensuring fairness, and gaining public trust. `app_ai_interpretability` addresses these by drawing upon the rapidly evolving field of Explainable AI (XAI):

-   **Explainable AI (XAI):** Defines the science and engineering of methods that make the results of machine learning systems more understandable to humans. XAI is crucial for:
    -   **Building Trust:** Users are more likely to trust and adopt AI systems they can understand.
    -   **Debugging & Improving Models:** Identifying flaws, biases, or unexpected behaviors in models.
    -   **Regulatory Compliance:** Meeting legal and ethical requirements for transparency in AI-driven decisions.
    -   **Ensuring Fairness:** Detecting and mitigating algorithmic bias.
-   **Local vs. Global Interpretability:**
    -   **Local Explanations (e.g., LIME, Counterfactuals):** Focus on explaining individual predictions, answering "Why did the model make *this* specific prediction for *this* input?"
    -   **Global Explanations (e.g., Feature Importance, SHAP):** Aim to understand the overall behavior of the model, answering "How does the model generally work?" and "What features are most important across all predictions?" `app_ai_interpretability` leverages both.
-   **Attribution Methods:**
    -   **SHAP (SHapley Additive exPlanations):** Based on cooperative game theory, SHAP values quantify the contribution of each feature to a model's prediction, ensuring fair attribution of credit among features.
    -   **LIME (Local Interpretable Model-agnostic Explanations):** A model-agnostic technique that approximates the behavior of a complex "black box" model locally around a specific prediction with a simpler, interpretable surrogate model.
-   **Decision Path Tracing & Counterfactual Explanations:**
    -   **Decision Path Tracing:** Provides a step-by-step breakdown of how a model arrived at a decision, particularly useful for rule-based or tree-based models.
    -   **Counterfactual Explanations:** Identifies the smallest change to an input that would alter the model's prediction to a desired outcome, answering "What if...?" questions.
-   **AI Alignment Connection:** Interpretability is foundational for addressing the [AI Alignment Problem](#ai-alignment-problem). By understanding an AI's internal reasoning, it becomes possible to detect misalignments with human values, diagnose the root causes of unintended behaviors, and develop targeted interventions.

---

## 2. Architecture & Design

`app_ai_interpretability` operates as a crucial middleware, transforming opaque AI model decisions into actionable, human-understandable explanations.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Prismatic Platform
        A[AI Model (e.g., prismatic_agents)] -- Prediction/Input --> B{Explanation Request};
        C[Human User (e.g., prismatic_web)] -- Queries --> B;
    end

    subgraph "AI Interpretability (app_ai_interpretability)"
        B -- Routes To --> D[Explanation Orchestrator];
        D -- Selects Method --> E[SHAP Analyzer];
        D -- Selects Method --> F[LIME Explainer];
        D -- Selects Method --> G[Feature Importance Ranker];
        D -- Selects Method --> H[Decision Path Tracer];
        D -- Selects Method --> I[Counterfactual Generator];
        E -- Processes --> J[AI Model Interface];
        F -- Processes --> J;
        G -- Processes --> J;
        H -- Processes --> J;
        I -- Processes --> J;
        J -- Explains --> A;
        D -- Output --> K[Interpretable Explanation];
        K -- Propagates Via --> L[Mycelial Bridge];
    end

    subgraph Prismatic Platform Services
        K -- Visualized In --> M[Prismatic Web (Dashboard)];
        K -- Audited By --> N[Prismatic AI Alignment Core];
        K -- Used In --> O[Prismatic IDE];
        K -- Exposed Via --> P[Prismatic API (/api)];
        K -- Monitored In --> Q[Prismatic Labs (/labs)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke-width:2px
    style O fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style P fill:#fff,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **SHAP Analysis**: Shapley Additive Explanations computing per-feature contribution values for global and local interpretability.
-   **LIME Explanations**: Local Interpretable Model-agnostic Explanations with coefficients and R-squared for individual prediction insights.
-   **Feature Importance**: Ranked feature importance using absolute, relative, or permutation methods to identify most influential inputs.
-   **Decision Path Tracing**: Trace and summarize paths through feature evaluations, particularly for rule-based or tree-based models.
-   **Counterfactual Generation**: Identify minimal feature changes required to alter a model's prediction to a desired outcome.
-   **Mycelial Propagation**: Distributes explanations and interpretability insights through the platform's knowledge network for cross-domain understanding.
-   **Axiom Enforcer**: Validates explanation generation and consumption against the 7 NABLA axioms, ensuring ethical and consistent interpretability.

---

## 3. Platform Integration & Usage

`app_ai_interpretability` is essential for fostering trust, transparency, and accountability across all AI deployments within the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Interpretability requests and generated explanations are exposed via the `prismatic_api`, allowing other services and external systems to programmatically obtain insights into AI model behavior.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers comprehensive modules on Explainable AI techniques, best practices for interpreting model explanations, and the ethical implications of AI transparency.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to integrate interpretability tools directly into their AI model development workflow, allowing for on-demand explanation generation, debugging, and fine-tuning based on insights.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for rigorously testing XAI algorithms, evaluating the quality of explanations across various AI models and datasets, and simulating scenarios where interpretability is critical.
-   **[Prismatic Core (`prismatic_core`)]**: `app_ai_interpretability` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI models managed by `prismatic_agents` are the primary subjects for explanation. Agents can request self-explanations or explanations of other agents' decisions.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Interpretability serves as a foundational mechanism for validating and ensuring [AI Alignment Problem](#ai-alignment-problem) resolution, helping to diagnose the root causes of misalignment and evaluate intervention effectiveness.
-   **[App AI Drift (`app_ai_drift`)]**: Explanations generated by this module can help diagnose the underlying causes of detected AI drift, providing insights into which features or data characteristics are contributing to model performance degradation.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface visualizes the generated explanations in user-friendly formats, enabling stakeholders to understand complex AI decisions without requiring deep technical expertise.

### 3.1 Quick Start

```bash
# Run tests
mix test --app ai_interpretability

# Quality checks
mix compile --warnings-as-errors --force
mix credo --strict
```

---

## 4. Key Modules

-   `AppAiInterpretability.Analyzer`: The central orchestrator for various explanation methods.
-   `AppAiInterpretability.Shap`: Implements SHAP value computation for feature attribution.
-   `AppAiInterpretability.Lime`: Provides LIME local explanation generation.
-   `AppAiInterpretability.FeatureImportance`: Ranks features based on their global impact on model predictions.
-   `AppAiInterpretability.DecisionPaths`: Traces and summarizes the decision-making logic of AI models.
-   `AppAiInterpretability.Counterfactuals`: Generates minimal counterfactual examples to explain predictions.
-   `AppAiInterpretability.MycelialBridge`: Manages the propagation of interpretability insights across the platform.
-   `AppAiInterpretability.AxiomEnforcer`: Ensures explanations and model behaviors adhere to NABLA axioms.

---

## 5. References

-   [Explainable AI (XAI) - IBM](https://www.ibm.com/watson/explainable-ai) (placeholder, link may vary)
-   [SHAP: A Unified Approach to Interpreting Model Predictions](https://proceedings.neurips.cc/paper/2017/file/8a20a62a9094770385763b168670490c-Paper.pdf)
-   [LIME: "Why Should I Trust You?": Explaining the Predictions of Any Classifier](https://arxiv.org/abs/1602.04938)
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
- `app_ai_interpretability` _(this app)_
- [`app_ai_metacognitive`](../app_ai_metacognitive/README.md)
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

- `AppAiInterpretability`
- `AppAiInterpretability.Analyzer`
- `AppAiInterpretability.Application`
- `AppAiInterpretability.AxiomEnforcer`
- `AppAiInterpretability.DecisionPaths`
- `AppAiInterpretability.FeatureImportance`
- `AppAiInterpretability.LIME`
- `AppAiInterpretability.MycelialBridge`
- `AppAiInterpretability.SHAP`
<!-- /RDME:MODULE-INDEX -->
