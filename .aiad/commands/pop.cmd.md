# Pop Command

**Remove frames from conversation stack with state reversion**

`command-spec yaml command: name: pop version: 1.0.0 description: Remove last N frames and revert conversation state category: stack-mode priority: P0 authority: COSMIC_CLEARANCE classification: DESTRUCTIVE_MANDATORY usage: - "/pop" - Remove last frame (pop 1) - "/pop N" - Remove last N frames - "/pop confirm" - Confirm destructive pop operation enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: aiad: true stack_mode: true universal: true destructive: true warnings: - "DESTRUCTIVE OPERATION: Cannot be undone" - "State reversion affects active context" - "Requires explicit confirmation for N > 1"`

## Overview

The `/pop` command removes frames from the conversation stack and reverts the conversation state to
an earlier point.

**Classification**: P0 ABSOLUTE ENFORCEMENT - COSMIC CLEARANCE **Authority**: Universal across all
AI tools **Operation Type**: DESTRUCTIVE - Cannot be undone **Integration**: Core AIAD capability -
MANDATORY

## ⚠️ CRITICAL WARNINGS

### DESTRUCTIVE OPERATION - **Cannot Be Undone**: Once popped, frames are permanently lost - **State
Reversion**: Active context reverts to pre-popped state - **Information Loss**: All decisions and
conclusions in popped frames are discarded - **Dependency Breaking**: May break frame dependencies

### Safety Requirements - **Confirmation Required**: For N > 1 frames - **State Validation**: Verify
resulting stack integrity - **Export Recommended**: Export stack before destructive operations -
**No Cross-Branch**: Cannot pop across conversation branches

## Core Functionality

### Frame Removal Operations - **Single Pop**: Remove most recent frame - **Multiple Pop**: Remove
last N frames with confirmation - **State Reversion**: Reset conversation context to post-pop state
- **Dependency Validation**: Ensure no orphaned dependencies

### Safety Mechanisms - **Confirmation Protocol**: Explicit confirmation for multi-frame pops -
**Integrity Checks**: Validate stack after pop operations - **Export Suggestion**: Automatic
suggestion to export before destructive ops - **Rollback Detection**: Identify if pop operation can
be safely performed

## Implementation Requirements

### Pop Operation Structure

```yaml
pop_operation:
  frame_count: integer
  target_frame_id: integer  # Frame to become current after pop
  affected_frames: array[frame_id]
  confirmation_required: boolean
  safety_checks:
    - dependency_validation
    - context_integrity
    - information_loss_assessment
  rollback_info:
    popped_frames: array[frame_detail]
    new_current_frame: frame_id
    lost_decisions: array[string]
    lost_files: array[string]
```

## Pop Operations

### `/pop` - Single Frame Pop Remove the most recent frame: - Remove Frame N (current) - Set Frame
N-1 as current - Revert context to Frame N-1 state - No confirmation required for single frame

### `/pop N` - Multiple Frame Pop Remove last N frames with safety protocol: 1. **Safety Check**:
Validate operation safety 2. **Impact Assessment**: Show what will be lost 3. **Confirmation
Request**: Require explicit confirmation 4. **Execute**: Perform pop operation if confirmed 5.
**Validation**: Verify resulting stack integrity

### Pop Safety Protocol Before any pop operation: 1. **Dependency Check**: Ensure no orphaned
dependencies 2. **Information Assessment**: Identify decisions/files that will be lost 3. **Context
Impact**: Calculate context reversion impact 4. **Confirmation**: Require explicit user confirmation
for N > 1

## Usage Examples

### Single Frame Pop

```
User: /pop
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                    POP OPERATION EXECUTED                   │
├─────────────────────────────────────────────────────────────┤
│ Removed: Frame 3                                            │
│ Current: Frame 2 (Input validation implementation)          │
│ Lost: Stack command implementation in progress              │
│                                                             │
│ Context reverted to post-validation state.                 │
│ Active decisions: JWT auth, Joi validation                  │
└─────────────────────────────────────────────────────────────┘
```

### Multiple Frame Pop (with confirmation)

```
User: /pop 2
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                  DESTRUCTIVE OPERATION WARNING              │
├─────────────────────────────────────────────────────────────┤
│ OPERATION: Remove last 2 frames (2, 3)                     │
│ RESULT: Current frame will be Frame 1                      │
│                                                             │
│ INFORMATION LOSS:                                           │
│ • Frame 2: Input validation decisions (Joi selection)      │
│ • Frame 3: Stack command implementation (in progress)      │
│                                                             │
│ FILES LOST:                                                 │
│ • src/middleware/validation.js                              │
│ • .aiad/commands/stack.cmd.md                               │
│                                                             │
│ CONTEXT REVERSION:                                          │
│ • Active state: Post-authentication design                 │
│ • Lost decisions: Validation library choice                │
│                                                             │
│ This operation CANNOT BE UNDONE.                           │
│ Type "/pop confirm" to execute or any other input to cancel│
└─────────────────────────────────────────────────────────────┘

User: /pop confirm
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                POP OPERATION EXECUTED (2 FRAMES)           │
├─────────────────────────────────────────────────────────────┤
│ Removed: Frames 2, 3                                       │
│ Current: Frame 1 (Authentication system design)            │
│                                                             │
│ State successfully reverted.                               │
│ Context: Post-authentication design, pre-validation        │
│ Active decisions: JWT tokens, Redis sessions               │
└─────────────────────────────────────────────────────────────┘
```

### Pop with Dependency Conflict

```
User: /pop 3
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                 POP OPERATION BLOCKED                       │
├─────────────────────────────────────────────────────────────┤
│ DEPENDENCY CONFLICT DETECTED                                │
│                                                             │
│ Cannot pop Frame 1 (auth design) because:                  │
│ • Frame 4 (user management) depends on Frame 1 decisions   │
│ • Frame 5 (admin panel) references Frame 1 JWT choice      │
│                                                             │
│ RESOLUTION OPTIONS:                                         │
│ 1. Use /fork 1 to create new branch from Frame 1           │
│ 2. Pop fewer frames: /pop 2 (keeps Frame 1 intact)         │
│ 3. Use /goto checkpoint if checkpoint exists               │
│                                                             │
│ Pop operation cancelled for stack integrity.               │
└─────────────────────────────────────────────────────────────┘
```

## Error Handling

### Invalid Pop Count

```
Cannot pop 5 frames - only 3 frames available.
Use /stack to see current frame count.
```

### Empty Stack Pop

```
Cannot pop from empty stack.
Current state: Frame 0 (initialization only)
```

### Confirmation Timeout

```
Pop confirmation timed out (2 minutes).
Multi-frame pop operation cancelled for safety.
Use /pop N again to retry.
```

## Advanced Features

### Pop Impact Analysis Before any pop operation, analyze: - **Information Loss**: What
decisions/conclusions will be lost - **File Impact**: Which files/changes will be lost - **Context
Impact**: How conversation context will change - **Dependency Impact**: What frame dependencies will
break

### Pop Recovery Information After pop operations, maintain: - **Pop History**: Record of what was
popped (for debugging) - **Recovery Hints**: Suggestions for recreating lost content - **Context
Diff**: What changed due to the pop operation

## Integration Points

### Stack Mode Integration - **Stack Consistency**: Maintain stack integrity after pops - **Frame
Renumbering**: Handle frame ID consistency - **Context Management**: Update active context correctly

### AIAD Integration - **Agent State Reset**: All agents reset to post-pop state - **Command
History**: Record pop operations for audit - **Quality Gates**: Validate stack integrity post-pop

### NO MERCY/NO DOUBTS Integration - **Complete Execution**: Pop operations complete fully or fail
completely - **No Mercy**: Once confirmed, no hesitation in execution - **Evidence Trail**: Complete
audit trail of pop operations

## Quality Assurance

### Safety Requirements - Confirmation protocol for destructive operations - Dependency validation
before pops - Integrity verification after pops - Complete information loss assessment

### Performance Requirements - Pop operation: <100ms for single frame - Impact analysis: <200ms for
multi-frame pops - Stack validation: <50ms post-pop

## Compliance

### Mandatory Requirements - ✅ P0 Absolute Enforcement - ✅ Destructive operation safety protocols -
✅ Universal AI tool support - ✅ Complete confirmation workflow - ✅ Stack integrity preservation

### Authority Level **COSMIC CLEARANCE** - Universal implementation with enhanced safety protocols.

---

*Generated under ARCHER SUPREME authority* *Classification: P0 ABSOLUTE ENFORCEMENT - DESTRUCTIVE* *Authority: COSMIC CLEARANCE - Universal Implementation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
