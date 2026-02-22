+++
title = "Mycelial Pattern Template"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "investigation", "agent", "elixir", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/mycelial-pattern-template.md"
provider = "any"
variables = ["customization_notes", "domain_name", "email_address", "integration_target", "ip_address", "person_name", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 1747
use_cases = ["Code snippet integration", "Reusable component", "Email intelligence gathering", "Elixir module generation", "Test pattern reference"]
related_prompts = ["cross-pollination-matrix", "intelligence-fusion-patterns", "agent-workflow-optimization-patterns", "green-beret-tactical-patterns", "advanced-osint-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Category**: Pattern Definition
**Version**: 1.0.0
**Domain**: Mycelial Network

---

## Pattern Definition Structure

Use this template to define mycelial patterns that can be discovered, propagated, and evolved across the network.

### Basic Pattern Structure

```yaml
pattern:
  id: "unique-pattern-identifier"
  name: "Human Readable Pattern Name"
  version: "1.0.0"
  domain: "source-domain"

  fingerprint:
    hash: "sha256:abc123..."
    created_at: "2025-11-27T00:00:00Z"
    updated_at: "2025-11-27T00:00:00Z"

  metadata:
    author: "agent-or-user-id"
    description: "Detailed pattern description"
    tags: ["tag1", "tag2", "tag3"]
    confidence: 0.95
    stability: "stable"  # stable | experimental | deprecated

  propagation:
    source_domain: "original-domain"
    target_domains: ["domain-a", "domain-b"]
    compatibility_score: 0.92
    adaptation_required: true

  evolution:
    generation: 1
    parent_id: null
    fitness_score: 0.87
    mutations: []
```

### Pattern Content Section

```elixir
# Pattern implementation code
defmodule PatternName do
  @moduledoc """
  Pattern: {pattern_name}
  Domain: {domain}
  Purpose: {description}
  """

  @pattern_spec %{
    id: "{pattern_id}",
    version: "{version}",
    confidence: {confidence}
  }

  def execute(input, opts \\ []) do
    # Pattern implementation
    {:ok, result}
  end

  def validate(input) do
    # Validation logic
    {:ok, validated}
  end

  def adapt(target_domain) do
    # Domain adaptation logic
    {:ok, adapted_pattern}
  end
end
```

### Success Metrics Block

```yaml
success_metrics:
  accuracy:
    threshold: 0.85
    current: 0.92
    trend: "improving"

  efficiency:
    threshold: 0.80
    current: 0.88
    trend: "stable"

  adaptability:
    threshold: 0.70
    current: 0.75
    trend: "improving"

  stability:
    threshold: 0.90
    current: 0.95
    trend: "stable"

  propagation_success:
    threshold: 0.90
    current: 0.94
    trend: "stable"
```

### Quality Gates

```yaml
quality_gates:
  pre_propagation:
    - name: "confidence_threshold"
      check: "pattern.confidence >= 0.7"
      blocking: true

    - name: "validation_passed"
      check: "pattern.validate() == :ok"
      blocking: true

    - name: "no_regressions"
      check: "regression_check(pattern) == :clean"
      blocking: true

  post_propagation:
    - name: "target_acceptance"
      check: "target.accept_rate >= 0.9"
      blocking: true

    - name: "health_maintained"
      check: "network.health >= 0.9"
      blocking: true
```

---

## Example: Code Quality Pattern

```yaml
pattern:
  id: "code-quality-zero-warnings"
  name: "Zero Warnings Pattern"
  version: "1.0.0"
  domain: "development"

  fingerprint:
    hash: "sha256:9f86d081884c7d659a2feaa0c55ad015..."
    created_at: "2025-11-27T10:00:00Z"
    updated_at: "2025-11-27T10:00:00Z"

  metadata:
    author: "archer-supreme"
    description: "Enforces zero compilation warnings across all code"
    tags: ["quality", "compilation", "enforcement"]
    confidence: 0.98
    stability: "stable"

  propagation:
    source_domain: "development"
    target_domains: ["testing", "ci-cd", "documentation"]
    compatibility_score: 0.95
    adaptation_required: false

  evolution:
    generation: 3
    parent_id: "code-quality-basic"
    fitness_score: 0.96
    mutations:
      - "Added MIX_ENV=prod check"
      - "Integrated Credo strict mode"

success_metrics:
  accuracy:
    threshold: 1.0
    current: 1.0
    trend: "stable"

  efficiency:
    threshold: 0.90
    current: 0.95
    trend: "improving"

quality_gates:
  pre_propagation:
    - name: "zero_warnings"
      check: "mix compile --warnings-as-errors"
      blocking: true
```

---

## Example: OSINT Investigation Pattern

```yaml
pattern:
  id: "email-pivot-investigation"
  name: "Email-based Pivot Investigation"
  version: "2.1.0"
  domain: "osint"

  fingerprint:
    hash: "sha256:e3b0c44298fc1c149afbf4c8996fb92427ae41e4..."
    created_at: "2025-11-20T08:00:00Z"
    updated_at: "2025-11-27T14:30:00Z"

  metadata:
    author: "email-intelligence-specialist"
    description: "Multi-vector investigation pivoting from email address"
    tags: ["osint", "email", "investigation", "pivot"]
    confidence: 0.91
    stability: "stable"

  propagation:
    source_domain: "osint"
    target_domains: ["social-media", "corporate-intelligence", "threat-assessment"]
    compatibility_score: 0.88
    adaptation_required: true

  evolution:
    generation: 5
    parent_id: "basic-email-lookup"
    fitness_score: 0.89
    mutations:
      - "Added breach correlation"
      - "Integrated social graph analysis"
      - "Added temporal pattern detection"
```

---

## Pattern Lifecycle States

```
DRAFT -> VALIDATED -> PROPAGATING -> ACTIVE -> EVOLVING -> DEPRECATED
   |         |            |            |          |
   v         v            v            v          v
REJECTED  FAILED    ROLLED_BACK   ARCHIVED   REPLACED
```

### State Transitions

| From | To | Trigger |
|------|----|---------|
| DRAFT | VALIDATED | Quality gates pass |
| VALIDATED | PROPAGATING | Propagation initiated |
| PROPAGATING | ACTIVE | Success rate >= 90% |
| ACTIVE | EVOLVING | Evolution cycle triggered |
| EVOLVING | ACTIVE | New generation accepted |
| ACTIVE | DEPRECATED | Better pattern available |
| Any | REJECTED/FAILED | Critical failure |

---

## Integration with Mycelial Commands

```bash
# Create pattern from template
/mycelialize create-pattern --template pattern-template.yaml

# Validate pattern
/mycelialize validate --pattern-id unique-pattern-identifier

# Propagate pattern
/mycelialize propagate --pattern-id unique-pattern-identifier --targets domain-a,domain-b

# Evolve pattern
/mycelialize evolve --pattern-id unique-pattern-identifier --generation next

# Check pattern status
/mycelialize status --pattern-id unique-pattern-identifier
```

---

## Best Practices

1. **Unique IDs**: Use descriptive, namespaced pattern IDs
2. **Version Semantics**: Follow semver for pattern versions
3. **Confidence Scores**: Only propagate patterns with confidence >= 0.7
4. **Quality Gates**: Always define both pre and post propagation gates
5. **Evolution Tracking**: Record all mutations and parent lineage
6. **Metrics**: Track all success metrics from creation
7. **Documentation**: Include comprehensive descriptions and tags

---

**Template Version**: 1.0.0
**Compatibility**: AIAD 1.0+, Mycelial Network 1.0+
**Last Updated**: 2025-11-27

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
