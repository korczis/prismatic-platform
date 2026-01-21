# Stack Mode Commands

**Description**: Stack-based conversation mode control commands for frame management, branching, and navigation.

```command-spec yaml
id: "stack-mode"
name: "/stack"
version: "2.0.0"
classification: "P0_ABSOLUTE"
authority: "COSMIC_CLEARANCE"
enforcement: mandatory

aliases:
  - "/stack"
  - "/frame"
  - "/pop"
  - "/fork"
  - "/checkpoint"
  - "/goto"
  - "/tree"
  - "/graph"
  - "/timeline"
  - "/stats"
  - "/analyze"
  - "/insights"

description: |
  Stack-based conversation mode provides frame-based epistemic architecture
  for non-linear reasoning, backtracking, and decision auditability.

  ALL Claude interactions operate in Stack-Based Conversation Mode.
  NO EXCEPTIONS - P0 ABSOLUTE ENFORCEMENT.

parameters:
  - name: "frame_id"
    type: "integer"
    required: false
    description: "Frame number for /frame, /pop, /fork commands"
  - name: "checkpoint_name"
    type: "string"
    required: false
    description: "Checkpoint name for /checkpoint, /goto commands"
  - name: "view_option"
    type: "string"
    required: false
    description: "View option for /tree (--compact, --details)"

commands:
  core:
    stack:
      syntax: "/stack"
      description: "Display all conversation frames with summaries"
      blocking: false

    frame:
      syntax: "/frame N"
      description: "Show complete details of frame N"
      parameters: ["frame_id"]
      blocking: false

    pop:
      syntax: "/pop N"
      description: "Remove last N frames and revert state"
      parameters: ["frame_count"]
      blocking: true
      destructive: true

    fork:
      syntax: "/fork N"
      description: "Create new branch starting from frame N"
      parameters: ["frame_id"]
      blocking: true
      destructive: true

    checkpoint:
      syntax: "/checkpoint <name>"
      description: "Mark current frame with named checkpoint"
      parameters: ["checkpoint_name"]
      blocking: false

    goto:
      syntax: "/goto <name>"
      description: "Restore stack state to named checkpoint"
      parameters: ["checkpoint_name"]
      blocking: true
      destructive: true

  enhanced_views:
    tree:
      syntax: "/tree [--compact|--details]"
      description: "Visual stack tree display"
      parameters: ["view_option"]
      blocking: false

    graph:
      syntax: "/graph [--relationships]"
      description: "Graph-based conversation visualization"
      parameters: ["view_option"]
      blocking: false

    timeline:
      syntax: "/timeline [--detailed]"
      description: "Chronological conversation view"
      parameters: ["view_option"]
      blocking: false

  analytics:
    stats:
      syntax: "/stats"
      description: "Conversation statistics"
      blocking: false

    analyze:
      syntax: "/analyze"
      description: "AI-powered conversation analysis"
      blocking: false

    insights:
      syntax: "/insights"
      description: "Pattern insights and recommendations"
      blocking: false

enforcement:
  doctrine: "no-mercy-no-doubts"
  version: "2.0.0"
  compliance: mandatory
  classification: "P0_ABSOLUTE"

  rules:
    - "Commands MUST be processed BEFORE normal replies"
    - "Frames are IMMUTABLE once created"
    - "Active context = current stack ONLY"
    - "No cross-branch knowledge bleeding"
    - "Fail-loud on ambiguity"

outputs:
  - type: "stack_display"
    description: "Formatted stack tree or list"
  - type: "frame_details"
    description: "Complete frame information"
  - type: "operation_confirmation"
    description: "Confirmation of destructive operations"

triggers:
  - pattern: "^/stack"
    action: "display_stack"
  - pattern: "^/frame\\s+(\\d+)"
    action: "show_frame_details"
  - pattern: "^/pop\\s+(\\d+)"
    action: "pop_frames"
  - pattern: "^/fork\\s+(\\d+)"
    action: "fork_from_frame"
  - pattern: "^/checkpoint\\s+(\\S+)"
    action: "create_checkpoint"
  - pattern: "^/goto\\s+(\\S+)"
    action: "restore_checkpoint"
  - pattern: "^/tree"
    action: "display_tree"
  - pattern: "^/graph"
    action: "display_graph"
  - pattern: "^/timeline"
    action: "display_timeline"
  - pattern: "^/stats"
    action: "display_stats"
  - pattern: "^/analyze"
    action: "analyze_conversation"
  - pattern: "^/insights"
    action: "generate_insights"

documentation:
  guide: ".aiad/guides/STACK-MODE-DETAILED-DOCUMENTATION-WITH-EXAMPLES.md"
  enhanced_dx: ".aiad/guides/STACK-MODE-ENHANCED-DX-COMMANDS.md"
  tests: ".aiad/tests/stack-mode-enforcement-test.md"

metadata:
  created: "2026-01-21"
  updated: "2026-01-21"
  author: "ARCHER SUPREME"
  authority: "COSMIC CLEARANCE"
```

## Usage

### Core Commands

```bash
# Display conversation stack
/stack

# Show specific frame details
/frame 3

# Remove last 2 frames and revert state
/pop 2

# Branch from frame 1
/fork 1

# Create checkpoint at current frame
/checkpoint "decision_point"

# Restore to named checkpoint
/goto "decision_point"
```

### Enhanced Views (v2.0.0)

```bash
# Tree visualization
/tree
/tree --compact
/tree --details

# Graph visualization
/graph
/graph --relationships

# Timeline view
/timeline
/timeline --detailed

# Analytics
/stats
/analyze
/insights
```

## Behavioral Rules

1. **Frame Immutability**: Once created, frames cannot be modified
2. **Stack-Only Context**: Active state defined ONLY by current stack
3. **No Cross-Branch Merging**: Never merge knowledge across branches
4. **Fail-Loud Policy**: Ambiguity → stop and explain
5. **Command Priority**: Process commands BEFORE normal responses

## Authority

- **Classification**: P0 ABSOLUTE ENFORCEMENT
- **Authority**: COSMIC CLEARANCE
- **Doctrine**: NO MERCY, NO DOUBTS v2.0.0
- **Bypass Options**: NONE