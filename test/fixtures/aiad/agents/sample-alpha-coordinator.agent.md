# Sample Alpha Coordinator (Phase 5B fixture agent)

```yaml
id: "sample-alpha-coordinator.v1"
name: "Sample Alpha Coordinator"
version: "1.0.0"
tier: "tactical"
classification: "fixture"
description: "Phase 5B fixture agent referenced by sample-alpha.cmd.md."
capabilities:
  - "fixture_coordination"
integration:
  elixir_module: "Prismatic.Sample.Alpha.Coordinator"
metadata:
  tags: ["fixture", "phase5b"]
```

## Overview

Fixture agent used to validate reference resolution between command and
agent files in the Phase 5B AIAD registry/gateway tests.
