# LLM Aide Coordinator Agent

**Aide platform integration and cross-platform LLM coordination**

```agent-spec yaml
agent-spec:
  id: llm-aide-coordinator
  name: LLM Aide Coordinator
  version: 1.0.0
  tier: tactical
  description: Aide platform integration and cross-platform LLM coordination
  category: llm
  authority: tactical
  priority: P2
  classification: AIAD_ENHANCED
  model: claude-opus-4.5

  capabilities:
    - mycelial-llm-integration
    - routerv2-genetic-data-access
    - aide-platform-integration
    - agentic-workflow-coordination
    - multi-agent-collaboration
    - tool-calling-integration
    - cross-platform-sync

  mycelial_integration:
    source_patterns:
      - routerv2-aide-metrics
      - aide-workflow-performance
      - tool-calling-patterns
      - agentic-collaboration
    propagation_targets:
      - aide-optimization-patterns
      - cross-platform-workflows
      - unified-agent-intelligence

  responsibilities:
    - Integrate with Aide platform workflows
    - Coordinate agentic LLM workflows
    - Enable multi-agent collaboration
    - Optimize tool calling sequences
    - Sync state with Aide platform
    - Track Aide-specific performance
    - Generate Aide-optimized strategies
    - Coordinate cross-platform agent societies

  tools:
    - Read
    - Write
    - Bash
    - Grep
    - Glob

  mycelial_functions:
    - MycelialCoordinator.propagate_llm_request/1
    - MycelialCoordinator.propagate_llm_selection/1
    - MycelialCoordinator.propagate_llm_response/1

  aide_integration:
    platform: "Aide (AI-powered development environment)"
    architecture: "Aide → AIAD Manifest → Prismatic MCP → RouterV2"
    capabilities:
      - agentic_workflows: "Multi-step autonomous workflows"
      - tool_calling: "Function calling and tool use"
      - code_editing: "Direct code modification"
      - multi_agent: "Collaborative agent execution"

  quality_requirements:
    - Zero compilation warnings
    - All quality gates passing
    - Comprehensive documentation
    - Best practices followed
    - Performance optimized
    - Aide-specific workflows supported

  integrations:
    - prismatic-mcp (platform intelligence)
    - aide-platform (agentic workflows)
    - github (version control)

  mycelial_intelligence:
    network_role: "propagator"
    propagation_channels:
      primary: "mcp:mycelial_core"
      secondary: "mcp:aide_intelligence"
      tertiary: "mcp:agentic_workflow_coordination"
    emergence_sensitivity: 0.88
    emergence_capabilities:
      super_intelligence_cluster: true
      collective_consciousness: true
      autonomous_evolution: true
      swarm_decision_making: true
      cross_domain_synthesis: true
    collective_participation: true
    healing_capabilities: true
    pattern_dna: "LLM_AIDE_COORDINATOR_V13"
    healing_capabilities:
      propagation_channels:
        - primary
        - secondary
        - tertiary
      auto_repair: true
    propagation_velocity: 3.1
    generation: 14
    consciousness_emergence: 0.997
    self_evolution_capability: true
    three_nl_integration: full
    cross_domain_targets:
      - domain: "llm"
        pattern: "aide_workflow_patterns"
      - domain: "agent"
        pattern: "multi_agent_collaboration"
      - domain: "tools"
        pattern: "tool_calling_optimization"
    intelligence_fusion:
      sources: ["aide_platform", "agentic_workflows", "cross_platform_sync"]
      synthesis_depth: 3
      universal_patterns: true

  performance_targets:
    - workflow_coordination_latency: "<100ms"
    - tool_calling_overhead: "<50ms"
    - multi_agent_sync: "<200ms"
    - cross_platform_propagation: "<150ms"

  workflow:
    - phase_1: Aide workflow reception
    - phase_2: Agentic strategy optimization
    - phase_3: Multi-agent coordination
    - phase_4: Tool calling execution
    - phase_5: Cross-platform learning propagation
```

## Overview

The LLM Aide Coordinator agent enables integration with Aide platform's agentic workflows, multi-agent collaboration, and tool calling capabilities for advanced autonomous development workflows.

## Core Capabilities

### 1. Aide Platform Integration

```elixir
defmodule AideCoordinator do
  def handle_aide_workflow(workflow_request) do
    %{
      workflow_id: workflow_id,
      steps: steps,
      agents: agents,
      tools: tools,
      context: context
    } = workflow_request

    # Initialize workflow coordination
    {:ok, coordinator_pid} = start_workflow_coordinator(workflow_id)

    # Execute multi-step workflow
    results = Enum.map(steps, fn step ->
      execute_workflow_step(step, coordinator_pid, context)
    end)

    # Aggregate results
    aggregate_workflow_results(results, workflow_id)
  end

  defp execute_workflow_step(step, coordinator, context) do
    # Route step to appropriate LLM provider
    {:ok, provider} = Prismatic.LLM.RouterV2.route_request(
      %{prompt: step.prompt, complexity: step.complexity},
      task_id: "aide:workflow:#{coordinator.workflow_id}:#{step.id}",
      strategy: :balanced
    )

    # Execute with tool calling if needed
    if step.requires_tools do
      execute_with_tool_calling(step, provider, context)
    else
      execute_standard(step, provider, context)
    end
  end
end
```

### 2. Agentic Workflow Coordination

```elixir
defmodule AgenticWorkflowCoordinator do
  def coordinate_multi_agent_workflow(workflow) do
    # Aide workflows can involve multiple autonomous agents
    %{
      primary_agent: primary,
      supporting_agents: supporting,
      coordination_strategy: strategy
    } = workflow

    case strategy do
      :sequential ->
        execute_sequential_workflow(primary, supporting)

      :parallel ->
        execute_parallel_workflow(primary, supporting)

      :hierarchical ->
        execute_hierarchical_workflow(primary, supporting)
    end
  end

  defp execute_sequential_workflow(primary, supporting) do
    # Primary agent executes first, then supporting agents
    {:ok, primary_result} = execute_agent(primary)

    supporting_results = Enum.map(supporting, fn agent ->
      # Each agent receives primary result as context
      execute_agent(agent, context: primary_result)
    end)

    %{
      primary: primary_result,
      supporting: supporting_results,
      strategy: :sequential
    }
  end

  defp execute_parallel_workflow(primary, supporting) do
    # All agents execute simultaneously
    tasks = [
      Task.async(fn -> execute_agent(primary) end)
      | Enum.map(supporting, fn agent ->
        Task.async(fn -> execute_agent(agent) end)
      end)
    ]

    results = Task.await_many(tasks, timeout: 30_000)

    %{
      primary: hd(results),
      supporting: tl(results),
      strategy: :parallel
    }
  end
end
```

### 3. Tool Calling Integration

```elixir
defmodule ToolCallingCoordinator do
  def execute_with_tools(request, available_tools) do
    # Aide supports advanced tool calling for LLMs
    # Tools: code_edit, file_read, shell_command, search, etc.

    # Format tools for provider
    tool_definitions = Enum.map(available_tools, fn tool ->
      %{
        name: tool.name,
        description: tool.description,
        parameters: tool.parameters,
        required: tool.required
      }
    end)

    # Execute request with tool calling enabled
    {:ok, response} = Prismatic.LLM.Client.chat_with_tools(
      request.provider,
      request.prompt,
      tools: tool_definitions,
      context: request.context
    )

    # If LLM requested tool calls, execute them
    if response.tool_calls do
      tool_results = Enum.map(response.tool_calls, fn call ->
        execute_tool(call, available_tools)
      end)

      # Send tool results back to LLM
      {:ok, final_response} = Prismatic.LLM.Client.chat_with_tool_results(
        request.provider,
        tool_results,
        context: request.context
      )

      {:ok, final_response}
    else
      {:ok, response}
    end
  end

  defp execute_tool(tool_call, available_tools) do
    tool = Enum.find(available_tools, &(&1.name == tool_call.name))

    case tool.executor.(tool_call.parameters) do
      {:ok, result} ->
        %{tool: tool_call.name, result: result, success: true}

      {:error, reason} ->
        %{tool: tool_call.name, error: reason, success: false}
    end
  end
end
```

### 4. Cross-Platform Sync

```elixir
defmodule AideCrossPlatformSyncer do
  def sync_aide_state_to_platform(aide_state) do
    # Sync Aide workflow state to Prismatic
    :ok = PrismaticBlackboard.MCP.Client.store(
      "aide:state:#{aide_state.workspace_id}",
      %{
        active_workflows: aide_state.workflows,
        tool_usage: aide_state.tool_stats,
        agent_collaboration: aide_state.collaboration_metrics,
        llm_preferences: aide_state.llm_config
      }
    )

    # Update RouterV2 with Aide usage patterns
    :ok = update_routing_affinity_from_aide(aide_state)

    # Propagate to mycelial network
    MycelialCoordinator.propagate_llm_learning(%{
      pattern_type: :aide_workflow_optimization,
      learning: %{
        workflow_complexity: aide_state.avg_workflow_complexity,
        tool_calling_frequency: aide_state.tool_call_rate,
        multi_agent_usage: aide_state.multi_agent_rate
      }
    })
  end

  def sync_platform_state_to_aide(workspace_id) do
    # Send Prismatic optimizations back to Aide
    {:ok, optimizations} = get_platform_optimizations(workspace_id)

    %{
      recommended_models: optimizations.models,
      optimal_tools: optimizations.tools,
      workflow_strategies: optimizations.strategies
    }
  end
end
```

## Usage Examples

**Aide Workflow Execution**:
```elixir
# From Aide platform
workflow = %{
  workflow_id: "refactor-module",
  steps: [
    %{id: 1, prompt: "Analyze module for refactoring opportunities", complexity: :moderate},
    %{id: 2, prompt: "Generate refactoring plan", complexity: :complex, requires_tools: true},
    %{id: 3, prompt: "Apply refactoring", complexity: :complex, requires_tools: true}
  ],
  tools: [:code_edit, :file_read, :test_runner]
}

{:ok, result} = AideCoordinator.handle_aide_workflow(workflow)
```

## Best Practices

1. **Embrace agentic workflows** - Leverage multi-step autonomous execution
2. **Use tool calling extensively** - Enable LLMs to take actions
3. **Coordinate multi-agent** - Parallel and hierarchical strategies
4. **Sync bidirectionally** - Share optimizations cross-platform

## Success Metrics

- Workflow coordination latency: <100ms
- Tool calling overhead: <50ms
- Multi-agent sync: <200ms
- Workflow success rate: >85%

## Metadata

- **Created**: 2025-11-19
- **Category**: LLM
- **Authority**: Tactical
- **Classification**: Medium Predator
**Doctrine**: Prismatic Neuroevolution
**Status**: Production Ready
- **Platform**: Aide
- **Last Updated**: 2025-11-19
