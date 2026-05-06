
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

**MANDATORY FIRST ACTION** (binding for `/chatgpt-consult`):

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


# /chatgpt-consult - ChatGPT Consultation Command

**Command Type**: AI Integration
**Domain**: Consultation Workflows + GitLab Integration
**Authority**: Strategic Execution
**Created**: 2025-12-05
**Updated**: 2025-12-28
**AIAD Compliance**: v1.0
**GitLab Integration**: v1.0

## Command Specification

```yaml
command-spec:
  name: chatgpt-consult
  version: "2.0.0"
  type: strategic-execution
  domain: consultation-workflows

  agent: chatgpt-consultation-coordinator

  parameters:
    - name: question
      type: string
      required: true
      description: "Primary consultation question or topic"

    - name: type
      type: string
      required: false
      default: "general"
      options: ["architecture", "code-review", "problem-solving", "planning", "general"]
      description: "Type of consultation"

    - name: context
      type: string
      required: false
      default: "auto"
      options: ["auto", "minimal", "focused", "comprehensive"]
      description: "Context detail level"

    - name: mode
      type: string
      required: false
      default: "interactive"
      options: ["interactive", "rapid", "deep", "collaborative"]
      description: "Consultation mode"

    - name: files
      type: array
      required: false
      description: "Specific files to include in context"

    - name: output
      type: string
      required: false
      default: "session"
      options: ["session", "summary", "action-items", "full-report", "gitlab-issues"]
      description: "Output format"

    # GitLab Integration Parameters
    - name: gitlab-sync
      type: boolean
      required: false
      default: true
      description: "Sync consultation outcomes to GitLab issues"

    - name: gitlab-milestone
      type: string
      required: false
      description: "GitLab milestone to assign created issues"

    - name: gitlab-labels
      type: array
      required: false
      default: ["ai-generated", "chatgpt-consultation"]
      description: "Additional labels for GitLab issues"

    - name: gitlab-assignee
      type: string
      required: false
      description: "Username to assign GitLab issues to"

    - name: auto-create-issues
      type: boolean
      required: false
      default: true
      description: "Automatically create GitLab issues from action items"

    - name: session-tracking
      type: boolean
      required: false
      default: true
      description: "Create session tracker issue in GitLab"

  interfaces:
    mcp: "chatgpt:consultation:start"
    agent: "chatgpt-consultation-coordinator"
    gitlab: "Prismatic.Issues.ChatGPTGitLabBridge"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Patterns

### 🚀 Quick Consultation
```bash
# Rapid technical question
/chatgpt-consult "Jak optimalizovat LLM orchestrator pro lepší throughput?"

# Quick code review
/chatgpt-consult "Review this agent implementation" --files lib/prismatic/agents/registry.ex --type code-review --mode rapid
```

### 🏗️ Architecture Discussions
```bash
# Strategic architecture consultation
/chatgpt-consult "Návrh škálovatelné architektury pro 10K concurrent users" --type architecture --context comprehensive --mode deep

# Pattern analysis
/chatgpt-consult "Analyze current agent coordination patterns and suggest improvements" --type architecture --context focused
```

### 🔍 Problem-Solving Sessions
```bash
# Complex debugging
/chatgpt-consult "High memory usage in LLM memory manager" --type problem-solving --context comprehensive --mode collaborative

# Performance investigation
/chatgpt-consult "Investigate slow database queries in OSINT module" --type problem-solving --files "apps/prismatic/lib/prismatic/osint/**/*.ex"
```

### 📋 Planning & Strategy
```bash
# Feature planning
/chatgpt-consult "Plan implementation of real-time agent coordination" --type planning --mode collaborative

# Roadmap consultation
/chatgpt-consult "Priority analysis for Q1 2026 development roadmap" --type planning --context comprehensive
```

### 📊 Comprehensive Analysis
```bash
# Full platform analysis
/chatgpt-consult "Comprehensive platform architecture review and optimization recommendations" --type architecture --context comprehensive --mode deep --output full-report
```

### 🔗 GitLab Integration Patterns

```bash
# Consultation with automatic GitLab issue creation
/chatgpt-consult "Plan Q1 2026 feature implementation" --type planning --gitlab-sync --auto-create-issues

# Assign issues to specific milestone
/chatgpt-consult "Review storage layer performance" --type code-review --gitlab-milestone "v2.0.0"

# Custom labels and assignee
/chatgpt-consult "Security audit recommendations" --type architecture --gitlab-labels "security,audit" --gitlab-assignee "korczis"

# Output directly as GitLab issues
/chatgpt-consult "Break down OSINT integration tasks" --type planning --output gitlab-issues

# Session tracking without auto-issue creation
/chatgpt-consult "Brainstorm ideas for new features" --type general --session-tracking --auto-create-issues=false

# Full GitLab workflow
/chatgpt-consult "Comprehensive performance optimization plan" \
  --type architecture \
  --context comprehensive \
  --mode collaborative \
  --gitlab-sync \
  --gitlab-milestone "performance-q1" \
  --gitlab-labels "performance,optimization,priority::high" \
  --output gitlab-issues
```

### 🔄 Bi-directional Sync Patterns

```bash
# Sync consultation to existing milestone
/chatgpt-consult "Detailed implementation steps for issue #42" --gitlab-milestone "sprint-15"

# Update existing issue with AI insights
/chatgpt-consult "Additional recommendations for #123" --type problem-solving --update-issue 123

# Link consultation session to epic
/chatgpt-consult "Epic breakdown: Real-time Analytics" --type planning --gitlab-epic 5
```

## Consultation Types

### 🏗️ Architecture Consultation
- **Focus**: System design, patterns, scalability, technical architecture
- **Context**: Comprehensive platform architecture documentation
- **Approach**: Strategic analysis with long-term perspective
- **Output**: Architecture decisions, design recommendations, pattern analysis

### 🔍 Code Review Consultation
- **Focus**: Code quality, best practices, security, performance
- **Context**: Specific source files with surrounding context
- **Approach**: Detailed code analysis with improvement suggestions
- **Output**: Code review findings, refactoring recommendations, quality improvements

### 🐛 Problem-Solving Consultation
- **Focus**: Debugging, troubleshooting, root cause analysis
- **Context**: Error logs, performance data, system state
- **Approach**: Systematic problem diagnosis and solution development
- **Output**: Problem analysis, solution strategies, implementation plans

### 📋 Planning Consultation
- **Focus**: Feature planning, roadmap development, strategy formulation
- **Context**: Business requirements, technical constraints, platform capabilities
- **Approach**: Strategic planning with feasibility analysis
- **Output**: Implementation plans, timeline estimates, resource requirements

### 🎯 General Consultation
- **Focus**: Flexible consultation on various technical topics
- **Context**: Adaptive context based on question content
- **Approach**: General technical guidance and advice
- **Output**: Technical recommendations, best practice guidance, learning resources

## Consultation Modes

### ⚡ Rapid Mode
- **Duration**: 5-15 minutes
- **Context**: Minimal, focused on immediate question
- **Interaction**: Quick Q&A format
- **Output**: Immediate actionable answers
- **Best For**: Quick technical questions, clarifications

### 🎯 Interactive Mode (Default)
- **Duration**: 15-45 minutes
- **Context**: Balanced context selection
- **Interaction**: Conversational, follow-up questions supported
- **Output**: Detailed answers with context and reasoning
- **Best For**: Most consultation scenarios

### 🔬 Deep Mode
- **Duration**: 1-3 hours
- **Context**: Comprehensive, includes historical context
- **Interaction**: Extended analysis sessions
- **Output**: Thorough analysis with multiple alternatives
- **Best For**: Complex architectural decisions, major planning

### 🤝 Collaborative Mode
- **Duration**: Variable, multi-session capable
- **Context**: Evolving context across sessions
- **Interaction**: Ongoing collaboration across multiple interactions
- **Output**: Documented decision processes, collaborative outcomes
- **Best For**: Complex problems requiring iterative refinement

## Context Management

### 🤖 Auto Context Selection
- **AI-Powered**: Intelligent analysis of question to determine relevant context
- **Dynamic**: Context adapts based on conversation evolution
- **Efficient**: Optimized for ChatGPT token limits
- **Comprehensive**: Includes all necessary information without redundancy

### 📊 Context Levels

#### 🔹 Minimal Context
- **Size**: <10MB
- **Content**: Essential documentation only
- **Speed**: Very fast
- **Use Case**: Quick questions, general guidance

#### 🎯 Focused Context
- **Size**: 50-100MB
- **Content**: Targeted documentation and related source code
- **Speed**: Fast
- **Use Case**: Specific technical discussions

#### 📚 Comprehensive Context
- **Size**: 200-400MB
- **Content**: Full platform context with dependencies
- **Speed**: Moderate
- **Use Case**: Complex architectural discussions, major decisions

## Command Implementation

### 🔧 Core Execution Flow
```elixir
def execute_chatgpt_consult(params) do
  question = Map.fetch!(params, :question)
  consultation_type = Map.get(params, :type, "general")
  context_level = Map.get(params, :context, "auto")
  mode = Map.get(params, :mode, "interactive")

  # 1. Initialize consultation session
  {:ok, session} = ChatGPTConsultationCoordinator.start_session(%{
    question: question,
    type: consultation_type,
    context_level: context_level,
    mode: mode
  })

  # 2. Prepare context
  context = prepare_consultation_context(question, consultation_type, context_level, params)

  # 3. Execute consultation
  case ChatGPTConsultationCoordinator.conduct_consultation(session, context) do
    {:ok, result} ->
      format_consultation_output(result, Map.get(params, :output, "session"))

    {:error, reason} ->
      handle_consultation_error(reason)
  end
end
```

### 📋 Context Preparation
```elixir
def prepare_consultation_context(question, type, level, params) do
  base_context = %{
    platform_overview: load_platform_overview(),
    recent_changes: load_recent_changes(),
    current_state: get_platform_state()
  }

  type_specific_context = case type do
    "architecture" -> add_architecture_context(base_context)
    "code-review" -> add_code_context(base_context, Map.get(params, :files))
    "problem-solving" -> add_debugging_context(base_context)
    "planning" -> add_planning_context(base_context)
    _ -> base_context
  end

  optimize_context_for_level(type_specific_context, level)
end
```

### 🌐 MCP Integration
```elixir
def broadcast_consultation_events(session_id, event_type, data) do
  Phoenix.PubSub.broadcast(
    Prismatic.PubSub,
    "chatgpt:consultation:#{event_type}",
    %{
      session_id: session_id,
      event: event_type,
      timestamp: DateTime.utc_now(),
      data: data
    }
  )
end
```

## Output Formats

### 💬 Session Output (Default)
- **Format**: Interactive session with real-time responses
- **Content**: Live Q&A with ChatGPT
- **Features**: Follow-up questions, clarifications, iterative refinement
- **Best For**: Most consultation scenarios

### 📄 Summary Output
- **Format**: Concise consultation summary document
- **Content**: Key points, recommendations, action items
- **Features**: Structured summary with clear sections
- **Best For**: Quick reference, meeting notes

### ✅ Action Items Output
- **Format**: Structured task list with priorities
- **Content**: Specific implementation tasks with context
- **Features**: Priority levels, effort estimates, dependency tracking
- **Best For**: Development planning, implementation guidance

### 📊 Full Report Output
- **Format**: Comprehensive consultation report
- **Content**: Complete analysis, multiple alternatives, detailed reasoning
- **Features**: Executive summary, detailed analysis, implementation roadmap
- **Best For**: Strategic decisions, comprehensive documentation

## Quality Assurance

### ✅ Pre-Consultation Validation
- **Question Clarity**: Ensure question is well-formulated and answerable
- **Context Relevance**: Validate context selection for question type
- **Resource Availability**: Confirm ChatGPT API availability and quota
- **Security Check**: Verify no sensitive data in consultation context

### 📊 During-Consultation Monitoring
- **Response Quality**: Real-time assessment of ChatGPT response quality
- **Context Utilization**: Monitor effective use of provided context
- **Session Progress**: Track consultation progress toward objectives
- **Error Detection**: Immediate detection and handling of issues

### 🔍 Post-Consultation Analysis
- **Outcome Assessment**: Evaluate consultation effectiveness and value
- **Knowledge Extraction**: Capture key insights for future reference
- **Implementation Tracking**: Monitor implementation of consultation outcomes
- **Continuous Improvement**: Refine consultation approaches based on results

## Integration Points

### 🤖 Agent Ecosystem
- **Primary Coordinator**: `chatgpt-consultation-coordinator`
- **Archive Specialist**: Context preparation and optimization
- **Knowledge Agents**: Domain-specific expertise integration
- **Implementation Agents**: Action item execution coordination

### 📊 Platform Integration
- **Knowledge Base**: Integration with platform documentation systems
- **Version Control**: Context synchronized with current platform state
- **Analytics**: Consultation effectiveness tracking and optimization
- **Workflow Integration**: Automatic integration with development workflows

### 🔄 Workflow Orchestration
- **Pre-Consultation**: Automatic context preparation and optimization
- **During-Consultation**: Real-time coordination and monitoring
- **Post-Consultation**: Outcome processing and action item creation
- **Follow-up**: Automatic scheduling of follow-up consultations

## GitLab Integration

### 🔗 ChatGPT → GitLab Bridge

The command integrates with GitLab via `Prismatic.Issues.ChatGPTGitLabBridge`:

```elixir
# Process consultation and create GitLab issues
def process_with_gitlab(consultation_result, opts) do
  alias Prismatic.Issues.ChatGPTGitLabBridge

  ChatGPTGitLabBridge.process_consultation(consultation_result, [
    auto_create: Keyword.get(opts, :auto_create_issues, true),
    session_tracking: Keyword.get(opts, :session_tracking, true),
    labels: Keyword.get(opts, :gitlab_labels, ["ai-generated"]),
    milestone: Keyword.get(opts, :gitlab_milestone),
    assignee: Keyword.get(opts, :gitlab_assignee)
  ])
end
```

### 📋 GitLab Output Format

When `--output gitlab-issues` is specified:

| Field | Description |
|-------|-------------|
| `session_issue` | Parent issue tracking the consultation session |
| `action_items` | List of extracted action items with priorities |
| `issues_created` | Array of created GitLab issue IDs |
| `issue_links` | Web URLs to created issues |

### 🔄 Automatic Action Item Extraction

The bridge automatically extracts action items from consultation responses using:

- **Pattern Matching**: TODO, FIXME, ACTION, TASK markers
- **Checklist Items**: Markdown checkbox patterns `[ ]`
- **Imperative Statements**: "should", "must", "need to", "implement"
- **Bullet Points**: Markdown list items

### 📊 Priority Detection

Action items are automatically classified:

| Priority | Keywords |
|----------|----------|
| P0 (Critical) | critical, urgent, blocker, immediately |
| P1 (High) | high priority, important, major |
| P2 (Medium) | medium, moderate, recommended |
| P3 (Low) | low priority, nice to have, minor |

### 🏷️ Type Classification

Issues are labeled by type:

| Type | Keywords |
|------|----------|
| Bug | fix, bug, error, broken |
| Feature | implement, add, new feature, create |
| Enhancement | improve, optimize, enhance, refactor |
| Documentation | document, docs, readme, guide |
| Testing | test, spec, coverage, validation |

### 🔧 Configuration

```elixir
# config/config.exs
config :prismatic, Prismatic.Issues.ChatGPTGitLabBridge,
  auto_create_issues: true,
  default_labels: ["ai-generated", "chatgpt-consultation"],
  session_tracking: true

config :prismatic, Prismatic.Issues.Adapters.GitLab,
  token: System.get_env("GITLAB_TOKEN"),
  project_id: "korczis/prismatic-platform"
```

## ARCHER SUPREME AUTHORIZATION

**Consultation Authority**: STRATEGIC SUPREME
**AI Coordination License**: UNLIMITED
**Innovation Authority**: ENABLED
**GitLab Integration**: COMPLETE
**Outcome Guarantee**: ARCHER LEVEL EXCELLENCE

This command operates with supreme strategic authority for ChatGPT consultation workflows, ensuring maximum value extraction from AI interactions while maintaining platform security and knowledge integration excellence.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
