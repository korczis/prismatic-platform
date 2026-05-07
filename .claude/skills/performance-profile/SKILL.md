---
"name": "performance-profile"
"description": "command-spec yaml command-spec: id: performance-profile name: Performance Profile version: 1.0.0 description: Analyze system performance and identify bottlenecks category: infrastructure priority: P1"
---

# Performance Profile Command

**Analyze system performance and identify bottlenecks**

`command-spec yaml command-spec: id: performance-profile name: Performance Profile version: 1.0.0 description: Analyze system performance and identify bottlenecks category: infrastructure priority: P1 agent: performance-monitoring-specialist parameters: - name: duration type: string required: false description: Profiling duration - name: scope type: string required: false description: Components to profile usage: /performance-profile [duration] [scope] examples: - usage: /performance-profile description: 5-minute performance profile - usage: /performance-profile 30m full description: 30-minute comprehensive profile quality_gates: - Profile data collected - Bottlenecks identified - Recommendations provided - Baseline comparison complete related_commands:`

## Overview

Performance profiling command for identifying system bottlenecks and optimization opportunities.

## Parameters

### duration - **Type**: string - **Required**: False - **Description**: Profiling duration

### scope - **Type**: string - **Required**: False - **Description**: Components to profile

## Workflow

1. Start profiling 2. Collect performance data 3. Analyze bottlenecks 4. Generate recommendations 5.
  Provide optimization guidance

## Examples

### Quick Profile

```bash
/performance-profile
```

5-minute performance profile

### Extended Profile

```bash
/performance-profile 30m full
```

30-minute comprehensive profile

## Quality Gates

- Profile data collected - Bottlenecks identified - Recommendations provided - Baseline comparison
  complete

## Best Practices

1. Profile under realistic load 2. Compare against baselines 3. Focus on critical paths 4. Document
  findings 5. Track improvements over time

## Related Commands

- `/health` - Health check

## Metadata

- **Created**: 2025-11-13 - **Wave**: 5 (Infrastructure & Operations Layer) - **Status**: Production
  Ready - **Last Updated**: 2025-11-13

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
