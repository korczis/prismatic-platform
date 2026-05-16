# Sample Beta Coordinator (Phase 5B fixture agent)

```yaml
id: "sample-beta-coordinator.v1"
name: "Sample Beta Coordinator"
version: "1.0.0"
tier: "tactical"
classification: "fixture"
description: "Phase 5B fixture agent referenced by sample-beta.cmd.md."
capabilities:
  - "fixture_coordination"
integration:
  elixir_module: "Prismatic.Sample.Beta.Coordinator"
metadata:
  tags: ["fixture", "phase5b"]
```

## Overview

Second fixture agent. Used by gateway payload tests to confirm
`primary` agent reference resolution across multiple commands.
