
<!-- ORCHESTRATION_FANOUT:BEGIN -->
## 🤖 Orchestration Runtime Contract

```yaml
orchestration:
  enabled: true
  selection: automatic
  execution: parallel
  min_agents: 3
  max_agents: 6
  require_task_fanout: true
  fallback: explicit_serial_reason_required
  protocol_ref: .aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md
```

**MANDATORY FIRST ACTION** (binding for `/chatgpt-sync`):

Before doing implementation work, launch parallel `Task`/`Agent` tool invocations for the selected agents in a SINGLE assistant message. Do not merely describe agents. Do not run serial-only analysis unless the user explicitly passes `--serial` and you state the reason. The command is **failed** if fewer than `min_agents` (3) are launched when `Task`/`Agent` is available.

**Selection algorithm** (full spec: `.aiad/protocols/COMMAND_ORCHESTRATION_RUNTIME.md` §4):
1. Classify the mission (domain, complexity, risk).
2. Score agents from `.aiad/agents/registry.jsonl` by:
   explicit binding > capability match > domain match > priority (P1>P2>P3>P4) > tools availability > coordination role > safety/verification role.
3. Select between 3 and 6 top-scoring agents, ensuring **disjoint file scopes** to avoid lock contention.
4. Launch ALL selected agents in a SINGLE assistant message with multiple `Task`/`Agent` tool calls.
5. Synthesize the parallel results.
6. Enforce platform quality gates (ZERO/SEAL/PERF/HYGIENE/NMND/TACH/DEPS/RDME) before reporting completion.

**Anti-patterns (FORBIDDEN under this contract)**:
- Sequential agent launches when tracks are independent.
- Describing the orchestration plan in prose instead of executing it.
- Falling back to single-agent serial work without `--serial` plus a stated reason.
- Skipping the post-fanout quality gate run.

<!-- ORCHESTRATION_FANOUT:END -->


# /chatgpt-sync - ChatGPT Project Synchronization Command

**Command Type**: AI Integration
**Domain**: Project Synchronization
**Authority**: Strategic Execution
**Created**: 2025-12-05
**AIAD Compliance**: v1.0

## Command Specification

```yaml
command-spec:
  name: chatgpt-sync
  version: "1.0.0"
  type: strategic-execution
  domain: project-synchronization

  agent: chatgpt-integration-commander

  parameters:
    - name: action
      type: string
      required: false
      default: "sync"
      options: ["sync", "upload", "create", "status", "list"]
      description: "Synchronization action to perform"

    - name: project
      type: string
      required: false
      description: "ChatGPT project name (auto-detected if not provided)"

    - name: mode
      type: string
      required: false
      default: "incremental"
      options: ["full", "incremental", "forced"]
      description: "Synchronization mode"

    - name: since
      type: string
      required: false
      description: "For incremental: sync changes since date/commit"

    - name: dry-run
      type: boolean
      required: false
      default: false
      description: "Preview changes without actual upload"

    - name: auto-create
      type: boolean
      required: false
      default: true
      description: "Automatically create ChatGPT project if not exists"

  interfaces:
    mcp: "chatgpt:sync:*"
    agent: "chatgpt-integration-commander"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Patterns

### 🚀 Basic Synchronization
```bash
# Auto-sync with current project
/chatgpt-sync

# Sync to specific project
/chatgpt-sync --project "prismatic-platform-v2"

# Full synchronization (complete re-upload)
/chatgpt-sync --mode full
```

### 🔄 Incremental Updates
```bash
# Sync changes since last week
/chatgpt-sync --mode incremental --since "2025-11-28"

# Sync changes since specific commit
/chatgpt-sync --mode incremental --since "a1b2c3d"

# Automatic incremental (detects last sync point)
/chatgpt-sync --mode incremental
```

### 🎯 Project Management
```bash
# Create new ChatGPT project
/chatgpt-sync --action create --project "prismatic-consultation-2025"

# Check sync status
/chatgpt-sync --action status

# List all ChatGPT projects
/chatgpt-sync --action list
```

### 🔍 Preview & Validation
```bash
# Dry run to preview changes
/chatgpt-sync --dry-run

# Forced sync (override conflicts)
/chatgpt-sync --mode forced --project "emergency-consultation"
```

### 📦 Combined Workflows
```bash
# Pack and sync in one command
/chatgpt-sync --action upload --mode full --auto-create

# Emergency full refresh
/chatgpt-sync --mode forced --action create --project "emergency-$(date +%Y%m%d)"
```

## Synchronization Actions

### 🔄 Sync Action (Default)
- **Purpose**: Intelligent synchronization of platform state to ChatGPT
- **Behavior**: Auto-detects changes and uploads optimally
- **Mode Support**: Full, incremental, forced
- **Features**: Conflict detection, automatic retry, progress tracking

### 📤 Upload Action
- **Purpose**: Direct upload of current platform state
- **Behavior**: Creates fresh archive and uploads to specified project
- **Mode Support**: Full, forced
- **Features**: Archive optimization, upload validation, completion confirmation

### 🆕 Create Action
- **Purpose**: Create new ChatGPT project with initial platform context
- **Behavior**: Sets up new project and uploads comprehensive initial context
- **Mode Support**: Full only
- **Features**: Project naming, initial context optimization, setup verification

### 📊 Status Action
- **Purpose**: Display current synchronization status and project information
- **Behavior**: Shows last sync time, project state, pending changes
- **Mode Support**: N/A (informational only)
- **Features**: Detailed status, change detection, sync recommendations

### 📋 List Action
- **Purpose**: List all available ChatGPT projects and their status
- **Behavior**: Enumerates projects with sync status and metadata
- **Mode Support**: N/A (informational only)
- **Features**: Project filtering, status summary, quick access commands

## Synchronization Modes

### 🔄 Incremental Mode (Default)
- **Strategy**: Only sync changes since last successful synchronization
- **Performance**: Very fast (30 seconds - 2 minutes)
- **Bandwidth**: Minimal (only changed content)
- **Use Case**: Regular development workflow, ongoing consultations
- **Features**: Change detection, delta optimization, conflict resolution

### 📦 Full Mode
- **Strategy**: Complete re-synchronization of entire platform state
- **Performance**: Moderate (3-8 minutes)
- **Bandwidth**: High (complete archive upload)
- **Use Case**: Initial setup, major architecture changes, quarterly reviews
- **Features**: Complete context refresh, comprehensive validation

### ⚡ Forced Mode
- **Strategy**: Override any conflicts and force synchronization
- **Performance**: Variable (depends on conflicts)
- **Bandwidth**: Variable (based on resolution strategy)
- **Use Case**: Emergency updates, conflict resolution, manual overrides
- **Features**: Conflict override, manual validation, emergency protocols

## Project Management

### 🎯 Project Auto-Detection
```elixir
def detect_chatgpt_project() do
  # 1. Check for explicit project configuration
  case load_project_config() do
    {:ok, project} -> {:ok, project}
    {:error, :not_found} -> auto_discover_project()
  end
end

def auto_discover_project() do
  # 2. Auto-discover based on platform state and naming conventions
  project_name = generate_project_name()
  case find_existing_project(project_name) do
    {:ok, project} -> {:ok, project}
    {:error, :not_found} -> create_project_if_needed(project_name)
  end
end
```

### 🆔 Project Naming Strategy
```elixir
def generate_project_name() do
  platform_version = get_platform_version()
  timestamp = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string()

  "prismatic-platform-#{platform_version}-#{timestamp}"
end

def generate_consultation_project_name(topic) do
  sanitized_topic = sanitize_for_filename(topic)
  timestamp = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string()

  "prismatic-consultation-#{sanitized_topic}-#{timestamp}"
end
```

### 📊 Project Metadata Management
- **Creation Timestamp**: When project was first created
- **Last Sync**: Most recent successful synchronization
- **Sync History**: Complete history of all synchronization operations
- **Content Hash**: Hash of current project content for change detection
- **Project Purpose**: Consultation, development, review, emergency

## Command Implementation

### 🔧 Core Synchronization Engine
```elixir
def execute_chatgpt_sync(params) do
  action = Map.get(params, :action, "sync")
  mode = Map.get(params, :mode, "incremental")
  dry_run = Map.get(params, :dry_run, false)

  # 1. Initialize integration commander
  {:ok, commander} = ChatGPTIntegrationCommander.start_link()

  # 2. Determine target project
  {:ok, project} = resolve_target_project(params)

  # 3. Execute action
  case action do
    "sync" -> perform_synchronization(commander, project, mode, dry_run)
    "upload" -> perform_upload(commander, project, mode, dry_run)
    "create" -> create_new_project(commander, params)
    "status" -> get_sync_status(commander, project)
    "list" -> list_all_projects(commander)
  end
end
```

### 📈 Change Detection Engine
```elixir
def detect_changes_since_last_sync(project) do
  last_sync = get_last_sync_timestamp(project)

  %{
    files_changed: detect_file_changes(last_sync),
    documentation_updates: detect_doc_changes(last_sync),
    architecture_changes: detect_arch_changes(last_sync),
    configuration_updates: detect_config_changes(last_sync),
    new_features: detect_feature_additions(last_sync)
  }
end
```

### 🚀 Incremental Sync Optimization
```elixir
def create_incremental_archive(changes) do
  # Optimize incremental archive for maximum efficiency
  archive_config = %{
    mode: :incremental,
    changes: changes,
    compression: :high,
    include_context: determine_context_needs(changes)
  }

  ChatGPTArchiveSpecialist.create_optimized_archive(archive_config)
end
```

## Upload & Synchronization Features

### 📤 Upload Management
- **Progress Tracking**: Real-time upload progress with percentage and ETA
- **Resume Capability**: Ability to resume interrupted uploads
- **Verification**: Upload integrity verification and validation
- **Retry Logic**: Intelligent retry with exponential backoff

### 🔄 Conflict Resolution
- **Detection**: Automatic detection of synchronization conflicts
- **Analysis**: Intelligent analysis of conflict causes and implications
- **Resolution**: Multiple resolution strategies (merge, override, manual)
- **Validation**: Post-resolution validation and verification

### 📊 Synchronization Analytics
- **Performance Metrics**: Upload speeds, compression ratios, time analysis
- **Success Rates**: Synchronization success rates and failure analysis
- **Usage Patterns**: Analysis of synchronization patterns and optimization opportunities
- **Cost Tracking**: Monitoring of bandwidth usage and ChatGPT API costs

## Quality Assurance

### ✅ Pre-Sync Validation
- **Content Integrity**: Verify platform state consistency before sync
- **Size Validation**: Ensure archive size within ChatGPT project limits
- **Permissions**: Validate access permissions for target project
- **Network**: Verify network connectivity and API availability

### 🔍 During-Sync Monitoring
- **Progress Tracking**: Real-time monitoring of sync progress
- **Error Detection**: Immediate detection and handling of sync issues
- **Performance Monitoring**: Track sync performance and optimize
- **Quality Validation**: Ensure sync maintains data quality and consistency

### 📊 Post-Sync Verification
- **Completion Validation**: Verify successful sync completion
- **Content Verification**: Validate synchronized content integrity
- **Performance Analysis**: Analyze sync performance and identify improvements
- **State Recording**: Record sync state for future incremental operations

## Integration Points

### 🤖 Agent Coordination
- **Integration Commander**: Primary orchestration agent
- **Archive Specialist**: Archive creation and optimization
- **Project Manager**: ChatGPT project lifecycle management
- **Quality Assurance**: Sync validation and verification

### 📊 Platform Integration
- **Version Control**: Git integration for change detection
- **File System**: Efficient file monitoring and change detection
- **Network Services**: Optimized upload and download capabilities
- **Analytics**: Integration with platform analytics and monitoring

### 🔄 Workflow Integration
- **Development Workflow**: Automatic sync on major development milestones
- **CI/CD Integration**: Integration with continuous integration pipelines
- **Consultation Workflow**: Automatic sync before major consultations
- **Emergency Response**: Rapid sync capabilities for emergency consultations

## Error Handling & Recovery

### 🚨 Error Categories
- **Network Errors**: Connection timeouts, bandwidth issues, API failures
- **Permission Errors**: Authentication failures, access control issues
- **Content Errors**: Archive corruption, size limit violations
- **Conflict Errors**: Synchronization conflicts, version mismatches

### 🔄 Recovery Strategies
- **Automatic Retry**: Intelligent retry with exponential backoff
- **Partial Recovery**: Resume from last successful checkpoint
- **Fallback Modes**: Alternative sync strategies when primary fails
- **Manual Intervention**: Clear error reporting with manual resolution options

### 📋 Error Reporting
- **Detailed Diagnostics**: Comprehensive error analysis and reporting
- **Recovery Guidance**: Clear instructions for error resolution
- **Support Information**: Contact information and support escalation paths
- **Historical Analysis**: Error pattern analysis for continuous improvement

## GitLab CI/CD Integration (NEW - 2026-01-21)

### Automatic Sync on Merge to Main

The sync runs automatically on every merge to main branch via `.gitlab-ci/chatgpt-sync.yml`:

```yaml
chatgpt:sync:main:
  stage: audit
  script:
    - ./scripts/pack-sources.sh --manifest
    - ./scripts/chatgpt-project-sync.sh --method all --notify
  rules:
    - if: '$CI_COMMIT_BRANCH == $CI_DEFAULT_BRANCH'
```

### Required CI/CD Variables

Set in GitLab CI/CD Settings > Variables:

| Variable | Required | Description |
|----------|----------|-------------|
| `OPENAI_API_KEY` | Yes | OpenAI API key |
| `PRISMATIC_ASSISTANT_ID` | No | Existing assistant to update |
| `SLACK_WEBHOOK_URL` | No | Slack notifications |
| `AWS_S3_BUCKET` | No | S3 bucket for backup |

### Sync Methods (Priority Order)

1. **OpenAI Assistants API** - Creates/updates Assistant with project files
2. **S3 Backup** - Stores archive for manual retrieval

### Mix Task

```bash
mix chatgpt.sync              # Auto-detect method
mix chatgpt.sync --method all # Try all methods
mix chatgpt.sync --notify     # With notifications
```

### Shell Script

```bash
./scripts/chatgpt-project-sync.sh --method all --notify
```

## ARCHER SUPREME AUTHORIZATION

**Synchronization Authority**: STRATEGIC SUPREME
**Project Management License**: UNLIMITED
**API Integration Authority**: MAXIMUM
**Reliability Guarantee**: ARCHER LEVEL EXCELLENCE

This command operates with supreme strategic authority for ChatGPT project synchronization, ensuring seamless, reliable, and efficient integration between Prismatic Platform and ChatGPT consultation workflows.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
