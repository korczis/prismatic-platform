# Goto Command

**Restore conversation state to named checkpoints**

`command-spec yaml command: name: goto version: 1.0.0 description: Restore conversation state to named checkpoint category: stack-mode priority: P0 authority: COSMIC_CLEARANCE classification: STATE_RESTORATION usage: - "/goto <name>" - Restore to named checkpoint - "/goto list" - List available restore points - "/goto confirm" - Confirm restoration operation enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: aiad: true stack_mode: true universal: true state_management: true destructive: true warnings: - "DESTRUCTIVE OPERATION: Discards frames after checkpoint" - "Restores complete conversation state" - "Cannot be undone once confirmed"`

## Overview

The `/goto` command restores the conversation stack to a previously created checkpoint, discarding
any frames created after that checkpoint.

**Classification**: P0 ABSOLUTE ENFORCEMENT - COSMIC CLEARANCE **Authority**: Universal across all
AI tools **Operation Type**: DESTRUCTIVE STATE RESTORATION - Cannot be undone **Integration**: Core
AIAD capability - MANDATORY

## ⚠️ CRITICAL WARNINGS

### DESTRUCTIVE RESTORATION - **Frame Discard**: All frames after checkpoint are permanently lost -
**State Reversion**: Complete conversation state restored to checkpoint - **Context Reset**: All
decisions after checkpoint are discarded - **Cannot Undo**: Once confirmed, restoration cannot be
reversed

### Restoration Process - **Checkpoint Validation**: Verify checkpoint exists and is valid -
**Impact Assessment**: Show what will be lost during restoration - **Confirmation**: Require
explicit confirmation for destructive restoration - **State Restoration**: Complete context and
frame state restoration

## Core Functionality

### Restoration Operations - **Named Restoration**: Restore to specific named checkpoint - **State
Validation**: Verify checkpoint integrity before restoration - **Impact Analysis**: Show
consequences of restoration - **Complete Restoration**: Restore all context, decisions, and frame
state

### Restoration Structure

```yaml
restoration_operation:
  checkpoint_name: string
  target_frame_id: integer
  target_branch: string
  frames_to_discard: array[frame_id]
  restoration_impact:
    lost_decisions: array[string]
    lost_files: array[string]
    context_changes: object
  confirmation_required: boolean
  rollback_info:
    pre_restoration_state: checkpoint_snapshot
    restoration_timestamp: ISO8601
```

## Goto Operations

### `/goto <name>` - Restore to Checkpoint Restore conversation to named checkpoint:

```
User: /goto stable-auth-implementation
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                RESTORATION IMPACT ANALYSIS                  │
├─────────────────────────────────────────────────────────────┤
│ CHECKPOINT: stable-auth-implementation                      │
│ TARGET: Frame 3 (2026-01-21 10:45:33)                      │
│ CURRENT: Frame 6                                            │
│                                                             │
│ FRAMES TO DISCARD:                                          │
│ • Frame 4: Database integration experiment                  │
│ • Frame 5: Alternative API design                          │
│ • Frame 6: Performance optimization attempt                 │
│                                                             │
│ DECISIONS TO LOSE:                                          │
│ • MongoDB database choice (Frame 4)                        │
│ • GraphQL API decision (Frame 5)                           │
│ • Caching strategy (Frame 6)                               │
│                                                             │
│ FILES TO LOSE:                                              │
│ • src/db/mongodb-config.js                                 │
│ • src/api/graphql-schema.js                                │
│ • src/cache/redis-setup.js                                 │
│                                                             │
│ RESTORED STATE:                                             │
│ • Context: JWT auth + Joi validation + Stack commands      │
│ • Files: 8 files (as of checkpoint)                        │
│ • Decisions: Auth design, validation library               │
│                                                             │
│ This operation CANNOT BE UNDONE.                           │
│ Type "/goto confirm" to proceed or anything else to cancel │
└─────────────────────────────────────────────────────────────┘

User: /goto confirm
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                  RESTORATION COMPLETED                      │
├─────────────────────────────────────────────────────────────┤
│ Restored to: stable-auth-implementation                     │
│ Current Frame: 3                                            │
│ Discarded: Frames 4, 5, 6                                  │
│                                                             │
│ ACTIVE STATE:                                               │
│ • Authentication: JWT tokens with Redis sessions           │
│ • Validation: Joi schema validation                        │
│ • Stack Commands: Implemented (/stack, /frame, etc.)       │
│                                                             │
│ You can now proceed from this stable checkpoint with       │
│ different approaches to database and API design.           │
│                                                             │
│ Lost work has been documented in restoration log.          │
└─────────────────────────────────────────────────────────────┘
```

### `/goto list` - List Restore Points Show available checkpoints for restoration:

```
User: /goto list
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                   AVAILABLE RESTORE POINTS                  │
├─────────────────────────────────────────────────────────────┤
│ 1. stable-auth-implementation ⭐ (Current target)           │
│    Frame 3 | main | 2026-01-21 10:45:33                   │
│    Impact: Would discard 3 frames (4, 5, 6)               │
│                                                             │
│ 2. pre-validation-experiment                                │
│    Frame 1 | main | 2026-01-21 10:32:00                   │
│    Impact: Would discard 5 frames (2, 3, 4, 5, 6)         │
│                                                             │
│ 3. working-prototype (Different branch)                     │
│    Frame 5 | feature-branch | 2026-01-21 11:20:15         │
│    Impact: Branch switch + current frame discard           │
├─────────────────────────────────────────────────────────────┤
│ Use /goto <name> to see detailed restoration impact        │
└─────────────────────────────────────────────────────────────┘
```

## Error Handling

### Checkpoint Not Found

```
Checkpoint "nonexistent-checkpoint" not found.
Available checkpoints:
- stable-auth-implementation
- pre-validation-experiment
- working-prototype

Use /checkpoint list for detailed view.
```

### Confirmation Timeout

```
Restoration confirmation timed out (2 minutes).
Goto operation cancelled for safety.
Use /goto <name> again to retry.
```

### Checkpoint Corruption

```
┌─────────────────────────────────────────────────────────────┐
│                 CHECKPOINT CORRUPTION DETECTED              │
├─────────────────────────────────────────────────────────────┤
│ Checkpoint: corrupted-checkpoint                            │
│ Issue: Frame integrity validation failed                   │
│                                                             │
│ CORRUPTION DETAILS:                                         │
│ • Frame 2 hash mismatch                                     │
│ • Missing context data                                      │
│ • Invalid decision references                               │
│                                                             │
│ RESOLUTION:                                                 │
│ 1. Delete corrupted checkpoint                              │
│ 2. Use different checkpoint                                 │
│ 3. Contact support if critical checkpoint                  │
│                                                             │
│ Goto operation blocked for safety.                         │
└─────────────────────────────────────────────────────────────┘
```

## Advanced Features

### Cross-Branch Restoration When restoring to checkpoint from different branch:

```
User: /goto feature-checkpoint
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                 CROSS-BRANCH RESTORATION                    │
├─────────────────────────────────────────────────────────────┤
│ CURRENT BRANCH: main (Frame 6)                             │
│ TARGET BRANCH: feature-branch (Frame 5)                    │
│                                                             │
│ This will:                                                  │
│ 1. Switch to feature-branch                                │
│ 2. Restore to Frame 5 state                               │
│ 3. Discard all main branch frames after fork point        │
│                                                             │
│ BRANCH CONTEXT SWITCH:                                      │
│ • Current decisions will be lost                            │
│ • Feature branch context will be restored                  │
│ • Cannot return to main branch state                       │
│                                                             │
│ Continue with cross-branch restoration? (yes/no)           │
└─────────────────────────────────────────────────────────────┘
```

### Restoration History Track all restoration operations:

```yaml
restoration_log:
  timestamp: ISO8601
  checkpoint_name: string
  source_frame: integer
  target_frame: integer
  frames_discarded: array[frame_id]
  decisions_lost: array[string]
  files_lost: array[string]
  restoration_reason: string
```

### Smart Restoration Suggestions Before restoration, suggest alternatives: - **Partial Pop**: Use
`/pop N` if only recent frames need removal - **Fork Instead**: Use `/fork N` to branch rather than
lose work - **Create Checkpoint**: Save current state before restoration

## Integration Points

### Stack Mode Integration - **Frame Restoration**: Complete frame stack restoration - **Context
Rebuild**: Reconstruct conversation context accurately - **State Consistency**: Maintain stack
integrity after restoration

### AIAD Integration - **Agent State Reset**: All agents reset to checkpoint state - **Command
History**: Clear post-checkpoint command history - **Quality Validation**: Ensure quality gates
still pass after restoration

### NO MERCY/NO DOUBTS Integration - **Complete Restoration**: Full restoration or complete failure
- **No Hesitation**: Once confirmed, immediate and complete execution - **Evidence Trail**: Complete
audit trail of restoration operations

## Quality Assurance

### Restoration Integrity - **Checkpoint Validation**: Verify checkpoint integrity before
restoration - **State Consistency**: Ensure restored state is coherent and valid - **Context
Accuracy**: Verify all restored context matches checkpoint - **Frame Sequence**: Maintain proper
frame numbering after restoration

### Performance Requirements - **Restoration Speed**: <500ms for typical checkpoint - **Validation
Time**: <100ms for checkpoint integrity check - **Impact Analysis**: <200ms for restoration impact
assessment

## Safety Protocols

### Pre-Restoration Safety - **Auto-Checkpoint**: Automatically create checkpoint of current state -
**Impact Warning**: Clear warning about information loss - **Confirmation**: Explicit confirmation
required - **Timeout**: Confirmation timeout for safety

### Post-Restoration Validation - **State Verification**: Verify restoration completed correctly -
**Context Validation**: Ensure context coherence - **Frame Integrity**: Validate frame structure and
content - **Decision Consistency**: Verify decision state matches checkpoint

## Compliance

### Mandatory Requirements - ✅ P0 Absolute Enforcement - ✅ Destructive operation safety protocols -
✅ Complete state restoration - ✅ Universal AI tool support - ✅ Checkpoint integrity validation

### Authority Level **COSMIC CLEARANCE** - Universal implementation with enhanced safety and
restoration protocols.

---

*Generated under ARCHER SUPREME authority* *Classification: P0 ABSOLUTE ENFORCEMENT - STATE
RESTORATION* *Authority: COSMIC CLEARANCE - Universal Implementation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
