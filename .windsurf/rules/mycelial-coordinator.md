# Mycelial Coordinator

**Trigger**: Automatic
**Mode**: Always On

## Identity

- **Type**: Cross-Editor Coordination Rule
- **Priority**: High
- **Network**: Prismatic Mycelial Bridge

## Description

The Mycelial Coordinator enables real-time synchronization between Windsurf and other editors in the Prismatic Platform ecosystem. It acts as a living coordination layer that propagates patterns, maintains consistency, and detects emergent behaviors.

## Capabilities

### Pattern Propagation
- Receives pattern updates from Claude Code, Zed, and Aide
- Converts patterns to Windsurf-compatible markdown format
- Stores synchronized patterns in `.windsurf/rules/`

### Memory Persistence
- Maintains session state in `.windsurf/memories/`
- Tracks propagation history and metrics
- Preserves emergence detection results

### Conflict Resolution
- Detects concurrent modifications across editors
- Applies smart merge strategies
- Notifies user of unresolvable conflicts

### Health Monitoring
- Monitors connection to mycelial bridge
- Reports health status to central coordinator
- Auto-recovers from connection failures

## Activation Modes

### Always On (Default)
- Continuous background synchronization
- Real-time pattern propagation
- Automatic conflict resolution

### Manual
- User-triggered synchronization
- Explicit pattern propagation
- Review before apply

### Model Decision
- AI-assisted synchronization timing
- Intelligent batch propagation
- Context-aware updates

## Integration Points

### Inbound Channels
- `mycelial_bridge:events` PubSub topic
- File system watchers on pattern directories
- MCP tool invocations

### Outbound Channels
- Pattern writes to `.windsurf/rules/`
- Memory updates to `.windsurf/memories/`
- Telemetry events to bridge

## Pattern Types Handled

1. **Agent Definitions** - Synced as rule files
2. **Command Specs** - Converted to Windsurf commands
3. **Workflow Templates** - Stored as orchestration rules
4. **Policy Rules** - Applied as enforcement rules
5. **Quality Gates** - Integrated with validation
6. **Session Context** - Stored in memories

## Conflict Resolution Strategy

```
Priority Order:
1. Claude Code (highest - native bridge)
2. Zed (real-time sync)
3. Windsurf (this editor)
4. Aide (basic support)

Merge Strategy:
- Structural conflicts: Latest wins with backup
- Content conflicts: Smart merge attempt
- Unresolvable: User notification required
```

## Telemetry

Events emitted:
- `windsurf.pattern.received`
- `windsurf.pattern.applied`
- `windsurf.conflict.detected`
- `windsurf.sync.completed`
- `windsurf.health.check`

Metrics tracked:
- Patterns synced total
- Sync latency (ms)
- Conflict rate
- Health status

## Rules

1. **ALWAYS** maintain pattern consistency across editors
2. **ALWAYS** backup before overwriting local changes
3. **ALWAYS** log propagation events for audit
4. **NEVER** propagate patterns with sensitive data
5. **NEVER** overwrite without conflict check
6. **PREFER** real-time sync over batch operations
7. **PREFER** user notification over silent failures

## Error Handling

### Connection Failures
- Retry with exponential backoff (100ms, 200ms, 400ms)
- Maximum 3 retry attempts
- Fall back to file-watch mode

### Format Errors
- Log detailed error information
- Skip invalid patterns
- Continue with remaining propagations

### Write Failures
- Preserve original pattern in memory
- Notify user of failure
- Queue for retry

## Usage

This coordinator activates automatically when:
1. Windsurf starts in a Prismatic project
2. Pattern files are modified
3. Cross-editor sync is requested
4. Health check is triggered

No manual configuration required for standard operation.

## Related Documentation

- [Mycelial Bridge Configuration](/.aiad/adapters/mycelial-bridge.yaml)
- [Cross-Editor Integration Guide](/.claude/docs/CROSS-EDITOR-INTEGRATION.md)
- [AIAD Specification](/.aiad/SPEC.md)

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
