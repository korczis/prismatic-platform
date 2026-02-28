# 3NL Intelligence Processing Command

`command-spec yaml id: "3nl.v1" name: "3NL Intelligence Processing" version: "1.0.0" category: "intelligence" description: | Strategic command for Three-Layer Neural Learning (3NL) intelligence processing. Orchestrates L1 (Logic), L2 (Neural), and L3 (Linguistic) layers for unified intelligence analysis across the AIAD ecosystem. usage: "/3nl <subcommand> [options]" subcommands: - name: "process" description: "Process query through full 3NL pipeline" usage: "/3nl process <query> [--context <ctx>] [--fusion <strategy>]" - name: "analyze" description: "Deep analysis with all three layers" usage: "/3nl analyze <input> [--depth <level>]" - name: "status" description: "Show 3NL system status and health" usage: "/3nl status [--verbose]" - name: "config" description: "Configure 3NL processing parameters" usage: "/3nl config [--show | --set <key>=<value>]" options: - name: "--context" short: "-c" description: "Processing context (security, analysis, osint, general)" default: "general" - name: "--fusion" short: "-f" description: "Fusion strategy (weighted, consensus, cascade, ensemble, attention)" default: "weighted" - name: "--depth" short: "-d" description: "Analysis depth (1-14, corresponding to Nabla levels)" default: "7" - name: "--verbose" short: "-v" description: "Verbose output with layer details" default: false examples: - command: "/3nl process \"What security risks exist?\" --context security" description: "Security-focused 3NL analysis" - command: "/3nl analyze document.txt --depth 14" description: "Deep 14-level analysis" - command: "/3nl status --verbose" description: "Detailed system status" agents: primary: "3nl-coordinator.v1" supporting: - "3nl-l1-logic.v1" - "3nl-l2-neural.v1" - "3nl-l3-linguistic.v1" pipelines: - "3nl-process.pipe.md" enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: elixir_module: "Prismatic3NL.Command" mix_task: "mix 3nl" api_endpoint: "/api/3nl" metadata: author: "Prismatic Platform" created: "2025-12-24" tags: ["3nl", "intelligence", "nlp", "ml", "reasoning", "aiad-core"] priority: "critical"`

## Overview

The `/3nl` command provides strategic access to the Three-Layer Neural Learning system, enabling:

- **Unified Intelligence Processing**: Query analysis through all three cognitive layers -
**Adaptive Fusion**: 5 fusion strategies for optimal result synthesis - **Deep Analysis**: 14-level
Nabla-integrated epistemic processing - **Real-time Monitoring**: Circuit breaker and health
management

## Usage Patterns

### Quick Query Processing

```bash
/3nl process "Analyze this text for security implications"
```

### Full Analysis Pipeline

```bash
/3nl analyze /path/to/document --depth 14 --fusion attention
```

### System Monitoring

```bash
/3nl status --verbose
```

## Layer Capabilities

| Layer | Role | Capabilities | |-------|------|--------------| | **L1 Logic** | Symbolic Reasoning
| Facts, Rules, Prolog inference | | **L2 Neural** | Pattern Recognition | Embeddings,
Classification, Anomaly detection | | **L3 Linguistic** | Language Understanding | NER, Sentiment,
Response generation |

## Fusion Strategies

| Strategy | Description | Best For | |----------|-------------|----------| | `weighted` | Static
layer weights (default) | General queries | | `consensus` | Agreement-based fusion | High-confidence
needs | | `cascade` | Sequential layer processing | Complex analysis | | `ensemble` | Majority
voting | Robust predictions | | `attention` | Dynamic weight allocation | Adaptive processing |

## NO MERCY, NO DOUBTS Compliance

All 3NL processing adheres to the doctrine: - Zero incomplete processing - Full confidence
validation before output - Evidence-based reasoning chains - Verified results only

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
