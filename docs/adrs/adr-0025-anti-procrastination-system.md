# ADR-0025: Anti-Procrastination System

**Date**: 2025-01-28  
**Status**: Accepted  
**Deciders**: Tidewave, korczis  

## Context

The HRA_00.md reflection identified a critical pattern: excessive documentation and meta-analysis without corresponding implementation. This creates "paper castles" - elaborate architectural plans that never materialize into working code.

## Problem

- **Documentation-Implementation Gap**: 55k+ insertions with only ~50% actual implementation
- **Meta-Work Substitution**: Reports, graphs, and analysis replacing core development work  
- **Completion Avoidance**: High-volume commits masking lack of functional deliverables
- **Cognitive Defense**: Using sophisticated analysis to avoid facing implementation challenges

## Decision

Implement an **Anti-Procrastination System** with these components:

1. **Implementation-First Rule**: No new ADR/docs without corresponding code
2. **Commit Quality Gates**: Automated validation that commits contain substantial implementation
3. **Reality Check Dashboard**: Live metrics showing doc-to-code ratio
4. **Action-Forcing Events**: Scheduled demos and deliverable checkpoints

## Implementation

### 1. Mix Task: Procrastination Detector

```elixir
# mix anti_proc.check
defmodule Mix.Tasks.AntiProc.Check do
  def run(_) do
    # Analyze recent commits for doc vs code ratio
    # Flag suspicious patterns (high doc, low implementation)
    # Generate actionable warnings
  end
end
```

### 2. Commit Hook: Implementation Gate

```bash
#!/bin/bash
# .git/hooks/pre-commit
if [ $(git diff --cached --name-only | grep -E '\.(md|txt)$' | wc -l) -gt 3 ] &&
   [ $(git diff --cached --name-only | grep -E '\.(ex|exs|heex)$' | wc -l) -lt 1 ]; then
  echo "❌ PROCRASTINATION ALERT: Too much documentation, not enough code"
  exit 1
fi
```

### 3. Dashboard Widget: Reality Metrics

```elixir
defmodule SigWeb.Components.RealityMetrics do
  def render(assigns) do
    ~H"""
    <div class="reality-check">
      <div class="metric">Doc/Code Ratio: {@doc_code_ratio}</div>
      <div class="metric">Implementation Debt: {@implementation_debt}</div>
      <div class="alert" :if={@procrastination_risk}>⚠️ High Procrastination Risk</div>
    </div>
    """
  end
end
```

### 4. Action-Forcing Protocol

- **Daily Demos**: Every commit must be demonstrable
- **Implementation Quotas**: Minimum code-to-doc ratios
- **Public Commitments**: Scheduled deliverable announcements

## Consequences

**Positive:**
- Forces actual implementation over theoretical planning
- Reduces "analysis paralysis" cycles
- Creates accountability through automation
- Improves delivery velocity

**Negative:**
- May discourage necessary planning and documentation
- Could create pressure for low-quality implementations
- Requires discipline to maintain

## Monitoring

- **Weekly implementation debt reports**
- **Commit pattern analysis**
- **Feature delivery velocity tracking**
- **Documentation utility metrics**

---

*This ADR will be implemented immediately, not scheduled for "later".*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
