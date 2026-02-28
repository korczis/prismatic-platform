# Frame Command

**Individual conversation frame inspection and management**

`command-spec yaml command: name: frame version: 1.0.0 description: Display and inspect specific conversation frames category: stack-mode priority: P0 authority: COSMIC_CLEARANCE classification: MANDATORY usage: - "/frame N" - Display frame N details - "/frame current" - Display current frame - "/frame list" - List all frame IDs with brief summaries enforcement: doctrine: "no-mercy-no-doubts" version: "2.0.0" compliance: mandatory integration: aiad: true stack_mode: true universal: true`

## Overview

The `/frame` command provides detailed inspection of individual conversation frames within the
Stack-Based Conversation Mode.

**Classification**: P0 ABSOLUTE ENFORCEMENT - COSMIC CLEARANCE **Authority**: Universal across all
AI tools **Integration**: Core AIAD capability - MANDATORY

## Core Functionality

### Frame Inspection - **Detailed View**: Complete frame information - **Metadata Display**:
Timestamps, dependencies, decisions - **Context Analysis**: Relationship to other frames -
**Decision Audit**: Track all decisions made in frame

### Frame Operations - **Individual Frame Display**: Show complete frame details - **Current
Frame**: Show active frame information - **Frame Listing**: Overview of all available frames

## Implementation Requirements

### Frame Detail Structure

```yaml
frame_detail:
  id: integer
  timestamp: ISO8601
  type: "user_input" | "assistant_response" | "system_event"
  content:
    user_input: string (full)
    assistant_output: string (full)
    summary: string (brief)
  metadata:
    key_assumptions: array[string]
    key_decisions: array[string]
    files_modified: array[string]
    dependencies: array[frame_id]
    frame_size: integer (estimated chars)
  validation:
    integrity_hash: string
    dependency_valid: boolean
    timestamp_sequence: boolean
```

## Frame Operations

### `/frame N` - Display Specific Frame Show complete details for frame N: - Full user input (if
frame contains user input) - Complete assistant response (if frame contains response) - All key
decisions made in that frame - Files modified during that frame - Dependencies on other frames -
Frame integrity status

### `/frame current` - Current Frame Details Show details for the currently active frame: - Current
frame ID - Content summary - Active context scope - Available operations

### `/frame list` - Frame Overview Show all frames with brief summaries: - Frame ID and timestamp -
Content type (user/assistant/system) - Key decision summary (1 line) - Frame size estimate

## Usage Examples

### Specific Frame Display

```
User: /frame 2
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                      FRAME 2 DETAILS                       │
├─────────────────────────────────────────────────────────────┤
│ ID: 2                                                       │
│ Timestamp: 2026-01-21 10:35:22                             │
│ Type: User Input → Assistant Response                       │
├─────────────────────────────────────────────────────────────┤
│ USER INPUT:                                                 │
│ "Add input validation to the authentication system"        │
│                                                             │
│ ASSISTANT OUTPUT:                                           │
│ "Implementing Joi schema validation with custom rules..."   │
│ - Created validation middleware                             │
│ - Added password strength requirements                      │
│ - Implemented email format validation                       │
├─────────────────────────────────────────────────────────────┤
│ KEY DECISIONS:                                              │
│ • Joi validation library selected over Yup                 │
│ • Custom password complexity rules: 8+ chars, mixed case   │
│ • Email validation with domain whitelist option            │
├─────────────────────────────────────────────────────────────┤
│ FILES MODIFIED:                                             │
│ • src/middleware/validation.js (created)                    │
│ • src/auth/validators.js (created)                          │
│ • src/config/validation-rules.js (created)                 │
├─────────────────────────────────────────────────────────────┤
│ DEPENDENCIES: Frame 1 (auth system design)                 │
│ INTEGRITY: ✅ Valid | SIZE: ~2.1KB                          │
└─────────────────────────────────────────────────────────────┘
```

### Current Frame

```
User: /frame current
Assistant:
Current Frame: 3
Type: Assistant Response (in progress)
Context: Full stack (0-3)
Content: Implementing stack mode commands...
Dependencies: Frames 0, 1, 2
```

### Frame List

```
User: /frame list
Assistant:
┌─────────────────────────────────────────────────────────────┐
│                        FRAME LIST                           │
├─────────────────────────────────────────────────────────────┤
│ Frame 0: Session Init [10:30:00] - Initialization           │
│ Frame 1: User→Asst [10:32:15] - Auth system design (1.8KB) │
│ Frame 2: User→Asst [10:35:22] - Input validation (2.1KB)   │
│ Frame 3: CURRENT [10:38:45] - Stack commands (in progress) │
└─────────────────────────────────────────────────────────────┘
```

## Error Handling

### Frame Not Found

```
Frame 5 does not exist.
Available frames: 0-3
Use /frame list to see all frames.
```

### Invalid Frame ID

```
Invalid frame ID: "abc"
Frame IDs must be integers. Use /frame list to see available frames.
```

### Frame Integrity Error

```
CRITICAL: Frame 2 integrity violation detected.
Hash mismatch: Expected abc123, Found def456
Action: Stack corruption detected - use /stack export for recovery.
```

## Advanced Operations

### Frame Dependencies Track which frames depend on others: - Direct dependencies (frame builds on
previous) - Indirect dependencies (frame references earlier decisions) - Circular dependency
detection (should never occur)

### Frame Validation - Timestamp sequence validation - Content integrity verification - Dependency
consistency checks - Frame size and structure validation

## Integration Points

### Stack Mode Integration - **Frame Navigation**: Part of complete stack control - **Context
Management**: Understanding frame relationships - **Audit Trail**: Complete decision tracking

### AIAD Integration - **Agent Frame Awareness**: All agents understand frame context - **Command
Processing**: Frame inspection processed immediately - **Quality Validation**: Frame integrity as
quality gate

## Quality Assurance

### Performance Requirements - Frame display: <50ms for typical frame - Frame list: <100ms for 50
frames - Integrity check: <10ms per frame

### Memory Management - Frame caching for frequently accessed frames - Lazy loading for large frame
content - Automatic cleanup of corrupted frames

## Compliance

### Mandatory Requirements - ✅ P0 Absolute Enforcement - ✅ Universal AI tool support - ✅ Complete
frame detail display - ✅ Integrity validation - ✅ Performance requirements met

### Authority Level **COSMIC CLEARANCE** - Universal implementation across all AI tools and
platforms.

---

*Generated under ARCHER SUPREME authority* *Classification: P0 ABSOLUTE ENFORCEMENT* *Authority: COSMIC CLEARANCE - Universal Implementation*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
