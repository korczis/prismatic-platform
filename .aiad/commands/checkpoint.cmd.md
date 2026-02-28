# Checkpoint Command

**Create named checkpoints in conversation stack for easy restoration**

```command-spec yaml
command:
  name: checkpoint
  version: 1.0.0
  description: Create named checkpoints for stack restoration points
  category: stack-mode
  priority: P0
  authority: COSMIC_CLEARANCE
  classification: STATE_MANAGEMENT

  usage:
    - "/checkpoint <name>" - Create named checkpoint at current frame
    - "/checkpoint list" - List all available checkpoints
    - "/checkpoint delete <name>" - Delete specific checkpoint

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory

  integration:
    aiad: true
    stack_mode: true
    universal: true
    state_management: true

  features:
    - "Named restoration points"
    - "Stack state preservation"
    - "Context snapshot capture"
```

## Overview

The `/checkpoint` command creates named restoration points in the conversation stack for easy navigation and state management.

**Classification**: P0 ABSOLUTE ENFORCEMENT - COSMIC CLEARANCE
**Authority**: Universal across all AI tools
**Operation Type**: STATE MANAGEMENT - Non-destructive
**Integration**: Core AIAD capability - MANDATORY

## 🎯 Core Purpose

### Checkpoint Philosophy
- **Save Points**: Create named save points in conversation
- **Easy Navigation**: Quick restoration to known good states
- **Context Preservation**: Complete context and decision state capture
- **Branch Preparation**: Prepare for experimental branches

### Use Cases
- **Before Experiments**: Save state before trying risky approaches
- **Milestone Marking**: Mark completion of major phases
- **Decision Points**: Save before making critical decisions
- **Rollback Preparation**: Create restore points for safety

## Core Functionality

### Checkpoint Operations
- **Create**: Create named checkpoint at current frame
- **List**: Show all available checkpoints
- **Delete**: Remove unnecessary checkpoints
- **Metadata**: Track checkpoint creation and usage

### Checkpoint Structure
```yaml
checkpoint:
  name: string
  created_at: ISO8601
  frame_id: integer
  branch_id: string
  context_snapshot:
    active_decisions: array[string]
    files_modified: array[string]
    key_assumptions: array[string]
    conversation_summary: string
  metadata:
    purpose: string
    creator: string
    usage_count: integer
    last_accessed: ISO8601
```

## Implementation Requirements

### Checkpoint Storage
- **Persistent**: Checkpoints persist across sessions
- **Named Access**: Easy reference by human-readable names
- **Metadata Rich**: Complete context and decision capture
- **Branch Aware**: Track which branch checkpoint belongs to

### Context Capture
At checkpoint creation, capture:
- **Frame State**: Current frame ID and content
- **Decision History**: All decisions made up to this point
- **File State**: List of files created/modified
- **Conversation Summary**: Brief summary of conversation to this point
- **Branch Context**: Current branch information

## Checkpoint Operations

### `/checkpoint <name>` - Create Checkpoint
Create named checkpoint at current frame:
```
User: /checkpoint stable-auth-implementation
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                 CHECKPOINT CREATED                          │
├─────────────────────────────────────────────────────────────┤
│ Name: stable-auth-implementation                            │
│ Frame: 3 (Stack commands implementation)                    │
│ Branch: main                                                │
│ Created: 2026-01-21 10:45:33                               │
│                                                             │
│ CAPTURED STATE:                                             │
│ • Decisions: JWT auth, Joi validation, Stack commands      │
│ • Files: 8 files created/modified                          │
│ • Context: Full authentication + validation + stack impl   │
│                                                             │
│ Use /goto stable-auth-implementation to restore this state │
└─────────────────────────────────────────────────────────────┘
```

### `/checkpoint list` - List Checkpoints
Show all available checkpoints:
```
User: /checkpoint list
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                    AVAILABLE CHECKPOINTS                    │
├─────────────────────────────────────────────────────────────┤
│ 1. stable-auth-implementation                               │
│    Frame 3 | main | 2026-01-21 10:45:33                   │
│    State: Auth + validation + stack commands complete      │
│                                                             │
│ 2. pre-validation-experiment                                │
│    Frame 1 | main | 2026-01-21 10:32:00                   │
│    State: Basic auth design, ready for validation choice   │
│                                                             │
│ 3. working-prototype                                        │
│    Frame 5 | feature-branch | 2026-01-21 11:20:15         │
│    State: Complete working prototype with tests            │
├─────────────────────────────────────────────────────────────┤
│ Use /goto <name> to restore any checkpoint                 │
│ Use /checkpoint delete <name> to remove                    │
└─────────────────────────────────────────────────────────────┘
```

### `/checkpoint delete <name>` - Delete Checkpoint
Remove specific checkpoint:
```
User: /checkpoint delete old-experiment
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                  CHECKPOINT DELETED                         │
├─────────────────────────────────────────────────────────────┤
│ Deleted: old-experiment                                     │
│ Frame: 2 (Input validation alternatives)                   │
│ Created: 2026-01-21 09:15:22                               │
│                                                             │
│ This checkpoint is permanently removed.                    │
│ Cannot be restored.                                         │
└─────────────────────────────────────────────────────────────┘
```

## Usage Examples

### Strategic Checkpointing
```
User: We're about to try a risky refactoring. Let me create a checkpoint first.
User: /checkpoint pre-refactor-stable

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
