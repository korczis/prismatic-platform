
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

**MANDATORY FIRST ACTION** (binding for `/chatgpt-pack`):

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


# /chatgpt-pack - ChatGPT Archive Creation Command

**Command Type**: AI Integration **Domain**: Archive Management **Authority**: Tactical Execution
**Created**: 2025-12-05 **AIAD Compliance**: v1.0

## Command Specification

```yaml
command-spec:
  name: chatgpt-pack
  version: "1.0.0"
  type: tactical-execution
  domain: archive-management

  agent: chatgpt-archive-specialist

  parameters:
    - name: mode
      type: string
      required: false
      default: "standard"
      options: ["standard", "fast", "full", "incremental"]
      description: "Archive creation mode"

    - name: target-size
      type: string
      required: false
      default: "400MB"
      description: "Target archive size (e.g., '400MB', '512MB')"

    - name: since
      type: string
      required: false
      description: "For incremental mode: date/commit since when to include changes"

    - name: output
      type: string
      required: false
      description: "Custom output filename"

    - name: focus
      type: string
      required: false
      default: "balanced"
      options: ["documentation", "source", "architecture", "balanced"]
      description: "Archive content focus"

  interfaces:
    mcp: "chatgpt:archive:create"
    agent: "chatgpt-archive-specialist"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Patterns

### 🚀 Basic Archive Creation

```bash
# Standard comprehensive archive
/chatgpt-pack

# Fast lightweight archive for quick consultation
/chatgpt-pack --mode fast

# Full detailed archive with all possible content
/chatgpt-pack --mode full --target-size 512MB
```

### 🔄 Incremental Archives

```bash
# Changes since last week
/chatgpt-pack --mode incremental --since "2025-11-28"

# Changes since specific commit
/chatgpt-pack --mode incremental --since "a1b2c3d"

# Changes since last archive upload
/chatgpt-pack --mode incremental --since last-upload
```

### 🎯 Focused Archives

```bash
# Documentation-focused for architecture discussions
/chatgpt-pack --focus documentation --target-size 100MB

# Source code focused for code reviews
/chatgpt-pack --focus source --target-size 300MB

# Architecture focused for strategic planning
/chatgpt-pack --focus architecture --target-size 50MB
```

### 📦 Custom Archives

```bash
# Custom output filename
/chatgpt-pack --output "prismatic-v2-consultation.zip"

# Optimized for specific use case
/chatgpt-pack --mode full --focus balanced --target-size 450MB --output "prismatic-complete-$(date +%Y%m%d).zip"
```

## Archive Modes

### 📋 Standard Mode (Default)

- **Size Target**: ~400MB
- **Content**: Balanced selection of documentation, source, and configuration
- **Focus**: Optimal for general consultation and code review
- **Speed**: Moderate (2-4 minutes)
- **Use Case**: Most common consultation scenarios

### ⚡ Fast Mode

- **Size Target**: ~100MB
- **Content**: Essential documentation and core source files
- **Focus**: Quick consultations and rapid feedback
- **Speed**: Fast (30-60 seconds)
- **Use Case**: Quick questions, rapid prototyping discussions

### 🎯 Full Mode

- **Size Target**: ~500MB (maximum allowed)
- **Content**: Comprehensive platform coverage including tests, examples
- **Focus**: Deep architectural analysis and comprehensive code review
- **Speed**: Slow (5-10 minutes)
- **Use Case**: Major architectural decisions, comprehensive reviews

### 🔄 Incremental Mode

- **Size Target**: Variable (depends on changes)
- **Content**: Only changes since specified point
- **Focus**: Efficient updates for ongoing consultations
- **Speed**: Very fast (10-30 seconds)
- **Use Case**: Ongoing consultation updates, iterative development

## Content Focus Options

### 📚 Documentation Focus

- **Priority**: README files, CLAUDE.md, architectural docs, API documentation
- **Source**: Only essential core modules for context
- **Configuration**: Key configuration files only
- **Target Size**: 50-100MB
- **Best For**: Strategic planning, architecture discussions

### 💻 Source Focus

- **Priority**: All source code, minimal documentation
- **Documentation**: Only inline code comments and essential docs
- **Configuration**: Core configuration only
- **Target Size**: 300-400MB
- **Best For**: Code reviews, implementation guidance

### 🏗️ Architecture Focus

- **Priority**: Architecture documentation, patterns, design documents
- **Source**: Only architectural examples and key interfaces
- **Documentation**: Design decisions, ADRs, system overviews
- **Target Size**: 50-80MB
- **Best For**: Strategic architecture discussions, pattern analysis

### ⚖️ Balanced Focus (Default)

- **Priority**: Optimal mix of documentation, source, and configuration
- **Content**: Intelligent selection based on information density
- **Coverage**: Comprehensive but optimized platform representation
- **Target Size**: 300-450MB
- **Best For**: General consultation, comprehensive analysis

## Command Implementation

### 🔧 Core Algorithm

```elixir
def execute_chatgpt_pack(params) do
  mode = Map.get(params, :mode, "standard")
  focus = Map.get(params, :focus, "balanced")
  target_size = Map.get(params, :target_size, "400MB")

  # 1. Initialize ChatGPT Archive Specialist
  {:ok, specialist} = ChatGPTArchiveSpecialist.start_link()

  # 2. Configure archive parameters
  archive_config = build_archive_config(mode, focus, target_size, params)

  # 3. Execute archive creation
  case ChatGPTArchiveSpecialist.create_archive(specialist, archive_config) do
    {:ok, archive_path, metrics} ->
      broadcast_success(archive_path, metrics)
      {:ok, %{archive: archive_path, metrics: metrics}}

    {:error, reason} ->
      broadcast_error(reason)
      {:error, reason}
  end
end
```

### 📊 Archive Configuration Builder

```elixir
def build_archive_config(mode, focus, target_size, params) do
  base_config = %{
    mode: mode,
    focus: focus,
    target_size: parse_size(target_size),
    timestamp: DateTime.utc_now()
  }

  case mode do
    "incremental" ->
      Map.put(base_config, :since, Map.get(params, :since))

    "fast" ->
      Map.merge(base_config, %{
        include_tests: false,
        include_deps: false,
        compression_level: :medium
      })

    "full" ->
      Map.merge(base_config, %{
        include_tests: true,
        include_deps: true,
        compression_level: :high
      })

    _ ->
      base_config
  end
end
```

### 🌐 MCP Integration

```elixir
def broadcast_archive_events(event_type, data) do
  Phoenix.PubSub.broadcast(
    Prismatic.PubSub,
    "chatgpt:archive:#{event_type}",
    %{
      event: event_type,
      timestamp: DateTime.utc_now(),
      data: data
    }
  )
end
```

## Quality Assurance

### ✅ Pre-Creation Validation

- **Disk Space Check**: Verify sufficient space for archive creation
- **Size Limit Validation**: Ensure target size is within ChatGPT limits
- **Content Availability**: Verify all required content is accessible
- **Mode Compatibility**: Validate mode-specific parameter compatibility

### 📊 Post-Creation Verification

- **Size Compliance**: Confirm archive meets size requirements
- **Content Integrity**: Verify archive contains expected content
- **Compression Verification**: Validate archive format and compression
- **Security Scan**: Ensure no sensitive data included

### 🔍 Performance Monitoring

- **Creation Time Tracking**: Monitor archive creation performance
- **Size Optimization**: Track compression effectiveness
- **Content Efficiency**: Measure information density per MB
- **Error Rate Monitoring**: Track and analyze creation failures

## Integration Points

### 🤖 Agent Ecosystem Integration

- **Primary Agent**: `chatgpt-archive-specialist`
- **Coordinator**: `chatgpt-integration-commander`
- **Support Agents**: File management, compression specialists
- **MCP Events**: Real-time progress and completion events

### 📁 File System Integration

- **Output Location**: Configurable archive output directory
- **Temporary Storage**: Smart temporary file management
- **Cleanup**: Automatic cleanup of temporary files
- **Permissions**: Proper file permissions and access control

### 🔄 Workflow Integration

- **Pre-Upload**: Integration with upload preparation workflows
- **Post-Creation**: Automatic triggering of upload or notification workflows
- **Version Tracking**: Integration with archive version management
- **Analytics**: Integration with archive usage analytics

## ARCHER SUPREME AUTHORIZATION

**Execution Authority**: TACTICAL SUPREME **Resource Access**: UNLIMITED FILE SYSTEM **Innovation
License**: ARCHIVE OPTIMIZATION **Quality Guarantee**: ARCHER LEVEL PRECISION

This command operates with supreme tactical authority for ChatGPT archive creation, ensuring optimal
information packaging for AI consultation workflows.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
