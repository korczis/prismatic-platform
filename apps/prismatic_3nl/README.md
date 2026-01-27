# Prismatic 3NL

> Three Nested Layers (3NL) system providing advanced natural language processing capabilities for human-AI communication.

[![Elixir](https://img.shields.io/badge/Elixir-1.19+-purple.svg)]()
[![OTP](https://img.shields.io/badge/OTP-27+-blue.svg)]()
[![Status](https://img.shields.io/badge/Status-production-green.svg)]()
[![Domain](https://img.shields.io/badge/Domain-intelligence-blue.svg)]()

---

## Navigation

| Level | Document | Description |
|-------|----------|-------------|
| **Platform** | [CLAUDE.md](../../CLAUDE.md) | Complete platform documentation |
| **Repository** | [README.md](../../README.md) | Development setup and quick start |
| **Agents** | [AGENTS.md](../../AGENTS.md) | Platform agent ecosystem |
| **Apps Index** | [apps/README.md](../README.md) | All umbrella applications |

### App Documentation

| Document | Purpose |
|----------|---------|
| [README.md](./README.md) | User-facing overview (this file) |
| [CLAUDE.md](./CLAUDE.md) | Development and architecture guide |
| [AGENTS.md](./AGENTS.md) | Agent deployment patterns |

### Related Applications

| App | Relationship | Description |
|-----|--------------|-------------|
| [prismatic_core](../prismatic_core/) | Dependency | Core platform utilities |
| [prismatic_logic_prolog](../prismatic_logic_prolog/) | Dependency | L1 Logic Layer |
| [prismatic_blackboard](../prismatic_blackboard/) | Dependency | Shared knowledge base |
| [prismatic_nabla](../prismatic_nabla/) | Sibling | Epistemic uncertainty framework |

---

## Overview

`prismatic_3nl` implements the L3 Language Layer of the Three Nested Layers (3NL) system, providing advanced natural language processing capabilities including tokenization, named entity recognition, intent classification, sentiment analysis, and response generation.

### Three Nested Layers Architecture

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

### Key Features

- **NLP Engine**: Tokenization, POS tagging, semantic parsing
- **Named Entity Recognition**: Email, URL, phone, date, money, person, org, location
- **Intent Classification**: Pattern matching with confidence scoring
- **Sentiment Analysis**: Polarity detection with emotion recognition
- **Multi-Language Support**: EN, CS, DE, FR with translation capabilities
- **Context Management**: Multi-turn conversation tracking up to 100K tokens
- **Response Generation**: Template and LLM-based generation with streaming

---

## Quick Start

### Basic Usage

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
```

### Context Management

```elixir
# Create session context
{:ok, context} = Prismatic3NL.create_context("session_123", language: :en)

# Multi-turn conversation
{:ok, result1} = Prismatic3NL.process("Book a flight to Prague", context)
{:ok, result2} = Prismatic3NL.process("For tomorrow", context)
# System maintains context about Prague flight
```

### Streaming Responses

```elixir
Prismatic3NL.stream("Explain quantum computing", context, fn chunk ->
  IO.write(chunk)
end)
```

---

## Architecture

### Module Structure

```
apps/prismatic_3nl/
├── lib/
│   ├── prismatic_3nl.ex              # Main API module
│   └── prismatic_3nl/
│       ├── application.ex            # OTP Application
│       ├── telemetry.ex              # Metrics & monitoring
│       └── l3_language/
│           ├── nlp_engine.ex         # Core NLP processing
│           ├── context_manager.ex    # Conversation context
│           ├── intent_classifier.ex  # Intent recognition
│           └── response_generator.ex # Response generation
├── test/
│   └── prismatic_3nl/
└── mix.exs
```

### Intent Categories

| Category | Examples |
|----------|----------|
| Query | who, what, where, when, why, how |
| Command | create, delete, update, show |
| Navigation | go to, open, close |
| Conversation | greeting, farewell, thanks, apology |
| Confirmation | yes/no, agreement/disagreement |
| Domain | travel, weather, translation, calculation |

---

## Performance

| Metric | Target | Typical |
|--------|--------|---------|
| Response Time | <200ms | ~50-100ms |
| Tokenization | <50ms | ~5-10ms |
| Intent Classification | <50ms | ~1-5ms |
| Context Retrieval | O(1) | <1ms |
| Max Context Tokens | 100K | Variable |

---

## Testing

```bash
# Run all tests
cd apps/prismatic_3nl && mix test

# Run with coverage
mix test --cover

# Run specific layer tests
mix test.l1  # Logic layer
mix test.l2  # Learning layer
mix test.l3  # Language layer
```

---

## Configuration

```elixir
config :prismatic_3nl,
  default_language: :en,
  max_context_tokens: 100_000,
  context_ttl_ms: :timer.hours(24),
  cache_max_size: 100
```

---

## Dependencies

### Internal

- `prismatic_core` - Core platform utilities
- `prismatic_logic_prolog` - L1 Logic Layer
- `prismatic_blackboard` - Shared knowledge base

### External

- `nx` / `axon` - Neural network operations
- `jason` - JSON encoding
- `telemetry` - Metrics and monitoring
- `gen_stage` / `flow` - Streaming support

---

## Links

- **[Development Guide](./CLAUDE.md)** - Architecture and development details
- **[Agent Deployment](./AGENTS.md)** - Agent coordination patterns
- **[Platform Documentation](../../CLAUDE.md)** - Main platform docs

---

**Part of the [Prismatic Platform](../../README.md)** - Enterprise-grade unified intelligence operations platform.
