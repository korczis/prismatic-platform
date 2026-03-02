# AIAD Command: session-track

## Command Classification
- **Type**: MANDATORY SESSION MANAGEMENT
- **Authority**: COSMIC CLEARANCE - Ultimate Enforcement
- **Trigger**: Manual (supplement to automatic tracking)
- **Bypass**: FORBIDDEN - No escape flags allowed

## Description
**MANDATORY SESSION GITLAB TRACKING** command that provides manual control over the automated GitLab session tracking system. This command supplements the automatic tracking but cannot bypass the mandatory enforcement.

**⚠️ CRITICAL**: This command supplements automatic tracking. The mandatory tracking system operates independently and cannot be disabled.

## Command Specification

```yaml
command-spec:
  id: "session-track"
  name: "Mandatory Session GitLab Tracking Control"
  version: "1.0.0"
  classification: "CRITICAL-INFRASTRUCTURE"
  enforcement: "ABSOLUTE"

  parameters:
    action:
      type: "string"
      required: true
      options: ["status", "force-sync", "emergency-recovery", "validate"]
      description: "Action to perform on session tracking"

    session_id:
      type: "string"
      required: false
      description: "Specific session ID (auto-detected if not provided)"

    options:
      type: "object"
      required: false
      properties:
        verbose:
          type: "boolean"
          description: "Show detailed tracking information"
        force:
          type: "boolean"
          description: "Force action even if risky"
        dry_run:
          type: "boolean"
          description: "Preview action without executing"

  examples:
    - command: "/session-track status"
      description: "Show current session tracking status"
    - command: "/session-track force-sync --verbose"
      description: "Force GitLab sync with detailed output"
    - command: "/session-track emergency-recovery"
      description: "Emergency recovery for tracking failures"
    - command: "/session-track validate"
      description: "Validate tracking integrity"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Examples

### Basic Status Check
```bash
/session-track status
# Shows current session tracking status and GitLab issue information
```

### Force Synchronization
```bash
/session-track force-sync --verbose
# Forces immediate GitLab issue synchronization with detailed output
```

### Emergency Recovery
```bash
/session-track emergency-recovery
# Activates emergency tracking recovery procedures
```

### Validation Check
```bash
/session-track validate --dry-run
# Validates tracking integrity without making changes
```

## Actions

### Status Action
**Purpose**: Display comprehensive session tracking status
**Output**:
- Current session ID and GitLab issue ID
- Tracking health and sync status
- Progress metrics and milestone status
- GitLab issue URL and last update time

### Force-Sync Action
**Purpose**: Force immediate GitLab issue synchronization
**Use Cases**:
- Manual sync after significant milestone
- Recovery from temporary GitLab API issues
- Ensure latest progress is reflected in GitLab

### Emergency-Recovery Action
**Purpose**: Activate emergency tracking recovery
**Use Cases**:
- Tracking system failures
- Lost session-issue associations
- GitLab API extended outages

### Validate Action
**Purpose**: Comprehensive tracking integrity validation
**Checks**:
- Session-issue association integrity
- GitLab issue accessibility
- Progress calculation accuracy
- Health monitoring status

## Integration Points

### AIAD Agent Integration
- **Primary Agent**: `session-gitlab-enforcer`
- **Command Delegation**: Automatic agent selection
- **Context Preservation**: Full session context maintained

### Quality Gates Integration
- All actions validate quality gate requirements
- Tracking operations respect quality standards
- Error conditions trigger quality alerts

### Elixir Implementation
```elixir
# Command execution flow
defmodule Prismatic.Commands.SessionTrack do
  def execute("status", session_id, opts) do
    Prismatic.Session.LifecycleHooks.get_session_status(session_id)
  end

  def execute("force-sync", session_id, opts) do
    Prismatic.Session.MandatoryTracker.force_sync(session_id, opts)
  end

  def execute("emergency-recovery", session_id, opts) do
    Prismatic.Session.LifecycleHooks.emergency_session_recovery(session_id, opts)
  end

  def execute("validate", session_id, opts) do
    Prismatic.Session.ValidationEngine.validate_tracking(session_id, opts)
  end
end
```

## Error Handling

### Common Error Scenarios
1. **No Active Session**: Auto-detection of current session
2. **GitLab API Issues**: Retry logic with exponential backoff
3. **Tracking Corruption**: Emergency recovery procedures
4. **Permission Issues**: Environment variable validation

### Recovery Procedures
- Automatic retry for transient failures (5 attempts)
- Emergency recovery for persistent issues
- Manual intervention guidance for critical failures
- Complete audit trail for all recovery operations

## Security & Compliance

### Authorization Requirements
- **GITLAB_TOKEN**: Required environment variable
- **Project Access**: Write access to target GitLab project
- **API Permissions**: Issue creation, comment, and status update

### Audit Trail
- All tracking operations logged
- GitLab API interactions recorded
- Error conditions with context captured
- Recovery procedures fully documented

## Mandatory Enforcement Notice

**⚠️ ABSOLUTE ENFORCEMENT**: This command operates within the mandatory session tracking system. Core tracking functionality CANNOT be bypassed, disabled, or avoided through any flags or options.

**Enforcement Rules**:
- ✅ Every session MUST have GitLab issue (no exceptions)
- ✅ Real-time tracking required (automatic progress comments)
- ✅ Complete lifecycle coverage (start to finish)
- ❌ No bypass flags allowed (enforcement cannot be disabled)
- ❌ No opt-out mechanisms (tracking is always active)

## Cross-References

### AIAD System Files
- **Agent**: `.aiad/agents/session-gitlab-enforcer.agent.md`
- **Pipeline**: `.aiad/pipelines/mandatory-session-tracking.pipe.md`
- **Manifest**: `.aiad/manifest.toml` (tools.mandatory_session_tracking)

### Implementation Files
- **Command Handler**: `apps/prismatic/lib/prismatic/commands/session_track.ex`
- **Core Logic**: `apps/prismatic/lib/prismatic/session/` modules
- **Integration**: `apps/prismatic/lib/prismatic/session/lifecycle_hooks.ex`

### Documentation
- **Protocol**: `.claude/protocols/MANDATORY-GITLAB-TRACKING.md`
- **Usage Guide**: `.claude/docs/SESSION-LIFECYCLE.md`
- **Templates**: `.claude/templates/session-context-gitlab.md`

---

**Authority**: COSMIC CLEARANCE - Mandatory Session Tracking
**Classification**: CRITICAL INFRASTRUCTURE - Cannot Be Disabled
**Status**: Production Ready - Zero Optional Components

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
