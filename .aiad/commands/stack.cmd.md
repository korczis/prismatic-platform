# Stack Command

**Stack-based conversation mode control plane**

`command-spec yaml command: name: stack version: 1.0.0 description: Display and manage conversation stack frames category: stack-mode priority: P0 authority: COSMIC_CLEARANCE classification: MANDATORY usage: - "/stack" - Display all conversation frames - "/stack summary" - Show frame summary with key decisions - "/stack export" - Export stack to file enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: aiad: true stack_mode: true universal: true`

## Overview

The `/stack` command is the primary interface for Stack-Based Conversation Mode, providing
visibility and control over the conversation frame stack.

**Classification**: P0 ABSOLUTE ENFORCEMENT - COSMIC CLEARANCE **Authority**: Universal across all
AI tools (Claude, ChatGPT, Gemini, etc.) **Integration**: Core AIAD capability - MANDATORY

## Core Functionality

### Frame Display - **Complete Stack**: Show all frames from Frame 0 to current - **Frame
Summaries**: User input + Assistant output + Key decisions - **Frame IDs**: Incremental numbering
for reference - **Timestamps**: When each frame was created

### Stack Information

```
Frame 0: Session Initialization
Frame 1: User Query → Assistant Response [Key Decision: X]
Frame 2: Follow-up → Implementation [Key Decision: Y]
Frame N: Current State
```

## Implementation Requirements

### Mandatory Frame Tracking Every Claude interaction MUST internally track: - **Frame ID**
(incremental: 0, 1, 2, ...) - **User Input Summary** (1-2 lines) - **Assistant Output Summary** (1-3
lines) - **Key Assumptions Introduced** - **Key Decisions or Conclusions Reached** - **Timestamp**
of frame creation

### Frame Structure

```yaml
frame:
  id: integer
  timestamp: ISO8601
  user_input: string (summary)
  assistant_output: string (summary)
  key_assumptions: array[string]
  key_decisions: array[string]
  dependencies: array[frame_id]
```

## Stack Operations

### `/stack` - Display Full Stack Show all frames with: - Frame ID and timestamp - User input
summary - Assistant output summary - Key decisions made - Frame dependencies

### `/stack summary` - Condensed View Show only: - Frame count - Key decision points - Current
active context - Available operations

### `/stack export` - Export Stack Export current stack to: - JSON format for programmatic access -
Markdown format for human review - Session context file format

## Integration Points

### AIAD Integration - **Agent Coordination**: All agents respect stack state - **Command
Integration**: Stack commands processed BEFORE normal responses - **Quality Gates**: Stack integrity
validation - **Documentation**: Auto-documentation of stack operations

### NO MERCY/NO DOUBTS Integration - **Frame Immutability**: Once created, frames cannot be modified
- **Complete Execution**: Stack operations complete fully or fail completely - **Evidence-Based**:
All stack operations logged and verifiable - **Zero Tolerance**: Stack inconsistencies cause
immediate halt

### Universal AI Tool Support This command MUST work across: - ✅ Claude Code - ✅ ChatGPT
integrations - ✅ Gemini integrations - ✅ Local LLM tools (Ollama) - ✅ Any AIAD-compliant AI tool

## Usage Examples

### Basic Stack Display

```
User: /stack
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                    CONVERSATION STACK                       │
├─────────────────────────────────────────────────────────────┤
│ Frame 0: Session Initialization [2026-01-21 10:30:00]      │
│ Frame 1: "Implement user auth" → Auth system design        │
│          Key Decision: JWT tokens, Redis sessions          │
│ Frame 2: "Add validation" → Input validation layer         │
│          Key Decision: Joi schema validation chosen         │
│ Frame 3: CURRENT STATE                                      │
├─────────────────────────────────────────────────────────────┤
│ Active Context: Frames 0-3 | Control: /frame, /pop, /fork  │
└─────────────────────────────────────────────────────────────┘
```

### Stack Summary

```
User: /stack summary
Assistant:
Stack Summary:
- Total Frames: 3
- Key Decisions: JWT auth, Joi validation
- Current Context: Full stack (0-3)
- Available Operations: frame, pop, fork, checkpoint
```

## Error Handling

### Empty Stack If no frames exist:

```
Stack is empty. This is the initialization frame (Frame 0).
```

### Stack Corruption If stack integrity fails:

```
CRITICAL: Stack integrity violation detected.
Enforcement: BLOCKING - Cannot proceed until stack restored.
Action: Use /stack export then reload session.
```

## Quality Assurance

### Stack Integrity Validation - Frame ID sequence validation - Timestamp ordering verification -
Dependency consistency checks - No cross-branch contamination

### Performance Requirements - Stack display: <100ms for 50 frames - Memory usage: <1MB for 100
frames - Export operations: <1s for full stack

## Documentation Integration

### Command Registry This command is registered in: - `.claude/COMMAND_REGISTRY.md` - Main command
listing - `.aiad/commands/stack.cmd.md` - This specification -
`.aiad/tests/stack-mode-enforcement-test.md` - Test coverage

### Related Commands - `/frame N` - Display specific frame details - `/pop N` - Remove last N frames
- `/fork N` - Branch from frame N - `/checkpoint <name>` - Mark current frame - `/goto <name>` -
Restore to checkpoint

## Compliance

### Mandatory Requirements - ✅ P0 Absolute Enforcement - ✅ Universal AI tool support - ✅ AIAD
integration compliance - ✅ NO MERCY/NO DOUBTS doctrine adherence - ✅ Stack-based conversation mode
core functionality

### Authority Level **COSMIC CLEARANCE** - This command has universal implementation authority
across all AI tools and platforms.

---

*Generated under ARCHER SUPREME authority* *Classification: P0 ABSOLUTE ENFORCEMENT* *Authority: COSMIC CLEARANCE - Universal Implementation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
