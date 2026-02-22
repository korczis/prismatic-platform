+++
title = "Cross-Pollination Matrix Fragment"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "investigation", "agent", "elixir", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/cross-pollination-matrix.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "domain_name", "email_address", "integration_target", "ip_address", "person_name", "risk_threshold", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 3668
use_cases = ["Code snippet integration", "Reusable component", "Email intelligence gathering", "Compliance verification", "Data visualization"]
related_prompts = ["intelligence-fusion-patterns", "mycelial-pattern-template", "cross-domain-integration-patterns", "agent-workflow-optimization-patterns", "cross-domain-communication-protocols"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

**Category**: Pattern Analysis & Compatibility
**Version**: 1.0.0
**Domain**: Mycelial Network Intelligence

---

## Overview

The Cross-Pollination Matrix provides a systematic framework for analyzing pattern compatibility across different domains in the mycelial network. It enables intelligent routing of patterns to compatible targets and identifies potential adaptation requirements.

---

## Matrix Structure

### Domain Compatibility Matrix

```yaml
cross_pollination_matrix:
  version: "1.0.0"
  generated_at: "{iso8601_timestamp}"
  total_domains: {count}
  total_patterns: {count}

  compatibility_scale:
    native: 1.0      # Direct application, no adaptation
    high: 0.9        # Minor adaptations only
    moderate: 0.7    # Significant adaptation required
    low: 0.5         # Major restructuring needed
    incompatible: 0.0  # Cannot be propagated
```

### Primary Matrix View

```
                 | development | osint | quality | operations | storage | web | intelligence |
-----------------|-------------|-------|---------|------------|---------|-----|--------------|
development      |    1.00     | 0.65  |  0.95   |    0.80    |  0.75   | 0.85|    0.60      |
osint            |    0.65     | 1.00  |  0.55   |    0.70    |  0.80   | 0.60|    0.95      |
quality          |    0.95     | 0.55  |  1.00   |    0.85    |  0.70   | 0.80|    0.50      |
operations       |    0.80     | 0.70  |  0.85   |    1.00    |  0.90   | 0.75|    0.65      |
storage          |    0.75     | 0.80  |  0.70   |    0.90    |  1.00   | 0.85|    0.75      |
web              |    0.85     | 0.60  |  0.80   |    0.75    |  0.85   |1.00 |    0.55      |
intelligence     |    0.60     | 0.95  |  0.50   |    0.65    |  0.75   | 0.55|    1.00      |
```

---

## Domain Definitions

### Development Domain

```yaml
domain:
  id: "development"
  name: "Development & Code Quality"
  patterns_types:
    - "code-quality"
    - "testing"
    - "refactoring"
    - "architecture"
    - "performance"

  compatible_targets:
    high:
      - domain: "quality"
        compatibility: 0.95
        common_patterns: ["zero-warnings", "test-coverage", "linting"]
        adaptation: "minimal"

      - domain: "web"
        compatibility: 0.85
        common_patterns: ["component-structure", "state-management"]
        adaptation: "context-specific"

    moderate:
      - domain: "operations"
        compatibility: 0.80
        common_patterns: ["deployment-checks", "ci-cd"]
        adaptation: "environment-aware"

      - domain: "storage"
        compatibility: 0.75
        common_patterns: ["migration-patterns", "query-optimization"]
        adaptation: "backend-specific"

    low:
      - domain: "osint"
        compatibility: 0.65
        common_patterns: ["data-validation"]
        adaptation: "domain-translation"

      - domain: "intelligence"
        compatibility: 0.60
        common_patterns: ["pattern-matching"]
        adaptation: "significant"
```

### OSINT Domain

```yaml
domain:
  id: "osint"
  name: "Open Source Intelligence"
  patterns_types:
    - "investigation"
    - "reconnaissance"
    - "data-correlation"
    - "pivot-analysis"
    - "threat-assessment"

  compatible_targets:
    high:
      - domain: "intelligence"
        compatibility: 0.95
        common_patterns: ["correlation", "link-analysis", "temporal-analysis"]
        adaptation: "minimal"

      - domain: "storage"
        compatibility: 0.80
        common_patterns: ["data-indexing", "search-optimization"]
        adaptation: "query-format"

    moderate:
      - domain: "operations"
        compatibility: 0.70
        common_patterns: ["monitoring", "alerting"]
        adaptation: "context-shift"

      - domain: "development"
        compatibility: 0.65
        common_patterns: ["validation", "parsing"]
        adaptation: "abstraction"

    low:
      - domain: "web"
        compatibility: 0.60
        common_patterns: ["visualization"]
        adaptation: "ui-translation"

      - domain: "quality"
        compatibility: 0.55
        common_patterns: ["data-quality"]
        adaptation: "significant"
```

### Quality Domain

```yaml
domain:
  id: "quality"
  name: "Quality Assurance & Gates"
  patterns_types:
    - "quality-gates"
    - "static-analysis"
    - "code-review"
    - "test-automation"
    - "compliance"

  compatible_targets:
    high:
      - domain: "development"
        compatibility: 0.95
        common_patterns: ["all"]
        adaptation: "none"

      - domain: "operations"
        compatibility: 0.85
        common_patterns: ["deployment-gates", "health-checks"]
        adaptation: "operational-context"

    moderate:
      - domain: "web"
        compatibility: 0.80
        common_patterns: ["accessibility", "performance"]
        adaptation: "frontend-specific"

      - domain: "storage"
        compatibility: 0.70
        common_patterns: ["data-integrity", "consistency"]
        adaptation: "backend-specific"

    low:
      - domain: "osint"
        compatibility: 0.55
        common_patterns: ["data-validation"]
        adaptation: "domain-translation"

      - domain: "intelligence"
        compatibility: 0.50
        common_patterns: ["accuracy-metrics"]
        adaptation: "significant"
```

---

## Pattern Type Compatibility

### Pattern Categories

```yaml
pattern_types:
  - category: "structural"
    description: "Code organization and architecture patterns"
    cross_domain_score: 0.85
    best_targets: ["development", "web", "operations"]
    adaptation_requirements:
      - "namespace_translation"
      - "dependency_resolution"

  - category: "behavioral"
    description: "Runtime behavior and execution patterns"
    cross_domain_score: 0.70
    best_targets: ["operations", "storage"]
    adaptation_requirements:
      - "context_injection"
      - "error_handling_mapping"

  - category: "analytical"
    description: "Data analysis and correlation patterns"
    cross_domain_score: 0.75
    best_targets: ["osint", "intelligence", "storage"]
    adaptation_requirements:
      - "schema_mapping"
      - "query_translation"

  - category: "validation"
    description: "Quality and compliance validation patterns"
    cross_domain_score: 0.90
    best_targets: ["all"]
    adaptation_requirements:
      - "threshold_calibration"

  - category: "coordination"
    description: "Multi-agent and workflow patterns"
    cross_domain_score: 0.80
    best_targets: ["operations", "development", "intelligence"]
    adaptation_requirements:
      - "protocol_mapping"
      - "communication_channel_setup"
```

---

## Adaptation Rules

### Adaptation Strategies

```yaml
adaptation_strategies:
  namespace_translation:
    description: "Translate domain-specific namespaces"
    complexity: "low"
    automated: true
    example:
      from: "Prismatic.Development.Pattern"
      to: "Prismatic.Operations.Pattern"

  context_injection:
    description: "Inject domain-specific context"
    complexity: "medium"
    automated: true
    example:
      inject:
        - "domain_config"
        - "runtime_context"
        - "telemetry_prefix"

  schema_mapping:
    description: "Map data schemas between domains"
    complexity: "medium"
    automated: "partial"
    requires_review: true
    example:
      field_mappings:
        - source: "investigation_id"
          target: "analysis_id"
        - source: "target_email"
          target: "subject_identifier"

  threshold_calibration:
    description: "Adjust quality thresholds for target domain"
    complexity: "low"
    automated: true
    example:
      source_threshold: 0.95
      target_threshold: 0.90
      calibration_factor: 0.95

  protocol_mapping:
    description: "Map communication protocols"
    complexity: "high"
    automated: false
    requires_review: true
    manual_steps:
      - "Identify protocol differences"
      - "Create adapter layer"
      - "Validate bidirectional communication"
```

---

## Compatibility Scoring Algorithm

### Score Calculation

```elixir
defmodule Prismatic.Mycelial.CompatibilityScorer do
  @moduledoc """
  Calculates cross-pollination compatibility scores between domains.
  """

  @base_weights %{
    structural_similarity: 0.25,
    pattern_type_match: 0.30,
    adaptation_complexity: 0.20,
    historical_success: 0.25
  }

  @doc """
  Calculate compatibility score between source and target domains.
  """
  def calculate_score(source_domain, target_domain, pattern) do
    scores = %{
      structural: calculate_structural_similarity(source_domain, target_domain),
      pattern_match: calculate_pattern_type_match(pattern, target_domain),
      adaptation: calculate_adaptation_score(source_domain, target_domain, pattern),
      historical: calculate_historical_success(source_domain, target_domain)
    }

    weighted_score =
      scores.structural * @base_weights.structural_similarity +
      scores.pattern_match * @base_weights.pattern_type_match +
      scores.adaptation * @base_weights.adaptation_complexity +
      scores.historical * @base_weights.historical_success

    %{
      overall_score: Float.round(weighted_score, 3),
      component_scores: scores,
      recommendation: recommend_action(weighted_score),
      adaptation_required: weighted_score < 0.9
    }
  end

  defp calculate_structural_similarity(source, target) do
    # Compare domain structures
    source_traits = get_domain_traits(source)
    target_traits = get_domain_traits(target)

    common = MapSet.intersection(source_traits, target_traits)
    total = MapSet.union(source_traits, target_traits)

    MapSet.size(common) / MapSet.size(total)
  end

  defp calculate_pattern_type_match(pattern, target_domain) do
    pattern_category = pattern.category
    domain_categories = get_domain_pattern_categories(target_domain)

    if pattern_category in domain_categories do
      1.0
    else
      related_score(pattern_category, domain_categories)
    end
  end

  defp calculate_adaptation_score(source, target, pattern) do
    adaptations = required_adaptations(source, target, pattern)

    case length(adaptations) do
      0 -> 1.0
      1 -> 0.9
      2 -> 0.75
      3 -> 0.6
      _ -> 0.4
    end
  end

  defp calculate_historical_success(source, target) do
    case get_historical_propagations(source, target) do
      [] -> 0.7  # Default for no history
      history ->
        successful = Enum.count(history, &(&1.status == :success))
        successful / length(history)
    end
  end

  defp recommend_action(score) when score >= 0.9, do: :propagate_directly
  defp recommend_action(score) when score >= 0.7, do: :propagate_with_adaptation
  defp recommend_action(score) when score >= 0.5, do: :review_before_propagation
  defp recommend_action(_), do: :not_recommended

  # Placeholder implementations
  defp get_domain_traits(_domain), do: MapSet.new()
  defp get_domain_pattern_categories(_domain), do: []
  defp related_score(_category, _categories), do: 0.5
  defp required_adaptations(_source, _target, _pattern), do: []
  defp get_historical_propagations(_source, _target), do: []
end
```

---

## Matrix Visualization

### ASCII Matrix Display

```
CROSS-POLLINATION COMPATIBILITY MATRIX
======================================

Legend: [+++] Native (1.0) | [++] High (0.9+) | [+] Moderate (0.7+) | [-] Low | [X] Incompatible

           DEV   OSINT  QUAL   OPS   STOR   WEB   INTEL
        +------+------+------+------+------+------+------+
   DEV  | [+++]|  [-] | [++] |  [+] |  [+] | [++] |  [-] |
        +------+------+------+------+------+------+------+
  OSINT |  [-] | [+++]|  [-] |  [+] | [++] |  [-] | [++] |
        +------+------+------+------+------+------+------+
  QUAL  | [++] |  [-] | [+++]| [++] |  [+] | [++] |  [-] |
        +------+------+------+------+------+------+------+
   OPS  |  [+] |  [+] | [++] | [+++]| [++] |  [+] |  [-] |
        +------+------+------+------+------+------+------+
  STOR  |  [+] | [++] |  [+] | [++] | [+++]| [++] |  [+] |
        +------+------+------+------+------+------+------+
   WEB  | [++] |  [-] | [++] |  [+] | [++] | [+++]|  [-] |
        +------+------+------+------+------+------+------+
  INTEL |  [-] | [++] |  [-] |  [-] |  [+] |  [-] | [+++]|
        +------+------+------+------+------+------+------+

Optimal Paths:
  DEV -> QUAL -> OPS (0.95 -> 0.85)
  OSINT -> INTEL -> STOR (0.95 -> 0.75)
  WEB -> DEV -> QUAL (0.85 -> 0.95)
```

---

## Usage Examples

### Query Compatibility

```elixir
# Check compatibility for specific propagation
{:ok, score} = CompatibilityScorer.calculate_score(
  "development",
  "operations",
  %{category: "validation", id: "zero-warnings"}
)

# Result:
%{
  overall_score: 0.82,
  component_scores: %{
    structural: 0.75,
    pattern_match: 0.90,
    adaptation: 0.85,
    historical: 0.80
  },
  recommendation: :propagate_with_adaptation,
  adaptation_required: true
}
```

### Find Best Targets

```elixir
# Find optimal propagation targets for a pattern
{:ok, targets} = CrossPollinationMatrix.find_best_targets(
  pattern_id: "zero-warnings",
  source_domain: "development",
  min_score: 0.7,
  limit: 5
)

# Result:
[
  %{domain: "quality", score: 0.95, adaptation: false},
  %{domain: "web", score: 0.85, adaptation: true},
  %{domain: "operations", score: 0.80, adaptation: true}
]
```

### Plan Propagation Path

```elixir
# Plan multi-hop propagation path
{:ok, path} = CrossPollinationMatrix.plan_path(
  pattern_id: "investigation-pattern",
  source: "osint",
  target: "development",
  strategy: :highest_compatibility
)

# Result:
%{
  path: ["osint", "intelligence", "storage", "development"],
  cumulative_score: 0.72,
  adaptations_required: 2,
  estimated_success_rate: 0.85
}
```

---

## Integration Commands

```bash
# View compatibility matrix
/mycelialize matrix --view

# Check specific compatibility
/mycelialize matrix --source osint --target development

# Find propagation path
/mycelialize matrix --find-path --from osint --to web

# Update matrix with new data
/mycelialize matrix --refresh
```

---

**Fragment Version**: 1.0.0
**Compatibility**: AIAD 1.0+, Mycelial Network 1.0+
**Last Updated**: 2025-11-27

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
