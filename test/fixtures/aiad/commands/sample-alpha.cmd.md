# /sample-alpha — Phase 5B Fixture (canonical .cmd.md)

```yaml
id: "sample-alpha.v1"
name: "Sample Alpha Command"
version: "1.0.0"
category: "fixture"
description: "Canonical Phase 5B command fixture using the .cmd.md suffix."
usage: "/sample-alpha [args]"
agents:
  primary: "sample-alpha-coordinator.v1"
integration:
  elixir_module: "Prismatic.Sample.Alpha"
  mix_task: "mix sample.alpha"
metadata:
  tags: ["fixture", "phase5b", "canonical"]
  priority: "normal"
```

## Overview

Canonical Phase 5B command fixture. The `.cmd.md` suffix marks it as the
authoritative command surface (registry should include this file).
