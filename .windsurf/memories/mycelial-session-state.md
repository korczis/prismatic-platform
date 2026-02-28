# Mycelial Session State

**Last Updated**: 2025-11-27
**Bridge Version**: 1.0.0

## Current Session

### Connection Status
- **Bridge Connected**: Pending initialization
- **Sync Protocol**: file-watch
- **Format**: markdown

### Editor Connections
| Editor | Status | Last Sync | Patterns Synced |
|--------|--------|-----------|-----------------|
| Zed | Pending | - | 0 |
| Claude Code | Pending | - | 0 |
| Aide | Pending | - | 0 |

## Propagation History

### Recent Propagations
No propagations recorded yet for this session.

### Statistics
- **Total Propagations**: 0
- **Successful**: 0
- **Failed**: 0
- **Conflicts Resolved**: 0

## Emergence Detection

### Detected Patterns
No emergent patterns detected yet.

### Pattern Types Being Monitored
- Collective Decision Making
- Swarm Coordination
- Self-Organization
- Pattern Crystallization
- Emergent Optimization

## Health Metrics

### Current Health
- **Overall**: Unknown (pending first health check)
- **Last Check**: Never

### Thresholds
- Propagation Latency Critical: 1000ms
- Propagation Latency Warning: 500ms
- Error Rate Critical: 10%
- Error Rate Warning: 5%

## Configuration

### Enabled Features
- Cross-editor sync: Enabled
- Pattern adaptation: Enabled
- Conflict resolution: smart_merge
- Telemetry: Enabled

### Rate Limits
- Max propagations per minute: 1000
- Max propagations per editor per minute: 200

## Notes

This session state file is automatically maintained by the Mycelial Coordinator.
Manual edits will be overwritten on next sync cycle.

### Session Lifecycle

1. **Initialization**: Bridge connects and performs health check
2. **Active**: Real-time synchronization active
3. **Degraded**: Partial connectivity, some editors offline
4. **Recovery**: Attempting to restore full connectivity
5. **Terminated**: Session ended, final state preserved

### Recovery Instructions

If synchronization fails:
1. Check `.aiad/adapters/mycelial-bridge.yaml` configuration
2. Verify editor-specific directories exist
3. Run `/heal` command to trigger recovery
4. Check telemetry logs for detailed error information

## Related Files

- Configuration: `/.aiad/adapters/mycelial-bridge.yaml`
- Coordinator Rule: `/.windsurf/rules/mycelial-coordinator.md`
- Bridge Implementation: `/.aiad/lib/mycelial_bridge.ex`

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
