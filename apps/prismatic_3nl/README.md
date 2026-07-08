# Aplikace prismatic_3nl — Třívrstvá kognitivní architektura (Prismatic 3NL - Three Nested Layers NLP System)

## 🇨🇿 Manažerské shrnutí

**prismatic_3nl** implementuje L3 jazykovou vrstvu inovativní architektury Three Nested Layers (3NL) — neuro-symbolického kognitivního modelu Prismatic Platform. Tento modul poskytuje pokročilé NLP a NLU schopnosti: tokenizaci, part-of-speech tagging, named entity recognition (e-maily, URL, telefony, data, finanční částky, osoby, organizace, lokace), klasifikaci intentů, fine-grained sentiment analysis, multi-jazyčnou podporu (EN, CS, DE, FR), context-aware management až 100K tokenů a streaming response generation. 3NL architektura kombinuje L1 logickou vrstvu (symbolické uvažování přes prismatic_logic_prolog), L2 neurální vrstvu (pattern recognition přes prismatic_nabla) a L3 jazykovou vrstvu (přirozený jazyk jako most mezi člověkem a strojem) — překonává tak omezení čistě symbolických nebo čistě konekcionistických systémů.

Z manažerského pohledu představuje prismatic_3nl primární komunikační rozhraní mezi lidmi a AI v rámci platformy. Efektivní lidsko-AI spolupráce vyžaduje robustní porozumění kontextu, řešení nejednoznačností a dynamické sledování konverzace — schopnosti, které tradiční pravidlové NLP systémy nedokážou poskytnout. Modul integruje rule-based templates pro deterministické odpovědi i externí LLM (přes prismatic_claude) pro komplexní úlohy, čímž optimalizuje rovnováhu mezi rychlostí, předvídatelností a flexibilitou. Performance targets jsou agresivní: <200ms response time, <50ms tokenizace, <50ms intent classification, O(1) context retrieval.

Strategická hodnota: prismatic_3nl je gateway pro veškerou natural language interakci napříč platformou — chat boty, kontextovou nápovědu, hlasové ovládání agentů, automatizovanou analýzu nestrukturovaných textových dat z OSINT zdrojů. Neuro-symbolická integrace s L1/L2 vrstvami umožňuje kombinovat formální uvažování (Prolog) s pattern recognition (neuronové sítě) skrze přirozený jazyk, což vytváří unikátní konkurenční výhodu pro decision support, due diligence reporting a real-time threat assessment. Soulad s AI Alignment principy zajišťuje, že NLP/NLG procesy respektují etické guidelines a lidské hodnoty.

## Original English content

# Prismatic 3NL (`prismatic_3nl`) - Three Nested Layers (3NL) NLP System

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)](https://elixir-lang.org/)
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)](https://www.erlang.org/)
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence-blue.svg)]()

## Abstract

`prismatic_3nl` implements the L3 Language Layer within the innovative Three Nested Layers (3NL) cognitive architecture of the Prismatic Platform. This module provides advanced natural language processing (NLP) and natural language understanding (NLU) functionalities, serving as the primary interface for seamless human-AI communication and interaction. Its capabilities encompass robust tokenization, part-of-speech tagging, named entity recognition, sophisticated intent classification, fine-grained sentiment analysis, multi-language support, and context-aware, streaming response generation. `prismatic_3nl` is critical for translating human intent into machine-actionable insights and vice-versa, fostering intuitive and efficient human-AI collaboration.

---

## 1. Theoretical Foundation

### 1.1 Problem Space

Effective human-AI collaboration hinges on robust and nuanced natural language understanding and generation. Traditional NLP approaches often struggle with context, ambiguity, and the dynamic nature of human communication. `prismatic_3nl` addresses these challenges by embedding advanced NLP/NLU capabilities within a neuro-symbolic cognitive architecture, drawing upon:

-   **Three Nested Layers (3NL) Cognitive Architecture:** This module is the L3 Language Layer of a holistic cognitive model.
    -   **L1 Logic Layer (Symbolic AI):** Handled by [prismatic_logic_prolog](#prismatic_logic_prolog), it focuses on formal reasoning, knowledge representation, and symbolic manipulation.
    -   **L2 Neural Layer (Connectionist AI):** Conceptually associated with [prismatic_nabla](#prismatic_nabla) (or similar neural processing modules), it handles pattern recognition, deep learning, and statistical inference.
    -   **L3 Language Layer (NLP/NLU):** Implemented by `prismatic_3nl`, it provides the natural language interface, translating human language into structured representations for L1/L2 and generating natural language responses. This layered approach aims to overcome the limitations of purely symbolic or connectionist systems.
-   **Natural Language Processing (NLP) & Natural Language Understanding (NLU):** Defines the core computational tasks involved in processing and understanding human language. `prismatic_3nl` implements key NLP/NLU tasks such as tokenization, part-of-speech (POS) tagging, semantic parsing, named entity recognition (NER), intent classification, and sentiment analysis, dealing with inherent linguistic ambiguities and context dependencies.
-   **Intent Classification & Semantic Parsing:** Focuses on inferring the user's communicative goal (intent) and converting natural language sentences into structured, machine-executable commands or data representations. This is crucial for enabling AI systems to respond meaningfully to human instructions.
-   **Context Management in Conversational AI:** The module implements sophisticated context management strategies to maintain coherence in multi-turn dialogues. This involves tracking conversation history, identifying salient entities, and understanding discourse structure, often leveraging a [MCP (Model Context Protocol)](#mcp-model-context-protocol) for state persistence.
-   **Neuro-Symbolic AI:** The overarching 3NL architecture implicitly aims for neuro-symbolic integration, combining the strengths of symbolic reasoning (L1) with the pattern recognition capabilities of neural networks (L2), all accessible through a natural language interface (L3).

---

## 2. Architecture & Design

`prismatic_3nl` functions as the Language Layer within the 3NL cognitive architecture, processing natural language inputs and generating coherent responses.

### 2.1 System Composition (Three Nested Layers Architecture)

```mermaid
graph TD
    subgraph Human-AI Interface
        A[User Input (Natural Language)] --> B{Prismatic 3NL (L3 Language Layer)};
        B --> C[NLP Engine];
    end

    subgraph "Prismatic 3NL (app_prismatic_3nl)"
        C -- Extracts Intent/Entities --> D[Intent Classifier];
        C -- Extracts Sentiment --> E[Sentiment Analyzer];
        D & E -- Processes --> F[Context Manager];
        F -- Stores State In --> G[Blackboard (prismatic_blackboard)];
        F -- Forwards Structured Query To --> H[L1 Logic Layer (prismatic_logic_prolog)];
        F -- Forwards Neural Tasks To --> I[L2 Neural Layer (prismatic_nabla)];
        H --> J[Reasoning Engine (Prolog)];
        I --> K[Neural Network / ML Models];
        J & K -- Return Structured Results To --> F;
        F -- Generates --> L[Response Generator];
        L -- Outputs --> M[AI Response (Natural Language)];
    end

    subgraph External Integrations
        L -- Leverages --> N[External LLM (e.g., prismatic_claude)];
    end

    style B fill:#fff,stroke:#333,stroke-width:2px
    style C fill:#fff,stroke:#333,stroke-width:2px
    style D fill:#fff,stroke:#333,stroke-width:2px
    style E fill:#fff,stroke:#333,stroke-width:2px
    style F fill:#fff,stroke:#333,stroke-width:2px
    style G fill:#fff,stroke:#333,stroke-width:2px
    style H fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style I fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style J fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style K fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style L fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
    style M fill:#fff,stroke:#333,stroke:#333,stroke:#333,stroke-width:2px
    style N fill:#fff,stroke:#333,stroke:#333,stroke-width:2px
```elixir

### 2.2 Key Features

-   **NLP Engine**: Provides core natural language processing functionalities including tokenization, Part-of-Speech (POS) tagging, and semantic parsing for diverse languages.
-   **Named Entity Recognition (NER)**: Identifies and classifies named entities such as emails, URLs, phone numbers, dates, monetary values, persons, organizations, and locations within natural language text.
-   **Intent Classification**: Advanced algorithms for recognizing user intent from natural language input, employing pattern matching, machine learning models, and confidence scoring.
-   **Sentiment Analysis**: Fine-grained sentiment detection (polarity, emotion recognition) for text, crucial for understanding user attitudes and context.
-   **Multi-Language Support**: Robust support for multiple languages (English, Czech, German, French) with integrated translation capabilities.
-   **Context Management**: Manages multi-turn conversation context, tracking salient information up to 100K tokens, leveraging [MCP (Model Context Protocol)](#mcp-model-context-protocol) for state persistence.
-   **Response Generation**: Dynamic response generation using both rule-based templates and advanced Large Language Models (via [prismatic_claude](#prismatic_claude)) with streaming capabilities for interactive dialogues.

---

## 3. Platform Integration & Usage

`prismatic_3nl` is the primary communication interface, enabling intuitive natural language interaction across the entire Prismatic Platform.

-   **[Prismatic API (`/api`)]**: All 3NL functionalities (intent classification, entity extraction, response generation) are exposed via the `prismatic_api`, allowing other services and external applications to leverage advanced NLP programmatically.
-   **[Prismatic Academy (`/academy`)]**: The Academy offers comprehensive modules on natural language processing, cognitive architectures, human-AI communication design, and advanced usage of `prismatic_3nl` for various applications.
-   **[Prismatic IDE (`/ide`)]**: Developers use the IDE to develop and test new NLP models, customize intent classifiers, create response generation templates, and fine-tune language understanding within the 3NL framework.
-   **[Prismatic Labs (`/labs`)]**: The Labs environment is utilized for stress-testing NLP models, evaluating the accuracy of intent classification and sentiment analysis under various conditions, and simulating complex multi-turn human-AI dialogues.
-   **[Prismatic Core (`prismatic_core`)]**: `prismatic_3nl` relies on `prismatic_core` for foundational utilities, ensuring consistent logging, telemetry integration, and adherence to platform-wide standards.
-   **[Prismatic Agents (`prismatic_agents`)]**: AI agents leverage `prismatic_3nl` to understand natural language commands, process unstructured information from various sources, and generate coherent, context-aware responses to human users or other agents.
-   **[Prismatic Web (`prismatic_web`)]**: The main web interface uses `prismatic_3nl` to power natural language user interfaces, chat bots, and contextual help systems, enhancing user experience and accessibility.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)]**: As the L1 Logic Layer, `prismatic_logic_prolog` receives structured queries and intents from `prismatic_3nl` and provides symbolic reasoning capabilities, forming a critical part of the 3NL architecture.
-   **[Prismatic Blackboard (`prismatic_blackboard`)]**: Functions as the shared knowledge space, storing and retrieving conversation context and shared data for the `prismatic_3nl`'s context manager, enabling persistent and coherent multi-turn interactions.
-   **[Prismatic Nabla (`prismatic_nabla`)]**: (Conceptual L2 Neural Layer) While not a direct dependency, `prismatic_3nl` is designed to interact with `prismatic_nabla` for advanced pattern recognition and machine learning capabilities that inform language understanding.
-   **[Prismatic Claude (`prismatic_claude`)]**: `prismatic_3nl` can integrate with `prismatic_claude` to leverage powerful external Large Language Models for enhanced response generation, translation, and advanced natural language tasks.
-   **[Prismatic AI Alignment Core (`prismatic_ai_alignment_core`)]**: Ensures that natural language understanding and generation adhere to ethical guidelines and human values, preventing biased responses or misinterpretations.
-   **[App AI Metacognitive (`app_ai_metacognitive`)]**: Metacognitive analysis of `prismatic_3nl`'s understanding processes can detect ambiguities or uncertainties in language interpretation, leading to more robust NLU.

### 3.1 Quick Start

#### Basic Usage

```elixir
# Full processing pipeline
{:ok, result} = Prismatic3NL.process("Hello, how are you?", context, opts)

# Intent classification
{:ok, intent} = Prismatic3NL.classify_intent("Book a flight to Prague")

# Entity extraction
{:ok, entities} = Prismatic3NL.extract_entities("Email john@example.com")

# Sentiment analysis
{:ok, sentiment} = Prismatic3NL.analyze_sentiment("I love this product!")

# Language detection
{:ok, :cs} = Prismatic3NL.detect_language("Dobry den")

# Translation
{:ok, translated} = Prismatic3NL.translate("Hello", :en, :cs)
```text

#### Context Management

```elixir
# Create session context
{:ok, context} = Prismatic3NL.create_context("session_123", language: :en)

# Multi-turn conversation
{:ok, result1} = Prismatic3NL.process("Book a flight to Prague", context)
{:ok, result2} = Prismatic3NL.process("For tomorrow", context)
# System maintains context about Prague flight
```text

#### Streaming Responses

```elixir
Prismatic3NL.stream("Explain quantum computing", context, fn chunk ->
  IO.write(chunk)
end)
```text

---

## 4. Key Modules

-   `Prismatic3NL.NLPEngine`: Core module for tokenization, POS tagging, and semantic parsing.
-   `Prismatic3NL.NamedEntityRecognition`: Identifies and classifies various named entities in text.
-   `Prismatic3NL.IntentClassifier`: Algorithms for classifying user intent.
-   `Prismatic3NL.SentimentAnalyzer`: Performs fine-grained sentiment analysis.
-   `Prismatic3NL.ContextManager`: Manages multi-turn conversation context, often using [prismatic_blackboard](#prismatic_blackboard).
-   `Prismatic3NL.ResponseGenerator`: Generates natural language responses, leveraging templates and external LLMs.
-   `Prismatic3NL.MultilanguageSupport`: Provides language detection and translation capabilities.

---

## 5. Performance

| Metric | Target | Typical |
|--------|--------|---------|
| Response Time | <200ms | ~50-100ms |
| Tokenization | <50ms | ~5-10ms |
| Intent Classification | <50ms | ~1-5ms |
| Context Retrieval | O(1) | <1ms |
| Max Context Tokens | 100K | Variable |

---

## 6. Testing

```bash
# Run all tests
cd apps/prismatic_3nl && mix test

# Run with coverage
mix test --cover

# Run specific layer tests
mix test.l1  # Logic layer
mix test.l2  # Learning layer
mix test.l3  # Language layer
```text

---

## 7. Configuration

```elixir
config :prismatic_3nl,
  default_language: :en,
  max_context_tokens: 100_000,
  context_ttl_ms: :timer.hours(24),
  cache_max_size: 100
```

---

## 8. Dependencies

### Internal

-   **[Prismatic Core (`prismatic_core`)](#prismatic_core)** - Core platform utilities.
-   **[Prismatic Logic Prolog (`prismatic_logic_prolog`)](#prismatic_logic_prolog)** - L1 Logic Layer, providing symbolic reasoning.
-   **[Prismatic Blackboard (`prismatic_blackboard`)](#prismatic_blackboard)** - Shared knowledge base for context management.
-   **[Prismatic Nabla (`prismatic_nabla`)](#prismatic_nabla)** - (Conceptual L2 Neural Layer) Integration point for advanced neural processing.

### External

-   `nx` / `axon` - Neural network operations.
-   `jason` - JSON encoding.
-   `telemetry` - Metrics and monitoring.
-   `gen_stage` / `flow` - Streaming support.

---

## 9. References

-   [Three Nested Layers (3NL) Cognitive Architecture - (Conceptual Paper)](https://example.com/3nl-architecture-paper) (placeholder, link may vary)
-   [Natural Language Processing - Wikipedia](https://en.wikipedia.org/wiki/Natural_language_processing)
-   [Neuro-Symbolic AI - IBM Research](https://www.ibm.com/blogs/research/2021/04/neuro-symbolic-ai/) (placeholder, link may vary)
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

## Benchmarks

See [bench/](bench/) for performance benchmarks and load tests.

## Related Applications

### Direct Dependencies

Apps this one builds on:

- [`prismatic_blackboard`](../prismatic_blackboard/README.md)
- [`prismatic_core`](../prismatic_core/README.md)
- [`prismatic_logic_prolog`](../prismatic_logic_prolog/README.md)


## Platform Documentation

Cross-cutting platform documentation and registries:

- [`CLAUDE.md`](../../CLAUDE.md) — Platform navigation hub (19-pillar doctrine, intelligent task routing)
- [`AGENTS.md`](../../AGENTS.md) — Agent ecosystem hub (552 agents, command patterns)
- [`.claude/AGENT_REGISTRY.md`](../../.claude/AGENT_REGISTRY.md) — Searchable agent catalog
- [`.claude/COMMAND_REGISTRY.md`](../../.claude/COMMAND_REGISTRY.md) — 228 AIAD commands + mix tasks
- [`.aiad/policies/`](../../.aiad/policies/) — Doctrine policies (RDME, NLLB, ZERO, SEAL, etc.)

<!-- RDME:MODULE-INDEX (auto-generated, do not edit) -->
## Module Index

- `Prismatic3NL`
- `Prismatic3NL.Application`
- `Prismatic3NL.Coordinator`
- `Prismatic3NL.FusionEngine`
- `Prismatic3NL.Integration.NI12CircuitBreaker`
- `Prismatic3NL.L1Logic`
- `Prismatic3NL.L1Logic.FactStore`
- `Prismatic3NL.L1Logic.InferenceEngine`
- `Prismatic3NL.L1Logic.PrologEngine`
- `Prismatic3NL.L1Logic.RuleManager`
- `Prismatic3NL.L1Logic.Supervisor`
- `Prismatic3NL.L2Learning`
- `Prismatic3NL.L2Learning.AdaptiveLearner`
- `Prismatic3NL.L2Learning.Core.Behaviour`
- `Prismatic3NL.L2Learning.Core.ModelRegistry`
- `Prismatic3NL.L2Learning.Core.Types`
- `Prismatic3NL.L2Learning.MemoryNetwork`
- `Prismatic3NL.L2Learning.Networks.Attention`
- `Prismatic3NL.L2Learning.Networks.CNN`
- `Prismatic3NL.L2Learning.Networks.RNN`
- `Prismatic3NL.L2Learning.Networks.Transformer`
- `Prismatic3NL.L2Learning.NeuralEngine`
- `Prismatic3NL.L2Learning.PatternRecognizer`
- `Prismatic3NL.L2Learning.Supervisor`
- `Prismatic3NL.L2Learning.Telemetry`
- `Prismatic3NL.L3Language.ContextManager`
- `Prismatic3NL.L3Language.ContextManager.Store`
- `Prismatic3NL.L3Language.IntentClassifier`
- `Prismatic3NL.L3Language.NLPEngine`
- `Prismatic3NL.L3Language.ResponseGenerator`
- `Prismatic3NL.Layers.L1AuthorityGuard`
- `Prismatic3NL.Layers.L1Logic`
- `Prismatic3NL.Layers.L2DependencyDetector`
- `Prismatic3NL.Layers.L2Neural`
- `Prismatic3NL.Layers.L3Linguistic`
- `Prismatic3NL.Layers.L3NormativeFilter`
- `Prismatic3NL.PerformanceMonitor`
- `Prismatic3NL.Pipeline`
- `Prismatic3NL.QeveBridge`
- `Prismatic3NL.Telemetry`
<!-- /RDME:MODULE-INDEX -->
