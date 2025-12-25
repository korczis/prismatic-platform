# 3NL Processing Pipeline

```pipeline-spec yaml
id: "3nl-process.v1"
name: "3NL Intelligence Processing Pipeline"
version: "1.0.0"
category: "intelligence"

description: |
  Core pipeline for Three-Layer Neural Learning (3NL) processing.
  Orchestrates parallel layer execution, cross-layer fusion, and
  epistemic validation through the Nabla framework.

trigger:
  commands:
    - "/3nl process"
    - "/3nl analyze"
  api_endpoints:
    - "POST /api/3nl/process"
    - "POST /api/3nl/analyze"
  programmatic:
    - "Prismatic3NL.process/2"
    - "Prismatic3NL.analyze/2"

stages:
  - id: "input_validation"
    name: "Input Validation"
    agent: "3nl-coordinator.v1"
    timeout: 5000
    actions:
      - validate_input_format
      - extract_context
      - determine_processing_mode
    on_failure: reject

  - id: "parallel_layer_execution"
    name: "Parallel Layer Execution"
    parallel: true
    stages:
      - id: "l1_logic"
        name: "L1 Logic Processing"
        agent: "3nl-l1-logic.v1"
        timeout: 30000
        actions:
          - extract_facts
          - apply_inference_rules
          - validate_logical_consistency
        circuit_breaker:
          enabled: true
          threshold: 3
          reset_timeout: 60000

      - id: "l2_neural"
        name: "L2 Neural Processing"
        agent: "3nl-l2-neural.v1"
        timeout: 30000
        actions:
          - generate_embeddings
          - recognize_patterns
          - detect_anomalies
        circuit_breaker:
          enabled: true
          threshold: 3
          reset_timeout: 60000

      - id: "l3_linguistic"
        name: "L3 Linguistic Processing"
        agent: "3nl-l3-linguistic.v1"
        timeout: 30000
        actions:
          - extract_entities
          - analyze_sentiment
          - generate_concepts
        circuit_breaker:
          enabled: true
          threshold: 3
          reset_timeout: 60000

  - id: "cross_layer_fusion"
    name: "Cross-Layer Fusion"
    agent: "3nl-coordinator.v1"
    timeout: 15000
    depends_on:
      - "l1_logic"
      - "l2_neural"
      - "l3_linguistic"
    actions:
      - collect_layer_results
      - apply_fusion_strategy
      - calculate_confidence
      - resolve_contradictions

  - id: "epistemic_validation"
    name: "Epistemic Validation"
    agent: "3nl-coordinator.v1"
    timeout: 10000
    depends_on:
      - "cross_layer_fusion"
    actions:
      - validate_nabla_axioms
      - check_trinity_gate
      - verify_provenance
    on_failure: reject_with_reason

  - id: "output_generation"
    name: "Output Generation"
    agent: "3nl-coordinator.v1"
    timeout: 5000
    depends_on:
      - "epistemic_validation"
    actions:
      - format_results
      - attach_confidence_scores
      - generate_reasoning_chain

fusion_strategies:
  weighted:
    l1_weight: 0.3
    l2_weight: 0.4
    l3_weight: 0.3
    default: true
  consensus:
    agreement_threshold: 0.7
    require_all_layers: true
  cascade:
    order: ["l1", "l2", "l3"]
    pass_threshold: 0.6
  ensemble:
    voting_method: "majority"
    min_voters: 2
  attention:
    dynamic_weighting: true
    context_aware: true

quality_gates:
  - name: "confidence_threshold"
    condition: "confidence >= 0.8"
    on_failure: "flag_low_confidence"
  - name: "trinity_validation"
    condition: "trinity_gate.passed"
    on_failure: "reject"
  - name: "axiom_compliance"
    condition: "nabla_axioms.all_satisfied"
    on_failure: "reject"

telemetry:
  enabled: true
  metrics:
    - "processing_time_ms"
    - "layer_confidence_scores"
    - "fusion_strategy_used"
    - "circuit_breaker_status"
  events:
    - "pipeline_started"
    - "layer_completed"
    - "fusion_completed"
    - "validation_result"

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory

mycelial_integration:
  enabled: true
  propagation_channel: "mcp:3nl_core"
  knowledge_sharing: true
  pattern_learning: true

metadata:
  author: "Prismatic Platform"
  created: "2025-12-24"
  tags: ["3nl", "pipeline", "intelligence", "fusion", "aiad-core"]
```

## Pipeline Architecture

```
┌─────────────────────────────────────────────────────────────────┐
│                    3NL PROCESSING PIPELINE                       │
├─────────────────────────────────────────────────────────────────┤
│  Stage 1: INPUT VALIDATION                                       │
│  ├── Validate format                                             │
│  ├── Extract context                                             │
│  └── Determine processing mode                                   │
├─────────────────────────────────────────────────────────────────┤
│  Stage 2: PARALLEL LAYER EXECUTION                               │
│  ┌─────────────┐  ┌─────────────┐  ┌─────────────┐              │
│  │  L1 LOGIC   │  │  L2 NEURAL  │  │ L3 LINGUIS  │              │
│  │             │  │             │  │             │              │
│  │ • Facts     │  │ • Embed     │  │ • Entities  │              │
│  │ • Inference │  │ • Patterns  │  │ • Sentiment │              │
│  │ • Validate  │  │ • Anomalies │  │ • Concepts  │              │
│  └──────┬──────┘  └──────┬──────┘  └──────┬──────┘              │
│         │                │                │                      │
│         └────────────────┼────────────────┘                      │
│                          ▼                                       │
├─────────────────────────────────────────────────────────────────┤
│  Stage 3: CROSS-LAYER FUSION                                     │
│  ├── Collect results                                             │
│  ├── Apply fusion strategy                                       │
│  ├── Calculate confidence                                        │
│  └── Resolve contradictions                                      │
├─────────────────────────────────────────────────────────────────┤
│  Stage 4: EPISTEMIC VALIDATION                                   │
│  ├── Nabla axiom validation                                      │
│  ├── Trinity Gate check                                          │
│  └── Provenance verification                                     │
├─────────────────────────────────────────────────────────────────┤
│  Stage 5: OUTPUT GENERATION                                      │
│  ├── Format results                                              │
│  ├── Attach confidence scores                                    │
│  └── Generate reasoning chain                                    │
└─────────────────────────────────────────────────────────────────┘
```

## Execution Modes

### Standard Processing
Full pipeline execution with all layers and validation.

### Fast Processing
Skip epistemic validation for low-stakes queries.

### Deep Analysis
Extended timeout with recursive layer feedback.

## Error Handling

| Error Type | Action |
|------------|--------|
| Layer timeout | Circuit breaker activation |
| Low confidence | Flag + continue |
| Trinity Gate failure | Reject output |
| Axiom violation | Reject with reason |

## Performance Targets

| Metric | Target | SLA |
|--------|--------|-----|
| Total latency | < 100ms | P95 |
| Layer execution | < 30ms each | P99 |
| Fusion | < 15ms | P99 |
| Throughput | > 100 req/s | Sustained |
