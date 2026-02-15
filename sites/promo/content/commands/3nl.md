+++
title = "/3nl"
weight = 2040
[extra]
category = "Framework"
description = "Three-layer neural linguistic processing and coordination"
syntax = "/3nl [options]"
authority = "L2+"
agent = "3nl-coordinator"
status = "Production"
usage = "low"
+++

## Overview

The **/3nl** command provides strategic access to the [Three-Layer Neural Learning](@/glossary/three-nl.md) (3NL) intelligence processing system within the Prismatic Platform. This framework orchestrates three distinct cognitive layers -- L1 (Logic), L2 (Neural), and L3 (Linguistic) -- to deliver unified intelligence analysis across the entire [AIAD](@/glossary/aiad.md) ecosystem. By decomposing complex analytical tasks into specialized processing domains and then fusing the results, the 3NL command enables a depth of analysis that no single processing paradigm can achieve in isolation.

The significance of the 3NL command lies in its role as the epistemic backbone of the platform's intelligence capabilities. Where traditional analysis tools operate through a single lens -- either rule-based reasoning, statistical pattern recognition, or natural language understanding -- the 3NL command synthesizes all three simultaneously. This multi-layered approach aligns with the platform's [NABLA Infinity](@/glossary/nabla-infinity.md) epistemic framework, which mandates signal plurality and contradiction preservation. Every query processed through the 3NL pipeline receives evaluation from multiple independent cognitive perspectives, ensuring that conclusions are robust, evidence-based, and resistant to single-point epistemic failures.

Within the broader architecture of the Prismatic Platform, the 3NL command serves as a foundational intelligence primitive. It is invoked both directly by operators seeking deep analysis capabilities and indirectly by other platform commands that require multi-layered cognitive processing. The command integrates tightly with the [Trinity Gate](@/glossary/trinity-gate.md) validation system and the 16-level epistemic pipeline (L0 through L13, plus Meta and Consciousness levels), providing the analytical substrate upon which higher-order intelligence operations are built.

## Usage

```bash
/3nl <subcommand> [options]
```

### Process a Query Through the Full 3NL Pipeline

```bash
/3nl process "What security risks exist in the authentication layer?" --context security
```

### Deep Multi-Level Analysis

```bash
/3nl analyze document.txt --depth 14 --fusion attention
```

### Check 3NL System Status

```bash
/3nl status --verbose
```

### Configure Processing Parameters

```bash
/3nl config --set fusion=ensemble
```

### Security-Focused Analysis with Cascade Fusion

```bash
/3nl process "Analyze supply chain dependencies for vulnerabilities" --context security --fusion cascade
```

## Options and Parameters

| Option | Short | Type | Default | Description |
|--------|-------|------|---------|-------------|
| `subcommand` | -- | string | -- | Action to perform: `process`, `analyze`, `status`, `config` |
| `--context` | `-c` | string | `general` | Processing context: `security`, `analysis`, `osint`, `general` |
| `--fusion` | `-f` | string | `weighted` | Fusion strategy: `weighted`, `consensus`, `cascade`, `ensemble`, `attention` |
| `--depth` | `-d` | integer | `7` | Analysis depth (1-14, corresponding to [NABLA](@/glossary/nabla-infinity.md) epistemic levels) |
| `--verbose` | `-v` | boolean | `false` | Verbose output with per-layer details and confidence scores |

## Authority and Access

| Property | Value |
|----------|-------|
| **Authority Level** | L2+ (Operational and above) |
| **Executing Agent** | `3nl-coordinator` |
| **Supporting Agents** | `3nl-l1-logic`, `3nl-l2-neural`, `3nl-l3-linguistic` |
| **Status** | Production |
| **Usage Frequency** | Low (specialized intelligence tasks) |
| **Category** | Framework |
| **Classification** | Critical Intelligence Infrastructure |
| **Elixir Module** | `Prismatic3NL.Command` |
| **Mix Task** | `mix 3nl` |
| **API Endpoint** | `/api/3nl` |

## Technical Implementation

The 3NL command is implemented as a multi-agent coordination pipeline. The `3nl-coordinator` agent orchestrates three specialized sub-agents, each responsible for one cognitive layer. Results from all three layers are combined through the selected fusion strategy before passing through [Trinity Gate](@/glossary/trinity-gate.md) validation.

```elixir
defmodule Prismatic3NL.Command do
  @moduledoc """
  Three-Layer Neural Learning command handler.
  Orchestrates L1 (Logic), L2 (Neural), and L3 (Linguistic) processing
  with configurable fusion strategies and depth control.
  """

  alias Prismatic3NL.{L1Logic, L2Neural, L3Linguistic, FusionEngine}

  @spec process(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def process(query, opts \\ []) do
    context = Keyword.get(opts, :context, :general)
    fusion = Keyword.get(opts, :fusion, :weighted)

    with {:ok, l1_result} <- L1Logic.analyze(query, context),
         {:ok, l2_result} <- L2Neural.analyze(query, context),
         {:ok, l3_result} <- L3Linguistic.analyze(query, context),
         {:ok, fused} <- FusionEngine.fuse([l1_result, l2_result, l3_result], fusion) do
      {:ok, %{
        result: fused,
        layers: %{logic: l1_result, neural: l2_result, linguistic: l3_result},
        confidence: fused.confidence,
        fusion_strategy: fusion
      }}
    end
  end
end
```

The three cognitive layers provide complementary analytical capabilities. The L1 Logic layer performs symbolic reasoning using facts, rules, and Prolog-style inference chains, excelling at deductive analysis and formal constraint validation. The L2 Neural layer handles pattern recognition through embeddings, classification models, and anomaly detection algorithms, identifying statistical regularities that rule-based systems miss. The L3 Linguistic layer provides natural language understanding through named entity recognition, sentiment analysis, and contextual response generation.

The fusion engine supports five distinct strategies for combining layer outputs. The **weighted** strategy applies static, pre-configured weights to each layer. The **consensus** strategy requires agreement across layers before establishing conclusions. The **cascade** strategy processes layers sequentially, with each layer refining the output of its predecessor. The **ensemble** strategy uses majority voting across layer outputs for robust predictions. The **attention** strategy dynamically allocates weights based on query characteristics and layer confidence scores.

## Workflow Integration

The 3NL command is most effective in scenarios that demand multi-perspective analysis. Security assessments benefit from the combination of rule-based vulnerability checks (L1), anomaly pattern detection (L2), and natural language threat intelligence processing (L3). OSINT operations leverage all three layers to cross-validate intelligence from diverse sources.

In a typical development workflow, the 3NL command is invoked during architectural reviews, security audits, and complex debugging sessions where surface-level analysis is insufficient. It integrates with the platform's [session lifecycle](@/glossary/session-discipline.md) system, meaning results are automatically persisted to session context for cross-session continuity.

The command is also invoked programmatically by higher-order platform operations, including [/archer-supreme](@/commands/archer-supreme.md) missions and [/aiad-auto-evolution](@/commands/aiad-auto-evolution.md) cycles, where deep multi-layered analysis is required before making critical decisions.

## Integration Points

| Component | Relationship |
|-----------|-------------|
| [Prismatic Agents](@/glossary/prismatic-agents.md) | Coordinated execution through `3nl-coordinator` and three layer agents |
| [Trinity Gate](@/glossary/trinity-gate.md) | All 3NL outputs validated through 4-layer Trinity Gate |
| [NABLA Infinity](@/glossary/nabla-infinity.md) | Depth parameter maps directly to 16-level epistemic pipeline |
| [Quality Gates](@/glossary/quality-gates.md) | Pre/post execution quality validation enforced |
| [Telemetry](@/glossary/telemetry.md) | Command execution [metrics](@/glossary/metrics.md) and layer performance tracking |
| [Quality DNA](@/glossary/quality-dna.md) | Results persisted for cross-session continuity |
| AIAD Registry | Command specification discovery and versioning |
| [Mycelial Network](@/glossary/mycelial-network.md) | Pattern propagation across agent ecosystem |

## Doctrine Compliance

All 3NL command operations are governed by the **[NO MERCY, NO DOUBTS](@/glossary/no-mercy-no-doubts.md)** doctrine with explicit enforcement at every processing stage:

- **NO MERCY**: Zero tolerance for incomplete layer processing. All three cognitive layers must complete successfully before fusion. Partial results are never returned. Fusion strategies must produce validated outputs or fail explicitly. No approximate or degraded results are permitted.
- **NO DOUBTS**: Full investigation before conclusions. Every 3NL output includes confidence scores from all three layers, provenance tracking for all reasoning chains, and explicit contradiction preservation when layers disagree. The NABLA axiom of Signal Plurality is enforced by requiring at minimum two independent layer signals before establishing any belief.

The command also enforces the Addiction Preservation principle: when L1 Logic and L2 Neural layers produce contradictory results, both signals are preserved in the output rather than being resolved prematurely. This ensures that downstream consumers receive the full epistemic picture.

## Best Practices

1. **Match fusion strategy to task type**: Use `weighted` for general queries, `consensus` when high confidence is essential, `cascade` for complex multi-step analysis, `ensemble` for robust predictions, and `attention` for adaptive processing where query characteristics should drive layer weighting.

2. **Set appropriate depth levels**: Depths 1-5 are suitable for quick assessments. Depths 6-10 provide comprehensive analysis. Depths 11-14 invoke the deepest epistemic processing and should be reserved for critical decisions due to increased processing time.

3. **Specify context explicitly**: The `--context` parameter significantly influences layer behavior. Security context activates threat-oriented processing patterns. OSINT context enables intelligence correlation modes. Omitting context defaults to general-purpose processing.

4. **Use verbose mode for debugging**: When 3NL results seem unexpected, enable `--verbose` to inspect per-layer outputs, confidence scores, and fusion weights. This reveals which layer drove the final conclusion and where disagreements occurred.

5. **Combine with Trinity Gate validation**: For critical decisions, ensure 3NL outputs pass through the full Trinity Gate (Structural, Logical, and Formal Necessity checks) before acting on conclusions.

## Related Commands

- [/seadf](@/commands/seadf.md) - Self-Evolving Autonomous Development Framework control and monitoring
- [/analyze](@/commands/analyze.md) - System architecture analysis with dependency mapping
- [/rc1-orchestrate](@/commands/rc1-orchestrate.md) - Complete RC1 delivery pipeline execution with ROC optimization
- [/inject](@/commands/inject.md) - AIAD injection coordination for pattern and agent deployment
- [/migrate](@/commands/migrate.md) - Safe migration planning with rollback strategies
- [/integrate](@/commands/integrate.md) - Cross-system integration design and implementation
- [/aiad-auto-evolution](@/commands/aiad-auto-evolution.md) - Self-evolving command specification with meta-evolution capabilities
