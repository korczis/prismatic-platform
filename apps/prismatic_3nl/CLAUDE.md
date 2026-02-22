# CLAUDE.md - Prismatic 3NL (L3 Language Layer)

## Overview

`prismatic_3nl` implements the L3 Language Layer of the 3NL (Three Nested Layers) system, providing advanced natural language processing capabilities for human-AI communication.

## Architecture

### Three Nested Layers (3NL) System

```
+-------------------+     +-------------------+     +-------------------+
|   L1 Logic Layer  | <-> |  L2 Neural Layer  | <-> | L3 Language Layer |
|   (Reasoning)     |     |  (Deep Learning)  |     |    (NLP/NLU)      |
+-------------------+     +-------------------+     +-------------------+
        |                         |                         |
        v                         v                         v
  Formal Logic            Pattern Recognition      Natural Language
  Prolog Engine           Neural Networks          Understanding
  Symbolic AI             Embeddings               Generation
```

### L3 Language Layer Components

```
prismatic_3nl/
├── lib/
│   ├── prismatic_3nl.ex              # Main API module
│   ├── prismatic_3nl/
│   │   ├── application.ex            # OTP Application
│   │   ├── telemetry.ex              # Metrics & monitoring
│   │   └── l3_language/
│   │       ├── nlp_engine.ex         # Core NLP processing
│   │       ├── context_manager.ex    # Conversation context
│   │       ├── intent_classifier.ex  # Intent recognition
│   │       └── response_generator.ex # Response generation
└── test/
    └── prismatic_3nl/
        └── l3_language/
            ├── nlp_engine_test.exs
            ├── context_manager_test.exs
            ├── intent_classifier_test.exs
            └── response_generator_test.exs
```

## Core Components

### 1. NLP Engine (`Prismatic3NL.L3Language.NLPEngine`)

Core natural language processing engine providing:

- **Tokenization**: Text segmentation with position tracking
- **POS Tagging**: Part-of-speech classification
- **Named Entity Recognition**: Email, URL, phone, date, money, person, org, location
- **Semantic Parsing**: Sentence structure and meaning extraction
- **Sentiment Analysis**: Polarity detection with emotion recognition
- **Language Detection**: EN, CS, DE, FR support
- **Translation**: Cross-language text translation

```elixir
# Full NLP pipeline
{:ok, result} = NLPEngine.process("Hello world", context, opts)

# Individual operations
{:ok, tokens} = NLPEngine.tokenize("Hello world")
{:ok, tags} = NLPEngine.pos_tagging("The cat sat")
{:ok, entities} = NLPEngine.named_entity_recognition("Email me at test@example.com")
{:ok, semantic} = NLPEngine.semantic_parsing("The cat eats fish")
{:ok, sentiment} = NLPEngine.sentiment_analysis("I love this!")
{:ok, lang} = NLPEngine.detect_language("Bonjour")
```

### 2. Context Manager (`Prismatic3NL.L3Language.ContextManager`)

Conversation state and memory management:

- **Conversation History**: Multi-turn tracking with sliding window
- **Entity Persistence**: Cross-turn entity memory
- **User Profiles**: Preference and profile storage
- **Context Compression**: Automatic summarization for long conversations
- **Token Management**: Up to 100K token context window

```elixir
# Context lifecycle
{:ok, context} = ContextManager.create("session_123", language: :en)
{:ok, context} = ContextManager.add_turn(context_id, :user, "Hello")
{:ok, history} = ContextManager.get_history(context_id, limit: 10)
{:ok, window} = ContextManager.get_context_window(context_id)
```

### 3. Intent Classifier (`Prismatic3NL.L3Language.IntentClassifier`)

Intent recognition and routing:

- **Pattern Matching**: Fast regex-based classification
- **Confidence Scoring**: Probabilistic intent ranking
- **Entity Slot Filling**: Intent-specific entity extraction
- **Domain Boosting**: Specialized vocabulary handling
- **Context Disambiguation**: Multi-turn intent refinement

```elixir
# Classification
{:ok, result} = IntentClassifier.classify("Book a flight to Paris")
# => %{intent: :travel_booking, confidence: 0.85, ...}

# With entity extraction
{:ok, result} = IntentClassifier.classify_with_entities("Flight to London tomorrow")
# => %{intent: :travel_booking, entities: [...], slots: %{destination: "London", ...}}
```

**Supported Intent Categories**:
- Query: who, what, where, when, why, how
- Command: create, delete, update, show
- Navigation: go to, open, close
- Conversation: greeting, farewell, thanks, apology
- Confirmation: yes/no, agreement/disagreement
- Domain: travel, weather, translation, calculation

### 4. Response Generator (`Prismatic3NL.L3Language.ResponseGenerator`)

Dynamic response generation:

- **Template Responses**: Fast, deterministic for common patterns
- **LLM Integration**: Complex query handling
- **Streaming Output**: Real-time token-by-token delivery
- **Format Support**: Text, Markdown, HTML, JSON
- **Response Caching**: Efficient repeated query handling

```elixir
# Generation
{:ok, response} = ResponseGenerator.generate("Hello", context, intent: :greeting)

# Streaming
ResponseGenerator.stream("Explain AI", context, fn chunk -> IO.write(chunk) end)

# Plan inspection
{:ok, plan} = ResponseGenerator.plan("Hello", context)
# => %{strategy: :template, template: "Hello! How can I help?", ...}
```

## Main API (`Prismatic3NL`)

### Processing

```elixir
# Full processing pipeline
{:ok, result} = Prismatic3NL.process("Hello, how are you?", context, opts)

# Streaming
Prismatic3NL.stream("Tell me a story", context, fn chunk -> IO.write(chunk) end)

# Intent classification
{:ok, intent} = Prismatic3NL.classify_intent("Book a flight")

# Entity extraction
{:ok, entities} = Prismatic3NL.extract_entities("Email john@example.com")

# Sentiment analysis
{:ok, sentiment} = Prismatic3NL.analyze_sentiment("I love this!")

# Language detection
{:ok, :cs} = Prismatic3NL.detect_language("Dobrý den")

# Translation
{:ok, translated} = Prismatic3NL.translate("Hello", :en, :cs)
```

### Context Management

```elixir
{:ok, context} = Prismatic3NL.create_context("session_id", language: :en)
{:ok, context} = Prismatic3NL.get_context("session_id")
{:ok, context} = Prismatic3NL.update_context("session_id", %{domain: :travel})
```

### Response Generation

```elixir
{:ok, response} = Prismatic3NL.generate_response("What is AI?", context)
```

## Multi-Language Support

| Language | Code | Support Level |
|----------|------|---------------|
| English  | :en  | Full (Primary) |
| Czech    | :cs  | Full |
| German   | :de  | Full |
| French   | :fr  | Full |

## Performance Specifications

| Metric | Target | Typical |
|--------|--------|---------|
| Response Time | <200ms | ~50-100ms |
| Tokenization | <50ms | ~5-10ms |
| Intent Classification | <50ms | ~1-5ms |
| Context Retrieval | O(1) | <1ms |
| Max Context Tokens | 100K | Variable |
| Concurrent Requests | 1000+ | Unlimited |

## Integration Points

### L1 Logic Layer (via PrismaticLogicProlog)

```elixir
# Semantic parsing results can be sent to L1 for formal reasoning
{:ok, semantic} = NLPEngine.semantic_parsing("All cats are animals")
# => %{logical_form: "are(cats, animals)", ...}
```

### L2 Neural Layer (Future)

```elixir
# Neural network outputs will enhance NLP processing
# - Contextual embeddings for semantic similarity
# - Deep learning intent classification
# - Neural machine translation
```

### Agent Integration

```elixir
# Agents can use NLP for natural language interfaces
alias Prismatic3NL

def handle_user_message(message, context) do
  {:ok, result} = Prismatic3NL.process(message, context)

  case result.intent.intent do
    :command_create -> handle_create(result.entities)
    :query_what -> answer_question(result)
    _ -> generate_response(result)
  end
end
```

## Telemetry Events

```elixir
# NLP Engine
[:prismatic_3nl, :nlp_engine, :process]      # Full pipeline
[:prismatic_3nl, :nlp_engine, :tokenize]     # Tokenization
[:prismatic_3nl, :nlp_engine, :ner]          # Entity recognition

# Intent Classifier
[:prismatic_3nl, :intent_classifier, :classify]  # Classification

# Response Generator
[:prismatic_3nl, :response_generator, :generate]  # Generation

# Context Manager
[:prismatic_3nl, :context_manager, :create]   # Context creation
[:prismatic_3nl, :context_manager, :update]   # Context update

# Application
[:prismatic_3nl, :application, :start]        # Startup
```

### Accessing Metrics

```elixir
# Get all metrics
metrics = Prismatic3NL.Telemetry.metrics()

# Get component-specific metrics
nlp_metrics = Prismatic3NL.Telemetry.component_metrics(:nlp_engine)
```

## Configuration

```elixir
# config/config.exs
config :prismatic_3nl,
  default_language: :en,
  max_context_tokens: 100_000,
  context_ttl_ms: :timer.hours(24),
  cache_max_size: 100
```

## Testing

```bash
# Run all tests
cd apps/prismatic_3nl && mix test

# Run specific component tests
mix test test/prismatic_3nl/l3_language/nlp_engine_test.exs
mix test test/prismatic_3nl/l3_language/intent_classifier_test.exs

# Run with coverage
mix test --cover
```

## Usage Examples

### Basic Conversation

```elixir
# Create session
{:ok, _} = Prismatic3NL.create_context("user_123")

# Process user input
{:ok, result} = Prismatic3NL.process("Hello, I need help booking a flight", %{})

# Check intent
result.intent
# => %{intent: :help_request, confidence: 0.9, ...}

# Generate response
result.response
# => "I'd be happy to help! What destination are you looking for?"
```

### Multi-Turn Conversation

```elixir
alias Prismatic3NL.L3Language.ContextManager

# Create context
{:ok, _} = ContextManager.create("session_456", language: :en)

# Turn 1
{:ok, result1} = Prismatic3NL.process("Book a flight to Prague")
ContextManager.add_turn("session_456", :user, "Book a flight to Prague")
ContextManager.add_turn("session_456", :assistant, result1.response)
ContextManager.store_entity("session_456", %{type: :destination, value: "Prague"})

# Turn 2 - Context aware
{:ok, context} = ContextManager.get("session_456")
{:ok, result2} = Prismatic3NL.process("For tomorrow", context)
# The system knows we're talking about a flight to Prague
```

### Streaming Responses

```elixir
Prismatic3NL.stream("Explain quantum computing", %{}, fn chunk ->
  IO.write(chunk)
  # Outputs characters as they're generated
end)
```

## Dependencies

- `prismatic_core` - Core platform utilities
- `jason` - JSON encoding
- `telemetry` - Metrics and monitoring
- `gen_stage` / `flow` - Streaming support

## Related Documentation

- **[Main Platform](../../CLAUDE.md)** - Platform overview
- **[Agent System](../prismatic_agents/CLAUDE.md)** - Agent integration
- **[Logic Layer](../prismatic_logic_prolog/CLAUDE.md)** - L1 reasoning
- **[Core Utilities](../prismatic_core/CLAUDE.md)** - Shared components

---

*Part of the Prismatic Platform - Enterprise-grade AI Infrastructure*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
