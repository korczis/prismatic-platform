# /debrief - Session Context Restoration Command

**Command**: `/debrief`
**Agent**: `session-context-synthesizer`
**Category**: context_management
**Priority**: critical

## Description

Automatic session context restoration command that loads the latest session context and provides a quick debrief of previous work, current platform state, and recommended next steps.

## Command Specification

```command-spec yaml
command-spec:
  id: "debrief"
  name: "/debrief"
  version: "1.0.0"
  agent: "session-context-synthesizer"

  invocation:
    prefix: "/"
    argument_hint: "[SESSION-FILE or DATE]"
    model: "claude-sonnet-4-20250514"
    tools: [Read, Glob, Bash, Grep]

  parameters:
    - name: "session_reference"
      position: 1
      required: false
      type: "string"
      description: "Specific session file or date (default: latest)"

  options:
    - name: "--full"
      type: "boolean"
      default: false
      description: "Show full session details"

    - name: "--quiet"
      type: "boolean"
      default: false
      description: "Minimal output mode"

  metadata:
    category: "context_management"
    priority: "critical"
    auto_execute: true
    source: ".claude/commands/debrief.md"
    aiad_version: "1.0.0"
```

## Agent Association

This command invokes the **session-context-synthesizer** agent, which provides:
- Session context discovery and loading
- Platform state summarization
- Previous session accomplishment extraction
- Recommended next steps generation
- Automatic execution on session start

## Parameters

- **$1** (session_reference): Specific session file or date (default: latest)

## Options

- `--full`: Show full session details
- `--quiet`: Minimal output mode

## Usage Examples

```bash
# Load latest session context (default)
/debrief

# Load specific session by date
/debrief 2025-12-11

# Load specific session file
/debrief 2025-12-11-archer-supreme-session.md

# Full details
/debrief --full

# Quiet mode
/debrief --quiet
```

## Auto-Execution

This command is automatically executed at the start of every Claude Code session per the Automatic Startup Context Protocol.

## Output Format

```markdown
**Context loaded**: .claude/session-context/2025-12-11-archer-supreme-session.md
**Previous session**: December 11, 2025 - ARCHER SUPREME Mission Complete

## Quick Summary
[2-3 sentences on achievements]

## Platform State
- Compilation: X warnings (dev/test/prod)
- Tests: X/X passing
- Quality: X/100
- Production: [STATUS]

## Key Deliverables
- [deliverable-1]
- [deliverable-2]
- [deliverable-3]

## Recommended Next Steps
1. [suggestion-1]
2. [suggestion-2]
3. [suggestion-3]

**Ready for directive.**
```

## Workflow

```
/debrief [session]
    |
    v
PHASE 1: SESSION DISCOVERY
    - Scan .claude/session-context/
    - Find latest or specified session
    - Load session file
    |
    v
PHASE 2: CONTEXT EXTRACTION
    - Parse session content
    - Extract accomplishments
    - Identify deliverables
    - Note outstanding TODOs
    |
    v
PHASE 3: PLATFORM STATE
    - Check compilation status
    - Verify test results
    - Get quality score
    - Check production status
    |
    v
PHASE 4: SYNTHESIS
    - Generate summary
    - Recommend next steps
    - Present debrief report
```

## Session Context Location

Sessions are stored in `.claude/session-context/` with naming:
`YYYY-MM-DD-{agent-or-mission-name}-session.md`

---

**Migration Information**:
- **Source**: .claude/commands/debrief.md
- **AIAD Version**: 1.0.0
