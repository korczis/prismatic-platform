# Bootstrap Hooks

This document defines the startup hook sequence for .aiad/ integration.

## Startup Sequence

### 1. Preflight Checks

```yaml
checks:
  - manifest_exists: ".aiad/manifest.*"
  - version_compatible: ">=0.1.0"
  - schemas_valid: true
```

### 2. Index Build

```yaml
steps:
  - scan: ".aiad/agents/*.agent.md"
  - scan: ".aiad/commands/[!R]*.md"
  - scan: ".aiad/pipelines/*.pipe.md"
  - build: "registry.jsonl"
  - verify: "deterministic"
```

### 3. Merge Plan

```yaml
priority: ["aiad", "claude", "agents"]
strategy: "union"
conflict_resolution: "aiad_wins"
```

### 4. Debrief Generation

```yaml
output:
  - format: "json"
    file: ".aiad/bootstrap/debrief.json"
  - format: "markdown"
    file: ".aiad/bootstrap/debrief.md"
```

### 5. Telemetry Emit

```yaml
events:
  - "[:aiad, :bootstrap, :started]"
  - "[:aiad, :index, :built]"
  - "[:aiad, :bootstrap, :completed]"
```

## Fallback Behavior

If `.aiad/manifest.*` is not found, the system continues with default behavior (no error).

## Error Handling

- **Critical errors** (schema validation failure) → halt with error message
- **Warnings** (missing optional files) → continue with warning in debrief
- **Info** (no .aiad/ found) → silent pass

---

*This is a declarative specification. Implementation varies by host tool.*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
