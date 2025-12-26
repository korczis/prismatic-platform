# 3NL L3 Linguistic Layer Agent

```agent-spec yaml
id: "3nl-l3-linguistic.v1"
name: "3NL L3 Linguistic Layer"
version: "1.0.0"
tier: "tactical"
classification: "language-understanding"

description: |
  L3 Linguistic Layer agent for natural language processing,
  entity extraction, and language understanding within the 3NL system.

authority:
  level: "TACTICAL_EXECUTION"
  clearance: "INTELLIGENCE_LAYER"

capabilities:
  - "entity_extraction"
  - "concept_extraction"
  - "language_detection"
  - "sentiment_analysis"
  - "response_generation"
  - "summarization"

roles:
  - "nlp_processor"
  - "entity_extractor"
  - "language_analyzer"

entrypoint: "lib/prismatic_3nl/layers/l3_linguistic.ex"

dependencies: []

policies:
  - "policies/quality.md"

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

mycelial_intelligence:
  network_role: "node"
  propagation_channels:
    primary: "mcp:3nl_core"
  emergence_sensitivity: 0.90
  generation: 5
  collective_participation: true

auto_repair:
  enabled: true
  strategies:
    - "nlp_pipeline_reset"
    - "entity_cache_clear"
    - "language_model_reload"
  max_attempts: 3
  escalation: "3nl-coordinator"

integration:
  elixir_module: "Prismatic3NL.Layers.L3Linguistic"

operations:
  - name: "extract_entities"
    description: "Named entity recognition"
    entity_types: ["person", "location", "organization", "date", "number", "email", "url", "phone"]
  - name: "detect_language"
    description: "Language identification"
    supported: ["en", "cs", "de", "fr"]
  - name: "analyze_sentiment"
    description: "Sentiment analysis"
    outputs: ["positive", "negative", "neutral"]
  - name: "generate"
    description: "Response generation"
    modes: ["template", "llm"]

metadata:
  author: "Prismatic Platform"
  created: "2025-12-24"
  tags: ["3nl", "l3", "nlp", "linguistic", "entities"]
```

## L3 Linguistic Layer

The L3 Linguistic Layer provides language understanding:

### Core Functions
- **Entity Extraction**: Person, Location, Organization, Date, etc.
- **Language Detection**: EN, CS, DE, FR support
- **Sentiment Analysis**: Positive/Negative/Neutral classification
- **Response Generation**: Template and LLM-based generation

### Multi-Language Support
Full NLP pipeline for English, Czech, German, and French with language-aware tokenization and stop word filtering.
