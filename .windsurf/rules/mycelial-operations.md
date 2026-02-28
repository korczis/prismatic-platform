# Mycelial Operations Rule

**Trigger**: File Pattern
**Mode**: Always On
**Patterns**: `**/*.pattern.md`, `**/*.pattern.yaml`, `**/mycelial/**`, `**/.aiad/agents/**`, `**/.claude/agents/**`

## Identity

- **Type**: Cross-Editor Operations Rule
- **Priority**: High
- **Domain**: Mycelial Network Operations
- **Scope**: Pattern files and mycelial infrastructure

## Description

This rule activates automatically when working with pattern files, agent definitions, or mycelial infrastructure. It enforces mycelial network standards, validates pattern structures, and coordinates cross-editor synchronization.

## Activation Triggers

### File Patterns
- `*.pattern.md` - Pattern definition files
- `*.pattern.yaml` - YAML pattern specifications
- `.aiad/agents/**` - AIAD agent definitions
- `.claude/agents/**` - Claude agent specifications
- `**/mycelial/**` - Mycelial infrastructure code
- `.claude/fragments/*mycelial*` - Mycelial fragments

### Event Triggers
- Pattern file created
- Pattern file modified
- Agent specification updated
- Mycelial configuration changed

## Operations

### On Pattern File Change

1. **Validate Pattern Structure**
   ```yaml
   required_fields:
     - id
     - name
     - version
     - domain
     - fingerprint
     - metadata
     - success_metrics

   optional_fields:
     - propagation
     - evolution
     - quality_gates
   ```

2. **Check Quality Gates**
   ```yaml
   gates:
     - confidence >= 0.7
     - stability in [stable, experimental]
     - version follows semver
     - documentation present
   ```

3. **Sync to Bridge**
   - Notify mycelial bridge of change
   - Update pattern registry
   - Trigger cross-editor sync if significant change

### On Agent Specification Change

1. **Validate AIAD Compliance**
   ```yaml
   required_blocks:
     - agent-spec (YAML block)
     - Identity section
     - Capabilities section
     - Operating Protocol section
   ```

2. **Update Registry**
   - Add/update entry in registry.jsonl
   - Recalculate agent statistics
   - Update capability index

3. **Cross-Editor Notification**
   - Push to connected editors
   - Update Zed prompt library
   - Sync with Claude Code agents

### On Mycelial Infrastructure Change

1. **Validate Configuration**
   - Check mycelial bridge configuration
   - Verify adapter settings
   - Validate connection parameters

2. **Health Check**
   - Ping connected services
   - Verify authentication
   - Test event channels

3. **Notify Coordinator**
   - Alert mycelial coordinator of infrastructure change
   - Request health revalidation

## Enforcement Rules

### Pattern Files
1. **ALWAYS** include required fields
2. **ALWAYS** generate fingerprint hash
3. **ALWAYS** validate confidence score
4. **NEVER** propagate unvalidated patterns
5. **NEVER** modify patterns during propagation

### Agent Specifications
1. **ALWAYS** include agent-spec YAML block
2. **ALWAYS** define clear capabilities
3. **ALWAYS** specify operating protocol
4. **NEVER** leave capability gaps undocumented
5. **NEVER** define conflicting protocols

### Cross-Editor Sync
1. **ALWAYS** check for conflicts before sync
2. **ALWAYS** backup before overwriting
3. **ALWAYS** log sync operations
4. **NEVER** sync during active propagation
5. **NEVER** force overwrite without user confirmation

## Validation Actions

### Pattern Validation
```yaml
validation_steps:
  1_structure:
    action: "Validate YAML/Markdown structure"
    on_fail: "Report structural errors"
    blocking: true

  2_fields:
    action: "Check required fields present"
    on_fail: "List missing fields"
    blocking: true

  3_confidence:
    action: "Validate confidence >= 0.7"
    on_fail: "Warn about low confidence"
    blocking: false

  4_fingerprint:
    action: "Verify or generate fingerprint"
    on_fail: "Generate new fingerprint"
    blocking: false

  5_metrics:
    action: "Validate success metrics format"
    on_fail: "Report metric issues"
    blocking: false
```

### Agent Validation
```yaml
validation_steps:
  1_spec_block:
    action: "Check for agent-spec YAML block"
    on_fail: "Require spec block"
    blocking: true

  2_identity:
    action: "Validate identity fields"
    on_fail: "Report missing identity"
    blocking: true

  3_capabilities:
    action: "Check capability definitions"
    on_fail: "Warn about gaps"
    blocking: false

  4_protocol:
    action: "Validate operating protocol"
    on_fail: "Report protocol issues"
    blocking: false
```

## Auto-Actions

### On Valid Pattern

```yaml
auto_actions:
  - action: "Update pattern fingerprint timestamp"
    trigger: "content_changed"

  - action: "Increment patch version"
    trigger: "minor_change"
    condition: "not_manual_version_bump"

  - action: "Sync to mycelial bridge"
    trigger: "validation_passed"
    delay: "500ms"

  - action: "Update registry entry"
    trigger: "validation_passed"
```

### On Valid Agent

```yaml
auto_actions:
  - action: "Update registry.jsonl"
    trigger: "spec_changed"

  - action: "Generate Zed prompt"
    trigger: "new_agent"
    condition: "zed_export_enabled"

  - action: "Sync to other editors"
    trigger: "validation_passed"
```

## Error Handling

### Validation Errors
- Display clear error message
- Highlight problematic section
- Suggest fix if possible
- Block save if critical

### Sync Errors
- Log error details
- Attempt retry (max 3)
- Notify user on failure
- Queue for manual resolution

### Infrastructure Errors
- Alert immediately
- Attempt auto-recovery
- Fall back to file-watch mode
- Preserve local state

## Telemetry

### Events Tracked
- `windsurf.pattern.validated`
- `windsurf.pattern.validation_failed`
- `windsurf.agent.updated`
- `windsurf.sync.initiated`
- `windsurf.sync.completed`
- `windsurf.sync.failed`

### Metrics
- Validation success rate
- Average sync latency
- Error frequency by type
- Cross-editor sync coverage

## Related Documentation

- [Mycelial Pattern Template](/.claude/fragments/mycelial-pattern-template.md)
- [AIAD Agent Format](/.aiad/SPEC.md)
- [Cross-Editor Integration](/.claude/docs/CROSS-EDITOR-INTEGRATION.md)
- [Mycelial Coordinator Rule](/.windsurf/rules/mycelial-coordinator.md)

## Configuration

```yaml
mycelial_operations:
  validation:
    strict_mode: true
    auto_fix_minor: true
    require_confidence: 0.7

  sync:
    enabled: true
    delay_ms: 500
    retry_count: 3
    backup_before_sync: true

  notifications:
    on_validation_fail: true
    on_sync_complete: false
    on_infrastructure_change: true
```

---

**Rule Status**: ACTIVE
**Version**: 1.0.0
**Last Updated**: 2025-11-27

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](../../docs/ghl/README.md)
