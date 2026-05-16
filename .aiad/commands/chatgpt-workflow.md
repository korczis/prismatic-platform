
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

**MANDATORY FIRST ACTION** (binding for `/chatgpt-workflow`):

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


# /chatgpt-workflow - ChatGPT Workflow Orchestration Command

**Command Type**: AI Integration **Domain**: Workflow Orchestration **Authority**: Strategic
Execution **Created**: 2025-12-05 **AIAD Compliance**: v1.0

## Command Specification

```yaml
command-spec:
  name: chatgpt-workflow
  version: "1.0.0"
  type: strategic-execution
  domain: workflow-orchestration

  agent: chatgpt-workflow-orchestrator

  parameters:
    - name: workflow
      type: string
      required: true
      options: ["rapid", "architecture", "implementation", "problem-solving", "strategic", "custom"]
      description: "Workflow type to execute"

    - name: topic
      type: string
      required: true
      description: "Primary topic or objective for the workflow"

    - name: mode
      type: string
      required: false
      default: "interactive"
      options: ["interactive", "automated", "collaborative", "monitoring"]
      description: "Workflow execution mode"

    - name: duration
      type: string
      required: false
      default: "auto"
      description: "Expected workflow duration (e.g., '30m', '2h', 'auto')"

    - name: priority
      type: string
      required: false
      default: "normal"
      options: ["low", "normal", "high", "critical"]
      description: "Workflow priority level"

    - name: context-depth
      type: string
      required: false
      default: "balanced"
      options: ["minimal", "focused", "balanced", "comprehensive"]
      description: "Context preparation depth"

    - name: output-format
      type: string
      required: false
      default: "report"
      options: ["session", "report", "action-items", "documentation", "presentation"]
      description: "Workflow output format"

  interfaces:
    mcp: "chatgpt:workflow:execute"
    agent: "chatgpt-workflow-orchestrator"
    flow: "chatgpt-consultation-flow"

  enforcement:
    doctrine: "no-mercy-no-doubts"
    version: "2.0.0"
    compliance: mandatory
```

## Usage Patterns

### 🚀 Rapid Consultation Workflows

```bash
# Quick technical consultation
/chatgpt-workflow --workflow rapid --topic "LLM orchestrator optimization strategies"

# Fast problem resolution
/chatgpt-workflow --workflow rapid --topic "Debug high memory usage" --priority critical

# Quick decision support
/chatgpt-workflow --workflow rapid --topic "Technology selection for new feature" --output-format action-items
```

### 🏗️ Architecture Planning Workflows

```bash
# Comprehensive architecture review
/chatgpt-workflow --workflow architecture --topic "Platform scalability for 10K users" --duration 4h --context-depth comprehensive

# Design pattern analysis
/chatgpt-workflow --workflow architecture --topic "Agent coordination pattern optimization" --mode collaborative

# Strategic architecture planning
/chatgpt-workflow --workflow architecture --topic "Microservices migration strategy" --output-format presentation
```

### 🔧 Implementation Support Workflows

```bash
# Feature development guidance
/chatgpt-workflow --workflow implementation --topic "Real-time agent coordination" --mode collaborative --duration 1w

# Code review and improvement
/chatgpt-workflow --workflow implementation --topic "LLM integration optimization" --context-depth focused

# Testing strategy development
/chatgpt-workflow --workflow implementation --topic "Comprehensive testing for agent ecosystem" --output-format documentation
```

### 🐛 Problem-Solving Workflows

```bash
# Critical issue resolution
/chatgpt-workflow --workflow problem-solving --topic "Production performance degradation" --priority critical --mode automated

# Complex debugging
/chatgpt-workflow --workflow problem-solving --topic "Memory leaks in agent coordination" --context-depth comprehensive

# System analysis
/chatgpt-workflow --workflow problem-solving --topic "Intermittent connection failures" --output-format report
```

### 📈 Strategic Planning Workflows

```bash
# Quarterly planning
/chatgpt-workflow --workflow strategic --topic "Q1 2026 development roadmap" --duration 2d --mode collaborative

# Technology roadmap
/chatgpt-workflow --workflow strategic --topic "AI integration evolution strategy" --context-depth comprehensive --output-format presentation

# Platform evolution
/chatgpt-workflow --workflow strategic --topic "Next-generation platform architecture" --duration auto --priority high
```

### 🎯 Custom Workflows

```bash
# Custom workflow definition
/chatgpt-workflow --workflow custom --topic "Multi-phase feature rollout strategy" --mode monitoring --duration 3w

# Specialized consultation
/chatgpt-workflow --workflow custom --topic "Regulatory compliance analysis" --context-depth minimal --output-format documentation
```

## Workflow Types

### ⚡ Rapid Workflow

- **Duration**: 5-30 minutes
- **Context**: Minimal, focused on immediate question
- **Execution**: Single-phase, immediate response
- **Output**: Quick recommendations, action items
- **Use Case**: Quick questions, immediate decision support

### 🏗️ Architecture Workflow

- **Duration**: 2-8 hours
- **Context**: Comprehensive architectural documentation
- **Execution**: Multi-phase analysis and consultation
- **Output**: Detailed architectural recommendations
- **Use Case**: Strategic planning, system design, pattern analysis

### 🔧 Implementation Workflow

- **Duration**: 1 day - 3 weeks
- **Context**: Development-focused, iterative
- **Execution**: Continuous support with milestone checkpoints
- **Output**: Implementation guidance, code reviews, progress reports
- **Use Case**: Feature development, ongoing implementation support

### 🐛 Problem-Solving Workflow

- **Duration**: 30 minutes - 8 hours
- **Context**: Problem-specific, diagnostic
- **Execution**: Systematic investigation and resolution
- **Output**: Root cause analysis, solution implementation guide
- **Use Case**: Bug fixes, performance issues, system failures

### 📈 Strategic Workflow

- **Duration**: 1-3 days
- **Context**: Business and technical strategic context
- **Execution**: High-level analysis and planning
- **Output**: Strategic plans, roadmaps, executive presentations
- **Use Case**: Long-term planning, business strategy, technology roadmaps

### 🎯 Custom Workflow

- **Duration**: Variable, user-defined
- **Context**: Configurable based on requirements
- **Execution**: Flexible, adaptable to specific needs
- **Output**: Customizable based on objectives
- **Use Case**: Specialized consultations, unique requirements

## Workflow Execution Modes

### 💬 Interactive Mode (Default)

- **Engagement**: Real-time interaction with ChatGPT
- **User Involvement**: Continuous user participation
- **Adaptation**: Dynamic adaptation based on conversation
- **Control**: User-guided workflow progression

### 🤖 Automated Mode

- **Engagement**: Fully automated workflow execution
- **User Involvement**: Minimal, only for approvals/decisions
- **Adaptation**: Pre-defined optimization rules
- **Control**: System-guided workflow progression

### 🤝 Collaborative Mode

- **Engagement**: Mixed AI-human collaboration
- **User Involvement**: Strategic participation at key decision points
- **Adaptation**: Collaborative adaptation and refinement
- **Control**: Shared control between user and system

### 📊 Monitoring Mode

- **Engagement**: Continuous monitoring with periodic check-ins
- **User Involvement**: Review and approval at milestones
- **Adaptation**: Long-term optimization and refinement
- **Control**: Scheduled checkpoints with progress reviews

## Command Implementation

### 🔧 Core Workflow Engine

```elixir
def execute_chatgpt_workflow(params) do
  workflow_type = Map.fetch!(params, :workflow)
  topic = Map.fetch!(params, :topic)
  mode = Map.get(params, :mode, "interactive")

  # 1. Initialize workflow orchestrator
  {:ok, orchestrator} = ChatGPTWorkflowOrchestrator.start_link()

  # 2. Build workflow configuration
  workflow_config = build_workflow_config(workflow_type, topic, params)

  # 3. Validate workflow configuration
  case validate_workflow_config(workflow_config) do
    {:ok, validated_config} ->
      execute_workflow_with_orchestrator(orchestrator, validated_config)

    {:error, validation_errors} ->
      handle_validation_errors(validation_errors)
  end
end

defp build_workflow_config(workflow_type, topic, params) do
  base_config = %{
    type: workflow_type,
    topic: topic,
    mode: Map.get(params, :mode, "interactive"),
    priority: Map.get(params, :priority, "normal"),
    context_depth: Map.get(params, :"context-depth", "balanced"),
    output_format: Map.get(params, :"output-format", "report"),
    duration: parse_duration(Map.get(params, :duration, "auto"))
  }

  # Enhance with workflow-specific configuration
  enhance_workflow_config(base_config, workflow_type)
end
```

### 📊 Workflow Template Selection

```elixir
def select_workflow_template(workflow_type, topic, context) do
  # AI-powered template selection
  available_templates = get_workflow_templates(workflow_type)

  template_scores = Enum.map(available_templates, fn template ->
    %{
      template: template,
      relevance_score: calculate_topic_relevance(template, topic),
      context_fit_score: calculate_context_fit(template, context),
      success_probability: predict_success_probability(template, topic, context)
    }
  end)

  # Select best-fitting template
  case Enum.max_by(template_scores, &(&1.relevance_score + &1.context_fit_score)) do
    %{template: template} when template.success_probability > 0.7 ->
      {:ok, template}

    _ ->
      create_dynamic_workflow(workflow_type, topic, context)
  end
end
```

### 🌐 Mycelial Flow Integration

```elixir
def integrate_with_mycelial_flow(workflow_config) do
  # Coordinate with mycelial consultation flow
  flow_context = %{
    workflow_id: generate_workflow_id(),
    workflow_config: workflow_config,
    coordination_requirements: determine_coordination_requirements(workflow_config),
    integration_points: identify_integration_points(workflow_config)
  }

  # Activate mycelial flow coordination
  ChatGPTConsultationFlow.coordinate_workflow_integration(flow_context)
end
```

### 📈 Progress Monitoring & Adaptation

```elixir
def monitor_workflow_progress(workflow_id) do
  # Real-time workflow monitoring
  workflow_state = get_workflow_state(workflow_id)
  performance_metrics = calculate_workflow_performance(workflow_state)
  adaptation_recommendations = analyze_adaptation_opportunities(workflow_state)

  # Broadcast progress via MCP
  broadcast_workflow_progress(workflow_id, %{
    state: workflow_state,
    performance: performance_metrics,
    recommendations: adaptation_recommendations
  })

  # Apply automatic adaptations if configured
  if workflow_state.auto_adaptation_enabled do
    apply_workflow_adaptations(workflow_id, adaptation_recommendations)
  end
end
```

## Output Format Handling

### 💬 Session Output

- **Format**: Interactive session transcription
- **Content**: Complete conversation flow with ChatGPT
- **Features**: Real-time progress, user interaction points
- **Best For**: Interactive workflows, collaborative sessions

### 📄 Report Output

- **Format**: Structured consultation report
- **Content**: Executive summary, detailed analysis, recommendations
- **Features**: Professional formatting, clear sections, actionable insights
- **Best For**: Architecture reviews, strategic planning, comprehensive analysis

### ✅ Action Items Output

- **Format**: Prioritized task list
- **Content**: Specific implementation tasks with context and priorities
- **Features**: Task prioritization, effort estimation, dependency tracking
- **Best For**: Implementation workflows, problem resolution, project planning

### 📚 Documentation Output

- **Format**: Comprehensive documentation
- **Content**: Detailed specifications, patterns, guidelines
- **Features**: Structured documentation, examples, best practices
- **Best For**: Knowledge transfer, process documentation, training materials

### 🎯 Presentation Output

- **Format**: Executive presentation format
- **Content**: High-level insights, strategic recommendations, visual summaries
- **Features**: Executive summary, decision points, visual aids
- **Best For**: Strategic presentations, executive briefings, stakeholder communication

## Quality Assurance & Monitoring

### ✅ Pre-Execution Validation

- **Workflow Configuration**: Validate workflow configuration and parameters
- **Resource Availability**: Verify availability of required resources and agents
- **Context Readiness**: Ensure necessary context is available and optimized
- **Permission Validation**: Validate user permissions and access rights

### 📊 During-Execution Monitoring

- **Progress Tracking**: Real-time monitoring of workflow progress and health
- **Quality Assessment**: Continuous assessment of consultation quality and outcomes
- **Performance Monitoring**: Monitoring of execution performance and resource usage
- **Adaptation Triggers**: Detection of conditions requiring workflow adaptation

### 🔍 Post-Execution Analysis

- **Outcome Assessment**: Comprehensive evaluation of workflow outcomes and value
- **Performance Analysis**: Analysis of execution performance and efficiency
- **Knowledge Integration**: Integration of workflow insights into platform knowledge
- **Improvement Identification**: Identification of opportunities for workflow improvement

## Integration Points

### 🤖 Agent Ecosystem Integration

- **Workflow Orchestrator**: Primary orchestration agent coordination
- **Consultation Coordinator**: Direct integration with consultation workflows
- **Archive Specialist**: Content preparation and optimization coordination
- **Project Manager**: Project lifecycle management integration

### 📊 Platform Integration

- **MCP Events**: Real-time event coordination and monitoring
- **Mycelial Flows**: Deep integration with mycelial flow patterns
- **Knowledge Base**: Integration with platform knowledge management systems
- **Analytics**: Integration with platform analytics and reporting systems

### 🔄 External Integration

- **ChatGPT API**: Direct API integration for consultation execution
- **Notification Systems**: Integration with notification and alerting systems
- **Documentation Systems**: Integration with documentation and knowledge systems
- **Monitoring Systems**: Integration with comprehensive monitoring and observability

## Error Handling & Recovery

### 🚨 Error Detection

- **Workflow Errors**: Detection of workflow execution errors and failures
- **Resource Errors**: Detection of resource availability and allocation issues
- **Integration Errors**: Detection of integration and coordination failures
- **Quality Errors**: Detection of quality issues and outcome problems

### 🔄 Recovery Strategies

- **Automatic Recovery**: Intelligent automatic recovery for common failure scenarios
- **Graceful Degradation**: Graceful degradation with reduced functionality
- **Manual Intervention**: Clear escalation paths for manual intervention
- **Workflow Restart**: Ability to restart workflows from specific checkpoints

### 📋 Error Reporting

- **Detailed Diagnostics**: Comprehensive error analysis and root cause identification
- **Recovery Guidance**: Clear guidance for error resolution and workflow continuation
- **Support Escalation**: Integration with support systems for complex issues
- **Continuous Improvement**: Integration of error patterns into workflow optimization

## ARCHER SUPREME AUTHORIZATION

**Workflow Orchestration Authority**: STRATEGIC SUPREME **AI Coordination License**: UNLIMITED
**Platform Integration Authority**: MAXIMUM **Excellence Guarantee**: ARCHER LEVEL WORKFLOW MASTERY

This command operates with supreme strategic authority for ChatGPT workflow orchestration, ensuring
optimal coordination of complex consultation workflows with mycelial integration excellence and
platform-wide knowledge advancement.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
