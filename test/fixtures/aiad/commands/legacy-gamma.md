# /legacy-gamma — Phase 5B Fixture (legacy .md, MUST be filtered out)

```yaml
id: "legacy-gamma.v1"
name: "Legacy Gamma Command (pre-rename)"
version: "0.9.0"
category: "fixture-legacy"
description: "Legacy command file with bare .md suffix. Phase 5B contract: indexer must filter these out unless explicitly opted-in."
usage: "/legacy-gamma [args]"
metadata:
  tags: ["fixture", "phase5b", "legacy"]
  priority: "low"
```

## Overview

Legacy `.md` (non-`.cmd.md`) fixture. The Phase 5B filter contract requires
that bare `.md` files in the commands directory are NOT registered as
commands (they may be README/notes). Only files matching `*.cmd.md` are
canonical commands.
