# Fork Command

**Create conversation branches from specific frames**

`command-spec yaml command: name: fork version: 1.0.0 description: Branch conversation from specific frame, discarding subsequent frames category: stack-mode priority: P0 authority: COSMIC_CLEARANCE classification: DESTRUCTIVE_BRANCHING usage: - "/fork N" - Branch from frame N, discard frames N+1 onwards - "/fork N name" - Branch from frame N with branch name - "/fork current" - Branch from current frame (creates checkpoint) enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: aiad: true stack_mode: true universal: true destructive: true branching: true warnings: - "BRANCHING OPERATION: Discards frames after fork point" - "Creates new conversation branch" - "Cannot merge branches - no cross-branch contamination"`

## Overview

The `/fork` command creates a new conversation branch starting from a specific frame, discarding all
subsequent frames.

**Classification**: P0 ABSOLUTE ENFORCEMENT - COSMIC CLEARANCE **Authority**: Universal across all
AI tools **Operation Type**: DESTRUCTIVE BRANCHING - Cannot merge branches **Integration**: Core
AIAD capability - MANDATORY

## ⚠️ CRITICAL WARNINGS

### BRANCHING OPERATION - **Frame Discard**: All frames after fork point are discarded - **New
Branch**: Creates new conversation branch from fork point - **No Merge**: Branches cannot be merged
- must choose one path - **Context Isolation**: No cross-branch knowledge contamination

### Fork Principles - **Clean Branch**: New branch starts fresh from fork point - **State
Reversion**: Context reverts to fork frame state - **Branch Identity**: Each branch maintains
separate identity - **No Contamination**: Cannot reference discarded frames

## Core Functionality

### Branching Operations - **Frame Fork**: Create branch from specific frame - **Named Branch**:
Assign name to branch for identification - **Current Fork**: Fork from current frame (creates
checkpoint) - **Branch Validation**: Ensure clean branch creation

### Branch Management - **Branch Identity**: Track which branch is active - **Frame Isolation**:
Prevent cross-branch frame references - **Context Separation**: Maintain separate context per branch
- **Branch History**: Record fork operations for audit

## Implementation Requirements

### Fork Operation Structure

```yaml
fork_operation:
  source_frame_id: integer
  branch_name: string (optional)
  discarded_frames: array[frame_id]
  new_branch_id: string
  fork_point: frame_detail
  branch_metadata:
    created_at: ISO8601
    source_branch: string
    fork_reason: string
    context_state: object
```

### Branch Tracking

```yaml
branch:
  id: string
  name: string (optional)
  created_at: ISO8601
  fork_point: frame_id
  parent_branch: string
  current_frame: integer
  frame_count: integer
  active: boolean
```

## Fork Operations

### `/fork N` - Branch from Frame N Create new branch starting from frame N: 1. **Validation**:
Ensure frame N exists 2. **Impact Assessment**: Show what frames will be discarded 3. **Branch
Creation**: Create new branch from frame N 4. **Frame Discard**: Remove frames N+1 onwards 5.
**Context Reversion**: Set context to frame N state

### `/fork N name` - Named Branch Create named branch for easier reference: - Same as `/fork N` but
with human-readable name - Branch name used in subsequent operations - Helps track multiple
exploration paths

### `/fork current` - Current Frame Fork Fork from current frame (essentially creates checkpoint): -
Useful for saving current state before risky exploration - Creates named checkpoint if name provided
- No frames discarded (fork point is current)

## Usage Examples

### Basic Fork Operation

```
User: /fork 1
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                   FORK OPERATION ANALYSIS                   │
├─────────────────────────────────────────────────────────────┤
│ FORK POINT: Frame 1 (Authentication system design)         │
│ CURRENT BRANCH: main                                        │
│ NEW BRANCH: branch_20260121_103845                          │
│                                                             │
│ FRAMES TO DISCARD:                                          │
│ • Frame 2: Input validation implementation                  │
│ • Frame 3: Stack commands (in progress)                    │
│                                                             │
│ POST-FORK STATE:                                            │
│ • Active Frame: 1 (JWT auth, Redis sessions decided)       │
│ • Context: Post-authentication design                      │
│ • Lost decisions: Joi validation, stack commands           │
│                                                             │
│ This creates a NEW BRANCH - cannot return to discarded     │
│ frames. Continue? (yes/no)                                  │
└─────────────────────────────────────────────────────────────┘

User: yes
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                 FORK OPERATION COMPLETED                    │
├─────────────────────────────────────────────────────────────┤
│ Branch Created: branch_20260121_103845                     │
│ Fork Point: Frame 1                                         │
│ Discarded: Frames 2, 3                                     │
│                                                             │
│ ACTIVE STATE:                                               │
│ • Current Frame: 1                                          │
│ • Context: Authentication system with JWT/Redis            │
│ • Next: Ready for new direction from this point            │
│                                                             │
│ You can now explore alternative approaches to validation   │
│ or other features without the previous validation choices. │
└─────────────────────────────────────────────────────────────┘
```

### Named Branch Fork

```
User: /fork 1 validation-alternatives
Assistant:
┌─────────────────────────────────────────────────────────────┐
│              NAMED BRANCH FORK COMPLETED                    │
├─────────────────────────────────────────────────────────────┤
│ Branch Name: validation-alternatives                        │
│ Branch ID: validation-alternatives_20260121_103912         │
│ Fork Point: Frame 1 (Authentication system design)         │
│                                                             │
│ This branch can explore different validation approaches    │
│ without the Joi validation decisions made in Frame 2.      │
│                                                             │
│ Current State: Ready to explore alternative validation     │
│ libraries (Yup, class-validator, custom, etc.)             │
└─────────────────────────────────────────────────────────────┘
```

### Current Frame Fork (Checkpoint)

```
User: /fork current stable-checkpoint
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                 CHECKPOINT FORK CREATED                     │
├─────────────────────────────────────────────────────────────┤
│ Checkpoint: stable-checkpoint                               │
│ Fork Point: Frame 3 (current)                              │
│ No frames discarded (fork from current position)           │
│                                                             │
│ This creates a stable checkpoint you can return to using   │
│ /goto stable-checkpoint if needed.                          │
│                                                             │
│ Current branch continues normally from this point.         │
└─────────────────────────────────────────────────────────────┘
```

## Error Handling

### Invalid Fork Frame

```
Cannot fork from Frame 5 - only frames 0-3 exist.
Use /stack to see available frames.
```

### Fork from Frame 0

```
Cannot fork from Frame 0 (initialization).
Minimum fork point is Frame 1.
```

### Branch Name Conflict

```
Branch name "auth-experiment" already exists.
Use different name or add timestamp:
- auth-experiment-v2
- auth-experiment-20260121
```

## Advanced Features

### Branch Comparison Track differences between branches:

```yaml
branch_comparison:
  branch_a: string
  branch_b: string
  differences:
    - frame_id: integer
      difference: string
    - decisions_diff: array[string]
    - files_diff: array[string]
```

### Fork History Maintain complete fork genealogy: - Parent branch identification - Fork point
tracking - Branch creation reasons - Fork decision audit trail

### Branch Metadata Rich metadata for each branch: - Purpose/reason for branching - Expected
outcomes - Success/failure criteria - Time spent on branch

## Integration Points

### Stack Mode Integration - **Branch Stack Isolation**: Each branch maintains separate stack -
**Frame Numbering**: Consistent frame numbering per branch - **Context Separation**: No cross-branch
context leakage

### AIAD Integration - **Agent Branch Awareness**: All agents understand branch context - **Command
Branch Isolation**: Commands execute within branch context - **Quality Gates**: Branch-specific
quality validation

### NO MERCY/NO DOUBTS Integration - **Clean Execution**: Fork operations complete fully or fail
completely - **No Contamination**: Absolute prevention of cross-branch knowledge leakage -
**Evidence Trail**: Complete audit trail of all fork operations

## Quality Assurance

### Branch Integrity - Frame isolation validation - Context separation verification - No
cross-branch contamination checks - Branch identity consistency

### Performance Requirements - Fork operation: <200ms - Branch validation: <100ms - Context
isolation: <50ms

## Compliance

### Mandatory Requirements - ✅ P0 Absolute Enforcement - ✅ Clean branch creation - ✅ Context
isolation - ✅ No cross-branch contamination - ✅ Complete audit trail

### Authority Level **COSMIC CLEARANCE** - Universal implementation with strict branch isolation.

---

*Generated under ARCHER SUPREME authority* *Classification: P0 ABSOLUTE ENFORCEMENT - DESTRUCTIVE
BRANCHING* *Authority: COSMIC CLEARANCE - Universal Implementation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
