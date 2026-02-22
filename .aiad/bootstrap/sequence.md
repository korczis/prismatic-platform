# AIAD Bootstrap Sequence

**Version**: 1.0.0
**Status**: Production Ready
**Last Updated**: 2025-11-11

---

## Overview

The AIAD bootstrap sequence defines the startup procedure for loading and activating the AI-Assisted Development standard in host tools (Claude Code, Zed, Aide, etc.).

**Purpose**:
- Auto-detect `.aiad/` directory
- Load manifest and registries
- Build runtime context
- Validate configuration
- Export to host tool formats
- Activate entities based on priority

---

## Bootstrap Sequence

### Phase 1: Detection (< 1ms)

**Goal**: Detect `.aiad/` directory and manifest

```
1. Check for .aiad/ directory in project root
2. Check for manifest file (manifest.toml, manifest.yaml, manifest.json)
3. If not found → Skip AIAD (silent)
4. If found → Proceed to Phase 2
```

**Exit Conditions**:
- ✅ `.aiad/manifest.toml` exists → Continue
- ⏭️  No `.aiad/` directory → Skip silently
- ❌ `.aiad/` exists but no manifest → Warn and skip

---

### Phase 2: Loading (< 5ms)

**Goal**: Load manifest and registries with caching

```
1. Initialize AIAD.Loader cache
2. Load manifest (with caching)
3. Check autoload.enabled setting
4. If enabled:
   - Load all registries (agents, commands, pipelines)
   - Build runtime context
5. If disabled:
   - Load manifest only (for explicit activation)
```

**Checks**:
- ✅ `autoload.enabled = true` → Load all
- ⏭️  `autoload.enabled = false` → Load manifest only
- ❌ Invalid manifest format → Error and skip

---

### Phase 3: Validation (< 2ms)

**Goal**: Validate runtime context

```
1. Run default validation (agent references, file checks)
2. If validation fails:
   - Log warnings
   - Continue with valid entities only
3. If strict mode enabled (dev environment):
   - Run strict validation
   - Abort on errors
```

**Validation Modes**:
- **Production**: Default validation, warn on errors
- **Development**: Strict validation, abort on errors
- **Test**: Skip validation (assume clean)

---

### Phase 4: Planning (< 1ms)

**Goal**: Build merge plan based on priority

```
1. Read autoload.priority from manifest
2. Apply inclusion/exclusion filters (if any)
3. Build merge plan with load order
4. Prepare entity activation list
```

**Priority Sources**:
1. Manifest `autoload.priority` (explicit)
2. Default: `["aiad", "claude", "agents"]`
3. Host tool preferences (override)

---

### Phase 5: Export (< 5ms)

**Goal**: Export to host tool format

```
1. Determine host tool (Claude Code, Zed, Aide)
2. Generate host-specific index file:
   - Claude: .claude/aiad-index.json
   - Zed: .zed/aiad-index.json
   - Aide: .aide/aiad-index.json
3. Write index file (atomic write)
4. Update LATEST_AIAD.md marker
```

**Export Format**:
```json
{
  "aiad_version": "1.0.0",
  "project": {
    "name": "Prismatic Platform",
    "version": "1.0.0"
  },
  "entities": {
    "agents": [...],
    "commands": [...],
    "pipelines": [...]
  },
  "load_order": [...],
  "metadata": {...},
  "generated_at": "2025-11-11T18:00:00Z"
}
```

---

### Phase 6: Activation (< 10ms)

**Goal**: Activate entities in load order

```
1. For each entity in load_order:
   a. Load entity definition
   b. Register with host tool
   c. Make available for use
2. Log successful activations
3. Report any failures
```

**Activation Order**:
1. **Agents** - Load behavior specifications
2. **Commands** - Register slash commands
3. **Pipelines** - Register workflows

---

## Timing Budget

| Phase | Target | Maximum |
|-------|--------|---------|
| Detection | < 1ms | 5ms |
| Loading | < 5ms | 20ms |
| Validation | < 2ms | 10ms |
| Planning | < 1ms | 5ms |
| Export | < 5ms | 20ms |
| Activation | < 10ms | 50ms |
| **Total** | **< 25ms** | **110ms** |

---

## Configuration

### Manifest Settings

```toml
[autoload]
enabled = true                          # Enable auto-loading
priority = ["aiad", "claude", "agents"] # Priority order
on_error = "warn"                       # "warn" | "abort" | "silent"
strict = false                          # Strict validation

[bootstrap]
cache = true                            # Use ETS cache
export = true                           # Export to host tool
timeout_ms = 110                        # Maximum bootstrap time
```

### Environment Variables

```bash
# Override autoload setting
AIAD_AUTOLOAD=true|false

# Set validation mode
AIAD_VALIDATION=default|strict|skip

# Set timeout
AIAD_TIMEOUT_MS=110

# Enable debug logging
AIAD_DEBUG=true
```

---

## Error Handling

### Error Levels

1. **Silent** - Continue without AIAD
2. **Warn** - Log warning, continue with partial load
3. **Abort** - Stop bootstrap, show error

### Error Scenarios

| Scenario | Default Action | Strict Action |
|----------|---------------|---------------|
| No `.aiad/` | Silent | Silent |
| No manifest | Warn | Abort |
| Invalid manifest | Warn | Abort |
| Missing agent | Warn | Abort |
| Missing file | Warn | Abort |
| Timeout | Warn | Warn |

---

## Logging

### Log Levels

```
[AIAD] INFO: Detected .aiad/ directory
[AIAD] INFO: Loading manifest (cached)
[AIAD] INFO: Loaded 2 agents, 2 commands, 1 pipeline
[AIAD] INFO: Validation passed
[AIAD] INFO: Exported to .claude/aiad-index.json
[AIAD] INFO: Bootstrap complete (23ms)
```

### Debug Logging

```
[AIAD] DEBUG: Cache initialized (0ms)
[AIAD] DEBUG: Manifest loaded from cache (0ms)
[AIAD] DEBUG: Registry loaded: agents (1ms)
[AIAD] DEBUG: Merge plan: 5 entities
[AIAD] DEBUG: Export written: .claude/aiad-index.json (2ms)
```

---

## Integration Points

### Claude Code

**Entry Point**: CLAUDE.md auto-detection
**Trigger**: Project opened or CLAUDE.md changed
**Export**: `.claude/aiad-index.json`

```markdown
<!-- In CLAUDE.md -->
<!-- AIAD Bootstrap: Enabled -->
<!-- This triggers automatic .aiad/ detection -->
```

### Zed

**Entry Point**: `.zed/settings.json`
**Trigger**: Project opened
**Export**: `.zed/aiad-index.json`

```json
{
  "aiad": {
    "enabled": true,
    "auto_load": true
  }
}
```

### Aide

**Entry Point**: `.aide/config.yaml`
**Trigger**: Project opened
**Export**: `.aide/aiad-index.json`

```yaml
aiad:
  enabled: true
  auto_load: true
```

---

## Testing

### Bootstrap Test Cases

1. ✅ No `.aiad/` directory → Silent skip
2. ✅ Valid manifest → Full bootstrap
3. ✅ Invalid manifest → Warn and skip
4. ✅ Missing registries → Warn and continue
5. ✅ Validation errors → Warn and continue (default) or abort (strict)
6. ✅ Cache enabled → Fast reload
7. ✅ Cache disabled → Fresh load
8. ✅ Export successful → Index file created
9. ✅ Timeout exceeded → Warn and continue
10. ✅ Multiple runs → Idempotent

### Performance Benchmarks

```bash
# Cold start (no cache)
$ time bootstrap
real    0m0.025s  # Target: < 25ms

# Hot start (cached)
$ time bootstrap
real    0m0.003s  # Target: < 5ms
```

---

## Rollback & Recovery

### Automatic Rollback

If bootstrap fails critically:
1. Clear cache
2. Remove export files
3. Return to pre-bootstrap state
4. Log error details

### Manual Recovery

```bash
# Clear AIAD cache
rm -f .claude/aiad-index.json .zed/aiad-index.json .aide/aiad-index.json

# Force fresh bootstrap
AIAD_CACHE=false aiad bootstrap

# Run with debug logging
AIAD_DEBUG=true aiad bootstrap
```

---

## Security

### Path Restrictions

- ✅ Only read from `.aiad/` directory
- ❌ No writes to `.aiad/` (read-only)
- ✅ Write exports to `.claude/`, `.zed/`, `.aide/`
- ❌ No access outside project root

### Validation

- ✅ Validate all file paths (no ../ traversal)
- ✅ Check file sizes (max 10 MB per file)
- ✅ Validate JSON/TOML/YAML syntax
- ✅ Sanitize entity IDs (no special chars)

---

## Monitoring

### Metrics

Track for analytics:
- Bootstrap success rate
- Average bootstrap time
- Cache hit rate
- Validation error frequency
- Entity activation counts

### Telemetry

```elixir
:telemetry.execute(
  [:aiad, :bootstrap, :complete],
  %{duration_ms: 23},
  %{entities: 5, cached: true}
)
```

---

## Future Enhancements

- [ ] Incremental bootstrap (only changed entities)
- [ ] Parallel entity loading
- [ ] Background bootstrap (non-blocking)
- [ ] Bootstrap profiles (dev/staging/prod)
- [ ] A/B testing support

---

## References

- [SPEC.md](../SPEC.md) - Complete AIAD specification
- [W4-LOADER-IMPLEMENTATION.md](../docs/W4-LOADER-IMPLEMENTATION.md) - Loader details
- [checks.md](checks.md) - Preflight checks
- [hooks.md](hooks.md) - Bootstrap hooks

---

**Status**: Design Complete
**Next**: Implementation (W5.2-W5.6)

*Last Updated: 2025-11-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
