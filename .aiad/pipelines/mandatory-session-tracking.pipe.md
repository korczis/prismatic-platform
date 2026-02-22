# AIAD Pipeline: mandatory-session-tracking

**Doctrine**: **NO MERCY, NO DOUBTS** - Execute without compromise, act with absolute confidence

**[NO MERCY | NO DOUBTS] CERTIFIED**

## Pipeline Classification
- **Type**: MANDATORY INFRASTRUCTURE PIPELINE
- **Authority**: COSMIC CLEARANCE - Ultimate Enforcement
- **Trigger**: AUTOMATIC (every Claude Code session)
- **Bypass**: FORBIDDEN (no escape flags allowed)

## Description
**MANDATORY SESSION GITLAB TRACKING PIPELINE** that enforces GitLab issue creation and lifecycle management for EVERY Claude Code session without exception.

## Pipeline Specification

```yaml
pipeline-spec:
  id: "mandatory-session-tracking"
  name: "Mandatory Session GitLab Tracking"
  version: "2.0.0"
  classification: "P0-CRITICAL-MANDATORY"
  enforcement: "ABSOLUTE"

  trigger:
    type: "automatic"
    events:
      - "session_start"  # Every session start
      - "session_action" # Every action/tool use
      - "session_milestone" # Major achievements
      - "session_end"    # Session completion
    mandatory: true
    no_bypass: true

  variables:
    GITLAB_TOKEN: "${GITLAB_TOKEN}"  # Required
    PROJECT_ID: "korczis/prismatic-platform"
    ENFORCEMENT_LEVEL: "ABSOLUTE"
    BYPASS_ALLOWED: false  # Hard-coded

  phases:
    - id: "session-detection"
      name: "Session Detection & Issue Creation"
      timeout: "30s"
      mandatory: true
      agent: "session-gitlab-enforcer"

    - id: "progress-tracking"
      name: "Real-time Progress Tracking"
      timeout: "continuous"
      mandatory: true
      agent: "session-gitlab-enforcer"

    - id: "milestone-tracking"
      name: "Milestone & Achievement Tracking"
      timeout: "event-driven"
      mandatory: true
      agent: "session-gitlab-enforcer"

    - id: "completion-documentation"
      name: "Session Completion & Documentation"
      timeout: "60s"
      mandatory: true
      agent: "session-gitlab-enforcer"
```

## Execution Phases (MANDATORY - NO BYPASS)

### Phase 1: Session Detection & Issue Creation (Automatic - 30 seconds)

#### 🚨 Immediate Actions (No User Interaction)
```bash
# 1. Detect session start
session_id=$(detect_session_start)

# 2. Generate session metadata
session_data=$(generate_session_metadata $session_id)

# 3. Create GitLab issue (MANDATORY)
gitlab_issue=$(create_mandatory_gitlab_issue "$session_data")

# 4. Store session-issue association
store_association $session_id $gitlab_issue.id

# 5. Add initial progress comment
add_initial_comment $gitlab_issue.id "$session_data"

# 6. Update session context file
update_session_context $session_id $gitlab_issue
```

#### ✅ Success Criteria (All REQUIRED)
- [ ] GitLab issue created successfully
- [ ] Session-issue association stored
- [ ] Initial progress comment added
- [ ] Session context file updated
- [ ] Real-time tracking activated

---

### Phase 2: Real-time Progress Tracking (Continuous)

#### 🔄 Automatic Action Tracking
```bash
# Every user action triggers:
on_user_action() {
  local action="$1"
  local session_id="$2"

  # Get associated GitLab issue
  issue_id=$(get_issue_for_session $session_id)

  # Calculate progress
  progress=$(calculate_progress $session_id "$action")

  # Add progress comment (AUTOMATIC)
  add_progress_comment $issue_id "$action" "$progress"

  # Update issue status if milestone reached
  if [[ $progress.percentage -ge $milestone_threshold ]]; then
    update_issue_status $issue_id $progress.status
  fi
}
```

#### 📊 Tracked Actions (All Automatic)
- **Tool Usage**: Every Read, Write, Edit, Bash, etc.
- **Command Execution**: Every /orchestrate, /evolve, etc.
- **File Operations**: Create, modify, delete operations
- **Quality Gates**: Compilation, testing, quality checks
- **Major Milestones**: Significant achievements or deliverables

---

### Phase 3: Milestone & Achievement Tracking (Event-driven)

#### 🎯 Milestone Detection
```bash
# Automatic milestone detection
detect_milestones() {
  local session_id="$1"
  local issue_id=$(get_issue_for_session $session_id)

  # Check for various milestone types
  check_quality_milestones $session_id $issue_id
  check_deliverable_milestones $session_id $issue_id
  check_achievement_milestones $session_id $issue_id
  check_completion_milestones $session_id $issue_id
}

# Quality milestone tracking
check_quality_milestones() {
  local session_id="$1"
  local issue_id="$2"

  # Run quality gates
  quality_result=$(mix quality.gates)

  if [[ $quality_result == "100/100" ]]; then
    add_milestone_comment $issue_id "🏆 Quality Milestone" "100/100 ABSOLUTE PERFECTION maintained"
    update_milestone_status $issue_id "quality-perfect"
  fi
}
```

#### 🏆 Achievement Categories
- **Quality Achievements**: 100/100 scores, zero warnings
- **Deliverable Achievements**: Major files created, features completed
- **Technical Achievements**: Successful compilations, passing tests
- **Integration Achievements**: Successful deployments, integrations

---

### Phase 4: Session Completion & Documentation (Automatic - 60 seconds)

#### ✅ Session Finalization
```bash
# Automatic session completion
complete_session() {
  local session_id="$1"
  local issue_id=$(get_issue_for_session $session_id)

  # 1. Generate session summary
  session_summary=$(generate_session_summary $session_id)

  # 2. Document all deliverables
  deliverables=$(document_session_deliverables $session_id)

  # 3. Add final documentation comment
  add_completion_comment $issue_id "$session_summary" "$deliverables"

  # 4. Close GitLab issue
  close_gitlab_issue $issue_id "Session completed successfully"

  # 5. Archive session-issue association
  archive_session_association $session_id $issue_id

  # 6. Update final session context
  finalize_session_context $session_id $issue_id
}
```

#### 📋 Final Documentation (All Automatic)
- **Session Summary**: Complete session overview
- **Deliverables List**: All files created/modified
- **Achievement Summary**: All milestones reached
- **Quality Metrics**: Final quality state
- **Time Tracking**: Total session duration and efficiency

## Integration Architecture

### 🔌 **System Integration Points**
```elixir
# Claude Code session hooks (MANDATORY)
defmodule SessionEnforcement do
  # Session start hook (cannot be bypassed)
  def on_session_start(session_data) do
    MandatorySessionTracking.create_issue(session_data)
  end

  # Action hook (every tool use)
  def on_action(session_id, action) do
    MandatorySessionTracking.track_progress(session_id, action)
  end

  # Session end hook (automatic)
  def on_session_end(session_id) do
    MandatorySessionTracking.complete_session(session_id)
  end
end
```

### 🛠 **GitLab API Integration**
```elixir
defmodule GitLabEnforcer do
  # MANDATORY issue creation (no error tolerance)
  def create_mandatory_issue(session_data) do
    case GitLab.API.create_issue(%{
      title: generate_title(session_data),
      description: generate_description(session_data),
      labels: ["session-tracking", "mandatory", "automated"]
    }) do
      {:ok, issue} ->
        store_association(session_data.id, issue.id)
        {:ok, issue}
      {:error, reason} ->
        # CRITICAL: Session cannot proceed without issue
        raise "MANDATORY GitLab issue creation failed: #{reason}"
    end
  end
end
```

### 📊 **Progress Calculation Engine**
```elixir
defmodule ProgressCalculator do
  # Real-time progress calculation
  def calculate_progress(session_id, action) do
    session_data = get_session_data(session_id)

    %{
      percentage: calculate_percentage(session_data, action),
      status: determine_status(session_data, action),
      files_modified: get_modified_files(session_id),
      quality_gates: get_quality_status(),
      milestones: get_reached_milestones(session_id),
      estimated_completion: estimate_completion(session_data)
    }
  end
end
```

## Configuration (MANDATORY - NO BYPASS)

### 🔒 **Enforcement Configuration**
```yaml
# .aiad/config/mandatory-enforcement.yaml
mandatory_session_tracking:
  enabled: true  # Cannot be changed
  bypass_flags: []  # No bypass allowed
  enforcement_level: "ABSOLUTE"

  gitlab:
    api_url: "https://gitlab.com/api/v4"
    project_id: "korczis/prismatic-platform"
    token_env: "GITLAB_TOKEN"
    mandatory: true

  tracking:
    real_time_comments: true
    progress_metrics: true
    file_tracking: true
    quality_integration: true
    milestone_detection: true

  failure_handling:
    allow_session_without_issue: false  # NEVER
    retry_attempts: 5
    failure_escalation: "BLOCK_SESSION"
```

### 📋 **Session Context Template Updates**
```markdown
# Session Context Template (Updated with Mandatory GitLab)

## GitLab Issue Tracking (MANDATORY)

**GitLab Issue**: [#{issue.iid}](#{issue.web_url})
**Status**: #{issue.state}
**Progress**: Real-time tracking in GitLab comments
**Created**: #{issue.created_at}

### Progress Tracking
- [ ] Session Started (0%)
- [ ] Initial Setup (10-20%)
- [ ] Core Tasks (20-80%)
- [ ] Quality Validation (80-90%)
- [ ] Session Completion (100%)

### Real-time Updates
All progress is automatically tracked in GitLab issue comments with:
- Action descriptions
- Progress percentages
- Files modified
- Quality gate results
- Milestone achievements
```

## Quality & Safety Enforcement

### ✅ **Mandatory Quality Gates**
- **GitLab API Availability**: Session blocked if GitLab unavailable
- **Issue Creation Success**: Session blocked if issue creation fails
- **Real-time Sync**: Session blocked if progress tracking fails
- **Complete Coverage**: Every action must be tracked (no exceptions)
- **Lifecycle Completeness**: Session must complete full tracking lifecycle

### 🛡️ **Safety Mechanisms**
- **Retry Logic**: Automatic retry for API failures (5 attempts)
- **Escalation**: Session blocking if mandatory tracking fails
- **Health Monitoring**: Continuous monitoring of GitLab integration
- **Error Recovery**: Automatic recovery with complete audit trail
- **Data Integrity**: Guaranteed session-issue association integrity

### 📊 **Success Metrics (All REQUIRED)**
- **100% Session Coverage**: Every session has GitLab issue
- **Real-time Sync Rate**: 100% actions tracked in real-time
- **Completion Rate**: 100% sessions complete full lifecycle
- **Data Integrity**: 100% session-issue associations maintained
- **Quality Integration**: 100% quality gate results tracked

## Implementation Files

### 🛠 **Core Implementation**
```
apps/prismatic/lib/prismatic/session/
├── gitlab_enforcer.ex          # Core enforcement logic
├── mandatory_tracker.ex        # Mandatory tracking engine
├── progress_calculator.ex      # Real-time progress calculation
├── lifecycle_manager.ex        # Complete lifecycle management
└── integration_hooks.ex        # Claude Code integration hooks
```

### 🔗 **AIAD Integration**
```
.aiad/
├── agents/session-gitlab-enforcer.agent.md  # This agent
├── pipelines/mandatory-session-tracking.pipe.md  # This pipeline
├── config/mandatory-enforcement.yaml       # Configuration
└── hooks/session-enforcement.hook.md       # Enforcement hooks
```

### 📚 **Documentation Updates**
```
.claude/
├── protocols/MANDATORY-GITLAB-TRACKING.md  # Complete protocol
├── docs/SESSION-LIFECYCLE.md              # Lifecycle documentation
└── templates/session-context-gitlab.md    # Updated template
```

---

**Authority**: COSMIC CLEARANCE - Ultimate Session Enforcement
**Classification**: CRITICAL INFRASTRUCTURE - Cannot Be Bypassed
**Enforcement**: ABSOLUTE - No Optional Components
**Status**: Production Ready - Zero Tolerance for Non-Compliance

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
