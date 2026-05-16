# /sample-beta — Phase 5B Fixture (canonical .cmd.md)

```yaml
id: "sample-beta.v1"
name: "Sample Beta Command"
version: "1.0.0"
category: "fixture"
description: "Second canonical Phase 5B fixture for registry/gateway tests."
usage: "/sample-beta [args]"
agents:
  primary: "sample-beta-coordinator.v1"
integration:
  elixir_module: "Prismatic.Sample.Beta"
  mix_task: "mix sample.beta"
metadata:
  tags: ["fixture", "phase5b"]
  priority: "normal"
```

## Overview

Second canonical fixture. Used to validate registry rename semantics
and gateway payload correctness for multi-command scenarios.
