# Aplikace Prismatic Deduction — Deterministický logický a evidenční odvozovací engine (Prismatic Deduction)

## 🇨🇿 Manažerské shrnutí

### Co je `prismatic_deduction`

`prismatic_deduction` je deterministický a čistě funkcionální logický engine Prismatic Platformy, určený pro evidenční usuzování nad grafy tvrzení. Umožňuje konstrukci typovaných tvrzení (claims) se strukturou subjekt-predikát-objekt, vytváření vazeb mezi nimi (implies, contradicts, requires, supports) a systematickou detekci kontradikcí, chybějících předpokladů a implikovaných znalostí. Pravidlový stroj R1–R4 aplikuje předem definovaná deduktivní pravidla a generuje nálezy se závažností odvozenou z konfidence tvrzení a vah relací. Každé tvrzení nese atributy polarity (negace), modality (hypotetičnost, nutnost, možnost), konfidence v intervalu 0.0 až 1.0 a scope (rozsah platnosti). Tvrzení a relace tvoří orientovaný graf, jehož uzly i hrany jsou typované a auditovatelné.

### Pravidlový stroj R1–R4

Pravidlový stroj implementuje čtyři čistě funkcionální deduktivní pravidla. Pravidlo R1 (Implication Contradiction) detekuje kontradikci vznikající v implikačním řetězci, kdy tvrzení A implikuje tvrzení B, ale negace tvrzení B v grafu rovněž existuje. Pravidlo R2 (Direct Contradiction) označuje fundamentální explicitní logickou nekonzistenci mezi dvěma tvrzeními, ať už explicitně přes relaci `contradicts`, nebo skrze vzájemně se vylučující polaritu. Pravidlo R3 (Missing Requirement) hlásí kritickou závislostní mezeru, kdy tvrzení A vyžaduje tvrzení B, které však chybí. Pravidlo R4 (Implied Missing) navrhuje rozšíření znalostí — pokud A implikuje B a B chybí, je možné B přidat při dostatečném důkazu. Každý nález má vypočtenou závažnost dle vzorce kombinujícího konfidenci tvrzení a váhu relace.

### Integrace s formální verifikací a epistemickým rámcem

Modul je navržen jako základní komponenta pro integritu znalostních bází a vysoce důvěryhodné AI usuzování. Propojuje se s formální verifikací prostřednictvím Lean4 (`prismatic_lean4`) skrze theorem prover most (`Bridges.Lean4Bridge`) a Prologu (`prismatic_logic_prolog`) skrze exportér znalostní báze (`Prolog.Exporter`), s epistemickým rámcem NABLA (`prismatic_nabla`) pro práci s nejistotou, revizí přesvědčení a modální logikou, a s vrstvou Decision Integrity Layer (DIL) pro auditovatelné rozhodování. Šíření konfidence napříč grafem poskytuje kvantifikovatelnou míru spolehlivosti odvozených závěrů. Modální operátory v `Logic.Modal` umožňují vyjádřit nutnost, možnost a kontingenci, což rozšiřuje výrazovou sílu znalostní báze.

### Praktické využití a stav modulu

V praxi `prismatic_deduction` slouží AI agentům pro kontrolu konzistence, detekci znalostních mezer a podporu rozhodovacích procesů s matematickými zárukami. Každý nález je auditovatelně zapsán přes `prismatic_audit`, sdílen přes `prismatic_blackboard` skrze rámcový adaptér (`BlackboardAdapter`) a vystaven externě skrze `prismatic_api`. Streamovací pipeline (`Stream`) umožňuje deduktivní zpracování velkých dávek znalostí v reálném čase. Aktuální stav: přibližně 1203 testů, pokrytí 98 % a více, produkční nasazení, nulové dialyzer warnings, plné typespec pokrytí. Modul tvoří základní pilíř pro `prismatic_bifurcation` (analýza stability znalostních bází), `prismatic_annihilation` (obrana proti epistemologickým útokům) a `prismatic_ai_alignment_core` (zarovnání AI usuzování s lidskými hodnotami).

## Original English content

# Prismatic Deduction (`prismatic_deduction`) - Deterministic Logic & Evidential Reasoning Engine

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/status-production-green.svg)]()
[![Version](https://img.shields.io/badge/version-0.1.0-blue.svg)]()
[![Coverage](https://img.shields.io/badge/coverage-98%25+-brightgreen.svg)]()
[![Tests](https://img.shields.io/badge/tests-1203-blue.svg)]()
[![Domain](https://img.shields.io/badge/Domain-knowledge%20reasoning-blue.svg)]()

## Abstract

`prismatic_deduction` serves as a deterministic, pure-functional logic engine within the Prismatic Platform, providing comprehensive capabilities for evidential reasoning over claim graphs. It enables the rigorous construction of typed claims, establishes complex relationships, and systematically detects contradictions, missing requirements, and implied relationships through a sophisticated rule-based analysis system. Positioned as foundational for ensuring the integrity and coherence of knowledge bases, `prismatic_deduction` supports critical decision-making processes and seamlessly integrates with advanced formal verification, epistemic frameworks (NABLA), and [Decision Integrity Layer (DIL)](#dil-decision-integrity-layer) protocols for high-assurance AI reasoning.

---

## 1. Theoretical Foundation

### 1.1 Problem Statement

In complex, AI-driven systems, the ability to perform sound, verifiable logical reasoning over vast and dynamic knowledge bases is paramount. Ambiguity, inconsistencies, and incompleteness in knowledge can lead to flawed decisions and unreliable AI behavior. `prismatic_deduction` addresses these challenges by integrating principles from formal logic, knowledge representation, and computational epistemology:

-   **Deductive Reasoning & Formal Logic:** At its core, the module implements deductive reasoning, where conclusions necessarily follow from established premises (claims and rules). It leverages principles from propositional and predicate logic, providing a deterministic engine for applying inference rules to derive new knowledge or identify inconsistencies within a knowledge graph.
-   **Knowledge Representation (Claims & Graphs):** Knowledge is represented through a graph structure where nodes are "claims" (atomic, typed assertions with confidence) and edges are "relations" (e.g., `implies`, `contradicts`, `requires`, `supports`). This explicit representation facilitates the analysis of complex interdependencies and the detection of logical anomalies.
-   **Rule-Based Systems & Expert Systems:** The "R1-R4 rule engine" operates as a sophisticated rule-based system. It deterministically applies a predefined set of inference rules to the knowledge graph to identify logical violations (contradictions, missing requirements) or derive new, implied claims. This approach is central to building transparent and auditable expert systems.
-   **Evidential Reasoning & Confidence Propagation:** Claims and relations carry confidence scores. The deduction process propagates these confidence levels through the graph, allowing for the quantification of uncertainty in derived conclusions. This aligns with theories of evidential reasoning, providing a more nuanced understanding of the reliability of findings.
-   **Decision Integrity Layer (DIL) & Formal Verification:** `prismatic_deduction` is explicitly designed for integration with DIL for robust decision-making. Its conclusions can be subjected to formal verification using theorem provers like [Lean4](#lean4) ([prismatic_lean4](#prismatic_lean4)) and logic programming engines like [Prolog](#prismatic_logic_prolog), providing mathematical guarantees for correctness and logical soundness.
-   **Epistemic Logic & Modal Logic:** Integrates with the [NABLA epistemic framework](#prismatic_nabla) and supports modal logic operators ([PrismaticDeduction.Logic.Modal](./lib/prismatic_deduction/logic/modal.ex)) to reason about knowledge, belief, necessity, and possibility within the knowledge base, crucial for advanced AI reasoning.

---

## 2. Architecture & Design

`prismatic_deduction` functions as a deterministic logic engine, systematically analyzing claim graphs to identify logical implications, inconsistencies, and knowledge gaps.

### 2.1 System Composition

```mermaid
graph TD
    subgraph Knowledge Base Inputs
        A[External Data Adapters] --> B{Claims & Relations (Typed)};
        C[Blackboard (prismatic_blackboard)] --> B;
        D[AI Agents (prismatic_agents)] -- Assert Claims --> B;
    end

    subgraph "Prismatic Deduction (prismatic_deduction)"
        B -- Form --> E[Claim Graph];
        E -- Processed By --> F[Rule Engine (R1-R4)];
        F -- Generates --> G[Findings (Contradictions, Missing Req.)];
        F -- Generates --> H[Implied Claims];
        G & H -- Submitted For --> I[Formal Verification (Lean4 Bridge, Prolog Exporter)];
        I -- Uses --> J[DIL Adapter];
        J -- Checks Against --> K[NABLA Bridge (Epistemic Framework)];
        J -- Feeds To --> L[Audit Log (prismatic_audit)];
    end

    subgraph Prismatic Platform Services
        G & H -- Queryable Via --> M[Prismatic API (/api)];
        G & H -- Visualized In --> N[Prismatic Web (UI)];
        F -- Relies On --> O[Prismatic Algorithms (Graph Ops)];
        F -- Relies On --> P[Prismatic Core (Utilities)];
        I -- Interacts With --> Q[Prismatic Lean4];
        I -- Interacts With --> R[Prismatic Logic Prolog];
        K -- Integrates With --> S[Prismatic Nabla];
        L -- Informed By --> T[Prismatic AI Alignment Core];
        K -- Used By --> U[Prismatic Annihilation];
        F -- Used By --> V[Prismatic Bifurcation];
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
    style P fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style Q fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style R fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style S fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style T fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style U fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style V fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```

### 2.2 Key Features

-   **Claim Graph Representation**: Supports building dynamic, directed graphs of typed claims (atomic assertions with subject-predicate-object structure) and relations (implies, contradicts, requires, supports), each with associated confidence, polarity, modality, and scope.
-   **Deterministic Rule Engine (R1-R4)**: Executes a set of predefined, pure-functional inference rules (Implication Contradiction, Direct Contradiction, Missing Requirement, Implied Missing) to systematically analyze the claim graph.
-   **Contradiction Detection**: Rigorously identifies logical inconsistencies within the knowledge base, flagging explicit and implied contradictions between claims.
-   **Missing Requirements & Implied Knowledge**: Detects gaps in the knowledge base where required information is absent or where new knowledge can be deductively inferred.
-   **Confidence Propagation**: Propagates confidence scores and evidential weights through the graph during the deduction process, providing nuanced assessments of derived conclusions.
-   **Integration with Formal Verification**: Seamlessly exports knowledge graphs to [Prolog](#prismatic_logic_prolog) and integrates with [Lean4](#lean4) ([prismatic_lean4](#prismatic_lean4)) for mathematical proof generation and formal verification of deductive findings.
-   **Decision Integrity Layer (DIL) Compliance**: Designed for direct integration with DIL protocols, wrapping deductive findings in `DecisionEnvelope`s to ensure verifiable, auditable decision-making.
-   **Epistemic Framework Integration**: Bridges with the [NABLA epistemic framework](#prismatic_nabla) to enhance reasoning with uncertainty quantification, modal logic operators (necessity/possibility), and advanced epistemic analysis.

---

## 3. Platform Integration & Usage

`prismatic_deduction` is a foundational component for logical reasoning and knowledge integrity, underpinning critical AI and intelligence operations across the Prismatic Platform.

-   **[Prismatic API (`/api`)]**: Deductive services (building claim graphs, running rule engines, querying findings) are exposed via the `prismatic_api`, enabling programmatic access for various platform components and external applications.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers advanced modules on formal logic, knowledge representation, rule-based systems, evidential reasoning, and AI for logical deduction, using `prismatic_deduction` for practical exercises.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to build and visualize claim graphs, define new deduction rules, debug reasoning processes, and integrate with formal verification tools.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is crucial for stress-testing the rule engine's performance, simulating knowledge base evolution, and benchmarking the accuracy and completeness of deductive analyses under various conditions.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_deduction` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents utilize `prismatic_deduction` for logical reasoning, performing consistency checks on acquired information, identifying knowledge gaps, and supporting complex decision-making processes.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)]**: Serves as the L1 Logic Layer (in the 3NL architecture), with `prismatic_deduction` providing the higher-level graph representation and rule engine, exporting to Prolog for execution.
-   **[Prismatic Lean4 (`prismatic_lean4`)]**: Directly integrates for formal verification of deductive findings, generating mathematical proofs for logical soundness and correctness.
-   **[Prismatic Nabla (`prismatic_nabla`)]**: Provides the foundational epistemic framework, guiding `prismatic_deduction` in managing uncertainty, belief revision, and the reliability of claims.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Used as a dynamic, shared knowledge space for exchanging claims, relations, and deduction findings among multiple agents and components.
-   **[Prismatic Audit (`prismatic_audit`)]**: All deduction processes, generated findings, and integration with DIL are meticulously logged by `prismatic_audit`, providing a comprehensive and immutable audit trail for forensic purposes and compliance.
-   **[Prismatic Algorithms (`prismatic_algorithms`)]**: Leverages `prismatic_algorithms` for underlying graph operations, numerical analysis for confidence propagation, and other mathematical utilities.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures the logical integrity and alignment of AI reasoning processes with human values, detecting and resolving contradictions that could lead to misaligned AI behavior.
-   **[Prismatic Bifurcation (`prismatic_bifurcation`)]**: Can analyze the logical stability of knowledge bases, detecting "bifurcation points" where small changes in claims or rules lead to qualitatively different deductive outcomes.
-   **[Prismatic Annihilation (`prismatic_annihilation`)]**: Integrates findings from `prismatic_annihilation` to detect and defend against epistemological attacks that might introduce logical inconsistencies or subvert the integrity of the knowledge graph.

### 3.1 Quick Start

#### Creating Claims

```elixir
alias PrismaticDeduction.{Claim, Relation}

# Create a claim as an atomic assertion
{:ok, claim1} = Claim.new(%{
  id: "c1",
  subject: :alice,
  predicate: :age,
  object: 25,
  confidence: 0.9 # Confidence in the truth of the claim
})

# Claims can have polarity (negation), modality (hypothetical), and scope
{:ok, negative_hypothetical_claim} = Claim.new(%{
  id: "c3",
  subject: :bob,
  predicate: :is_admin,
  object: true,
  polarity: :neg,           # This claim asserts 'Bob IS NOT an admin'
  modality: :hypothetical,  # Within a hypothetical context
  confidence: 0.7,
  scope: {:scenario, "test_1"}
})
```

#### Building a Graph

```elixir
alias PrismaticDeduction.{Claim, Relation}

{:ok, claim1} = Claim.new(%{id: "c1", subject: :alice, predicate: :age, object: 25})
{:ok, claim2} = Claim.new(%{id: "c2", subject: :alice, predicate: :can_vote, object: true})
{:ok, relation} = Relation.new(%{
  from_id: "c1",
  to_id: "c2",
  type: :implies, # "Claim c1 implies Claim c2"
  weight: 0.8     # Strength of the implication
})

# Create an empty graph
graph = PrismaticDeduction.new_graph()
# Add claims to the graph
graph = PrismaticDeduction.add_claim(graph, claim1)
graph = PrismaticDeduction.add_claim(graph, claim2)
# Add relations to connect claims
{:ok, graph} = PrismaticDeduction.add_relation(graph, relation)
```

#### Running Deduction Rules

```elixir
# Build a graph (as above)
{:ok, graph} = PrismaticDeduction.build_graph([claim1, claim2], [relation])

# Run all predefined deduction rules (R1-R4) with default options
{updated_graph, findings} = PrismaticDeduction.run(graph)

# Run with custom thresholds and enabled rules
{updated_graph, findings} = PrismaticDeduction.run(graph,
  min_confidence: 0.8,    # Minimum confidence for a claim to be considered
  min_weight: 0.6,        # Minimum weight for a relation to be considered
  enable_r1: true,
  enable_r2: true,
  enable_r3: false,       # Disable R3 (Missing Requirement) for this run
  enable_r4: true
)

# Inspect findings (e.g., contradictions, missing requirements)
IO.puts("Contradictions: #{length(findings.contradictions)}")
IO.puts("Missing requirements: #{length(findings.missing_requirements)}")
IO.puts("Implied missing: #{length(findings.implied_missing)}")
```

---

## 5. Rule Definitions

`prismatic_deduction` implements a set of deterministic, pure-functional inference rules (R1-R4) to analyze the claim graph. Each rule identifies specific logical patterns, assigning a severity based on the implications.

| Rule | Name | Trigger Condition | Severity | Description |
|------|------|-------------------|----------|-------------|
| R1 | Implication Contradiction | Claim A implies Claim B, but the negation of Claim B also exists (explicitly or implicitly). | HIGH | Detects a logical contradiction arising from an implication chain. |
| R2 | Direct Contradiction | An explicit `contradicts` relation exists between two claims A and B, or two claims directly negate each other. | CRITICAL | Identifies a fundamental, explicit logical inconsistency within the knowledge base. |
| R3 | Missing Requirement | Claim A `requires` Claim B, but Claim B is absent from the knowledge graph. | HIGH | Flags a critical dependency gap, indicating incomplete information for a claim's validity. |
| R4 | Implied Missing | Claim A `implies` Claim B, but Claim B is absent from the knowledge graph. | MEDIUM | Suggests a potential knowledge expansion, where an implied claim could be added if supported by further evidence. |

### Severity Calculation

The severity of a finding is calculated based on the confidence of involved claims and the weight of relations:

-   **R1/R2**: `(confidence_a + confidence_b) * relation_weight / 2`
-   **R3**: `claim_confidence * relation_weight`
-   **R4**: `claim_confidence * relation_weight * 0.8` (softer than R3, as it's a suggestion rather than a strict requirement)

---

## 6. Integration Architecture

`prismatic_deduction` is designed for deep integration across the Prismatic Platform's advanced reasoning and knowledge management components.

| Integration | Module | Purpose | Status |
|-------------|--------|---------|--------|
| **DIL** | `PrismaticDeduction.DIL.Adapter` | Adapts deduction findings into [Decision Integrity Layer (DIL)](#dil-decision-integrity-layer) violations for auditable decisions. | Active |
| **Lean4** | `PrismaticDeduction.Bridges.Lean4Bridge` | Exports claim graphs and rules to [Lean4](#lean4) ([prismatic_lean4](#prismatic_lean4)) for formal verification proofs. | Active |
| **Prolog** | `PrismaticDeduction.Prolog.Exporter` | Exports the knowledge graph as a Prolog knowledge base for external symbolic reasoning engines ([prismatic_logic_prolog](#prismatic_logic_prolog)). | Active |
| **NABLA** | `PrismaticDeduction.Bridges.NablaBridge` | Integrates with the [NABLA epistemic framework](#prismatic_nabla) for advanced uncertainty management and belief revision. | Active |
| **Blackboard** | `PrismaticDeduction.BlackboardAdapter` | Facilitates memory frame sharing and knowledge coordination via [prismatic_blackboard](#prismatic_blackboard). | Active |
| **Modal Logic** | `PrismaticDeduction.Logic.Modal` | Provides operators for reasoning about necessity and possibility within the claim graph, enhancing expressiveness. | Active |
| **Storage** | `PrismaticDeduction.Storage` | Persistence of claim graphs and rules via [Prismatic Storage Core](#prismatic_storage_core) traits. | Active |
| **Stream** | `PrismaticDeduction.Stream` | Enables streaming deduction pipelines for large-scale, continuous knowledge processing. | Active |
| **Server** | `PrismaticDeduction.Server` | Implements a GenServer for stateful deduction operations, managing the knowledge graph in memory. | Active |

---

## 7. Configuration

### Rule Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `min_confidence` | `float()` | `0.7` | Minimum confidence for a claim to be included in deduction. |
| `min_weight` | `float()` | `0.5` | Minimum weight for a relation to be considered in inference. |
| `scope_strict` | `boolean()` | `false` | If `true`, rules only apply within the exact same scope. |
| `enable_r1` | `boolean()` | `true` | Enable Implication Contradiction detection. |
| `enable_r2` | `boolean()` | `true` | Enable Direct Contradiction detection. |
| `enable_r3` | `boolean()` | `true` | Enable Missing Requirement detection. |
| `enable_r4` | `boolean()` | `true` | Enable Implied Missing detection. |
| `evolution_mode` | `boolean()` | `true` | Enable integration hooks for evolutionary knowledge base updates. |

### Graph Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `index` | `map()` | `%{}` | Configuration for internal graph indexing (e.g., for faster lookups). |
| `evolution_hooks` | `boolean()` | `true` | Enable integration with [App AI Evo Monitor](../app_ai_evo_monitor/README.md) for graph evolution. |
| `blackboard_integration` | `boolean()` | `true` | Enable seamless sharing of graph state with [prismatic_blackboard](#prismatic_blackboard). |

---

## 8. Testing

### Test Suite Overview

| Category | Count | Description |
|----------|-------|-------------|
| Unit Tests | ~600 | Isolated tests for individual modules and functions, ensuring correctness of logic. |
| Integration Tests | ~300 | Tests cross-module interactions and end-to-end deduction pipelines. |
| Property Tests | ~150 | Uses property-based testing (e.g., StreamData) to verify mathematical and logical invariants across a wide range of inputs. |
| Benchee Tests | ~50 | Performance benchmark tests to detect regressions in rule execution and graph operations. |
| E2E Tests | ~100 | Full pipeline end-to-end tests for complex deduction scenarios. |
| **Total** | **~1203** | **98%+ coverage**, ensuring high reliability. |

### Running Tests

```bash
# Run all tests
mix test

# Run with coverage
mix test --cover

# Run property tests only
mix test --only property

# Run benchmarks
mix run -e "PrismaticDeduction.Bench.run()"
```

---

## 9. Dependencies

### Internal

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)**: Core platform utilities and types.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)](#prismatic_logic_prolog)**: For Prolog-based reasoning and knowledge base export.
-   **[Prismatic Lean4 (`prismatic_lean4`)](#prismatic_lean4)**: For formal verification using the Lean4 theorem prover.
-   **[Prismatic Nabla (`prismatic_nabla`)](#prismatic_nabla)**: Epistemic framework integration for uncertainty and belief management.
-   **[Prismatic Blackboard (`prismatic_blackboard`)](#prismatic_blackboard)**: Shared knowledge base for memory frame sharing.
-   **[Prismatic Storage Core (`prismatic_storage_core`)](#prismatic_storage_core)**: Persistence via storage traits.
-   **[Prismatic Algorithms (`prismatic_algorithms`)](#prismatic_algorithms)**: For graph operations and numerical analysis (e.g., confidence propagation).
-   `jason` - JSON encoding.

### External

-   `stream_data` - Property-based testing (test only).
-   `benchee` - Performance benchmarking (dev/test).

---

## 10. References

-   [Deductive Reasoning - Wikipedia](https://en.wikipedia.org/wiki/Deductive_reasoning)
-   [Knowledge Representation and Reasoning - Stanford Encyclopedia of Philosophy](https://plato.stanford.edu/entries/knowledge-representation-ai/)
-   [Rule-Based Systems - Wikipedia](https://en.wikipedia.org/wiki/Rule-based_system)
-   [Evidential Reasoning - Wikipedia](https://en.wikipedia.org/wiki/Evidential_reasoning)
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

## Related Applications


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `PrismaticDeduction`
- `PrismaticDeduction.Adapter`
- `PrismaticDeduction.Application`
- `PrismaticDeduction.BlackboardAdapter`
- `PrismaticDeduction.Bridges.Lean4Bridge`
- `PrismaticDeduction.Bridges.NablaBridge`
- `PrismaticDeduction.Claim`
- `PrismaticDeduction.DIL.Adapter`
- `PrismaticDeduction.Findings`
- `PrismaticDeduction.Graph`
- `PrismaticDeduction.Lean4.TheoremGenerator`
- `PrismaticDeduction.Logic.Modal`
- `PrismaticDeduction.Prolog.Exporter`
- `PrismaticDeduction.Relation`
- `PrismaticDeduction.Rules`
- `PrismaticDeduction.Server`
- `PrismaticDeduction.Storage`
- `PrismaticDeduction.Stream`
- `PrismaticDeduction.Util`
<!-- /RDME:MODULE-INDEX -->
