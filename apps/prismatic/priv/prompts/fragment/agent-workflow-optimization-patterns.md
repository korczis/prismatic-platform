+++
title = "Agent Workflow Optimization Patterns"
description = "Reusable fragment from .claude/fragments"
weight = 100

[extra]
category = "fragment"
prompt_type = "fragment"
tags = ["fragment", "agent", "elixir", "security", "osint"]
source = ".claude/fragments"
source_file = ".claude/fragments/agent-workflow-optimization-patterns.md"
provider = "any"
variables = ["company_name", "compliance_standard", "customization_notes", "domain_name", "integration_target", "ip_address", "person_name", "time_range"]
complexity = "intermediate"
stability = "stable"
token_estimate = 10485
use_cases = ["Code snippet integration", "Reusable component", "Compliance verification", "Elixir module generation", "Test pattern reference"]
related_prompts = ["green-beret-tactical-patterns", "cross-domain-integration-patterns", "cross-pollination-matrix", "chatgpt-integration-patterns", "intelligence-fusion-patterns"]
output_type = "object"
output_properties = {"code_snippet": "string", "integration_guide": "string"}
date_created = "2026-02-22"
date_updated = "2026-02-22"
+++

## Overview

This fragment provides comprehensive agent workflow optimization patterns for the Prismatic Platform
ecosystem, enabling efficient cross-domain coordination, intelligent task delegation, and seamless
communication protocols across storage, analytics, web, and intelligence domains.

## Agent Ecosystem Architecture

### 1. **Agent Classification Matrix**

Strategic organization of agents by capability and authority levels.

```elixir
defmodule PrismaticPlatform.AgentEcosystem do
  @moduledoc """
  Agent workflow optimization and coordination system.
  Manages agent selection, task delegation, and cross-domain communication.
  """

  @doc """
  Agent classification by domain expertise and authority level.
  """
  def agent_classification do
    %{
      strategic_command: %{
        px_core_expert: %{
          authority: :ultimate,
          domains: [:storage, :analytics, :web, :intelligence, :modeling],
          specialization: :cross_domain_integration,
          delegation_scope: :platform_wide,
          escalation_level: :none
        },
        px_architecture_coordinator: %{
          authority: :strategic,
          domains: [:architecture, :integration, :design],
          specialization: :architectural_decisions,
          delegation_scope: :cross_domain,
          escalation_level: :px_core_expert
        }
      },

      domain_specialists: %{
        storage_architecture_expert: %{
          authority: :domain_lead,
          domains: [:storage, :adapters, :persistence],
          specialization: :storage_systems,
          delegation_scope: :storage_domain,
          escalation_level: :px_core_expert
        },
        intelligence_fusion_coordinator: %{
          authority: :domain_lead,
          domains: [:osint, :intelligence, :fusion],
          specialization: :intelligence_operations,
          delegation_scope: :intelligence_domain,
          escalation_level: :px_core_expert
        },
        ai_cognitive_specialist: %{
          authority: :domain_lead,
          domains: [:modeling, :cognitive, :behavioral],
          specialization: :cognitive_modeling,
          delegation_scope: :modeling_domain,
          escalation_level: :px_core_expert
        },
        elixir_core_specialist: %{
          authority: :technical_lead,
          domains: [:elixir, :phoenix, :otp],
          specialization: :elixir_development,
          delegation_scope: :technical_implementation,
          escalation_level: :px_core_expert
        }
      },

      tactical_specialists: %{
        ui_flowbite_specialist: %{
          authority: :specialist,
          domains: [:ui, :flowbite, :frontend],
          specialization: :ui_components,
          delegation_scope: :ui_implementation,
          escalation_level: :px_core_expert
        },
        phoenix_liveview_specialist: %{
          authority: :specialist,
          domains: [:liveview, :real_time, :web],
          specialization: :liveview_development,
          delegation_scope: :web_interface,
          escalation_level: :elixir_core_specialist
        },
        backend_performance_engineer: %{
          authority: :specialist,
          domains: [:performance, :optimization, :monitoring],
          specialization: :performance_tuning,
          delegation_scope: :performance_optimization,
          escalation_level: :px_core_expert
        }
      },

      quality_assurance: %{
        qa_review_specialist: %{
          authority: :quality_gate,
          domains: [:quality, :security, :compliance],
          specialization: :quality_assurance,
          delegation_scope: :quality_validation,
          escalation_level: :px_core_expert
        },
        qa_testing_specialist: %{
          authority: :testing_authority,
          domains: [:testing, :validation, :integration],
          specialization: :test_automation,
          delegation_scope: :test_execution,
          escalation_level: :qa_review_specialist
        }
      },

      operational_support: %{
        devops_operations_engineer: %{
          authority: :operational,
          domains: [:deployment, :infrastructure, :monitoring],
          specialization: :devops_operations,
          delegation_scope: :infrastructure_management,
          escalation_level: :px_core_expert
        },
        legacy_integration_specialist: %{
          authority: :migration_authority,
          domains: [:legacy, :migration, :consolidation],
          specialization: :legacy_systems,
          delegation_scope: :legacy_integration,
          escalation_level: :px_core_expert
        }
      }
    }
  end

  @doc """
  Intelligent agent selection based on task requirements and domain expertise.
  """
  def select_optimal_agent(task_spec, context \\ %{}) do
    correlation_id = Map.get(context, :correlation_id, generate_correlation_id())

    Logger.info("Selecting optimal agent",
      task: task_spec.type,
      domains: task_spec.domains,
      complexity: task_spec.complexity,
      correlation_id: correlation_id
    )

    agent_candidates = analyze_agent_candidates(task_spec)
    optimal_agent = evaluate_agent_fitness(agent_candidates, task_spec, context)

    # Record agent selection decision
    :telemetry.execute(
      [:prismatic_platform, :agent_selection, :completed],
      %{candidates_count: length(agent_candidates)},
      %{
        selected_agent: optimal_agent.name,
        task_type: task_spec.type,
        domains: task_spec.domains,
        correlation_id: correlation_id
      }
    )

    {:ok, optimal_agent}
  end

  defp analyze_agent_candidates(task_spec) do
    classification = agent_classification()

    # Primary candidate selection based on domain match
    primary_candidates = Enum.flat_map(classification, fn {category, agents} ->
      Enum.filter(agents, fn {agent_name, agent_config} ->
        domain_overlap = MapSet.intersection(
          MapSet.new(task_spec.domains),
          MapSet.new(agent_config.domains)
        )

        MapSet.size(domain_overlap) > 0
      end)
      |> Enum.map(fn {agent_name, agent_config} ->
        Map.put(agent_config, :name, agent_name)
      end)
    end)

    # Add coordination requirements
    coordination_candidates = if length(task_spec.domains) > 1 do
      [%{
        name: :px_core_expert,
        authority: :ultimate,
        domains: [:all],
        specialization: :cross_domain_integration,
        coordination_required: true
      }]
    else
      []
    end

    primary_candidates ++ coordination_candidates
  end

  defp evaluate_agent_fitness(candidates, task_spec, context) do
    scored_candidates = Enum.map(candidates, fn candidate ->
      score = calculate_fitness_score(candidate, task_spec, context)
      Map.put(candidate, :fitness_score, score)
    end)

    # Select highest scoring candidate
    Enum.max_by(scored_candidates, fn candidate -> candidate.fitness_score end)
  end

  defp calculate_fitness_score(candidate, task_spec, context) do
    base_score = 0

    # Domain expertise scoring
    domain_score = calculate_domain_expertise_score(candidate, task_spec)

    # Authority level scoring
    authority_score = calculate_authority_score(candidate, task_spec)

    # Complexity handling scoring
    complexity_score = calculate_complexity_score(candidate, task_spec)

    # Context-specific scoring
    context_score = calculate_context_score(candidate, context)

    base_score + domain_score + authority_score + complexity_score + context_score
  end

  defp calculate_domain_expertise_score(candidate, task_spec) do
    candidate_domains = MapSet.new(candidate.domains)
    required_domains = MapSet.new(task_spec.domains)

    intersection = MapSet.intersection(candidate_domains, required_domains)
    overlap_ratio = MapSet.size(intersection) / MapSet.size(required_domains)

    # Perfect domain match gets highest score
    case overlap_ratio do
      1.0 -> 100
      ratio when ratio >= 0.8 -> 80
      ratio when ratio >= 0.5 -> 50
      ratio when ratio > 0 -> 20
      _ -> 0
    end
  end

  defp calculate_authority_score(candidate, task_spec) do
    authority_weights = %{
      ultimate: 100,
      strategic: 80,
      domain_lead: 60,
      technical_lead: 50,
      specialist: 40,
      quality_gate: 70,
      testing_authority: 45,
      operational: 30,
      migration_authority: 55
    }

    complexity_authority_requirements = %{
      simple: [:specialist, :technical_lead],
      moderate: [:domain_lead, :technical_lead, :strategic],
      complex: [:strategic, :ultimate],
      cross_domain: [:ultimate, :strategic]
    }

    required_authorities = Map.get(complexity_authority_requirements, task_spec.complexity, [:specialist])

    if candidate.authority in required_authorities do
      Map.get(authority_weights, candidate.authority, 0)
    else
      # Penalty for authority mismatch
      Map.get(authority_weights, candidate.authority, 0) * 0.5
    end
  end

  defp calculate_complexity_score(candidate, task_spec) do
    specialization_complexity_match = %{
      cross_domain_integration: [:cross_domain, :complex],
      architectural_decisions: [:complex, :cross_domain],
      storage_systems: [:moderate, :complex],
      intelligence_operations: [:complex, :cross_domain],
      cognitive_modeling: [:complex, :moderate],
      elixir_development: [:simple, :moderate, :complex],
      ui_components: [:simple, :moderate],
      liveview_development: [:moderate, :complex],
      performance_tuning: [:complex, :cross_domain],
      quality_assurance: [:moderate, :complex],
      test_automation: [:simple, :moderate],
      devops_operations: [:moderate, :complex],
      legacy_systems: [:complex, :cross_domain]
    }

    suitable_complexities = Map.get(specialization_complexity_match, candidate.specialization, [])

    if task_spec.complexity in suitable_complexities do
      50
    else
      0
    end
  end

  defp calculate_context_score(candidate, context) do
    base_context_score = 0

    # Prioritize agents based on current workload
    workload_bonus = case Map.get(context, :agent_workload, %{}) do
      workload when map_size(workload) == 0 -> 0
      workload ->
        agent_load = Map.get(workload, candidate.name, 0)
        case agent_load do
          load when load < 3 -> 20  # Low workload bonus
          load when load < 6 -> 0   # Normal workload
          _ -> -10  # High workload penalty
        end
    end

    # Bonus for agents with recent success on similar tasks
    success_bonus = case Map.get(context, :recent_successes, %{}) do
      successes when map_size(successes) == 0 -> 0
      successes ->
        agent_successes = Map.get(successes, candidate.name, 0)
        min(agent_successes * 5, 25)  # Max 25 point bonus
    end

    base_context_score + workload_bonus + success_bonus
  end

  @doc """
  Create optimized workflow for cross-domain tasks.
  """
  def create_cross_domain_workflow(task_spec, context \\ %{}) do
    correlation_id = Map.get(context, :correlation_id, generate_correlation_id())

    workflow = %{
      id: generate_workflow_id(),
      task_spec: task_spec,
      correlation_id: correlation_id,
      phases: determine_workflow_phases(task_spec),
      coordination_pattern: determine_coordination_pattern(task_spec),
      communication_channels: setup_communication_channels(task_spec, correlation_id),
      quality_gates: define_quality_gates(task_spec),
      escalation_procedures: setup_escalation_procedures(task_spec),
      created_at: DateTime.utc_now()
    }

    # Initialize workflow execution
    initialize_workflow_execution(workflow)

    {:ok, workflow}
  end

  defp determine_workflow_phases(task_spec) do
    base_phases = [
      %{
        name: :analysis,
        description: "Task analysis and planning",
        required_agents: [:analyst],
        duration_estimate: 0.5,
        prerequisites: [],
        deliverables: [:analysis_report, :execution_plan]
      }
    ]

    # Add domain-specific phases
    domain_phases = Enum.flat_map(task_spec.domains, fn domain ->
      case domain do
        :storage ->
          [%{
            name: :storage_implementation,
            description: "Storage layer implementation",
            required_agents: [:storage_architecture_expert],
            duration_estimate: 2.0,
            prerequisites: [:analysis],
            deliverables: [:storage_changes, :adapter_updates]
          }]

        :analytics ->
          [%{
            name: :analytics_implementation,
            description: "Analytics and telemetry implementation",
            required_agents: [:backend_performance_engineer],
            duration_estimate: 1.5,
            prerequisites: [:storage_implementation],
            deliverables: [:analytics_components, :telemetry_events]
          }]

        :web ->
          [%{
            name: :web_implementation,
            description: "Web interface implementation",
            required_agents: [:phoenix_liveview_specialist, :ui_flowbite_specialist],
            duration_estimate: 2.5,
            prerequisites: [:storage_implementation],
            deliverables: [:web_components, :ui_updates]
          }]

        :intelligence ->
          [%{
            name: :intelligence_implementation,
            description: "Intelligence gathering implementation",
            required_agents: [:intelligence_fusion_coordinator],
            duration_estimate: 3.0,
            prerequisites: [:analysis],
            deliverables: [:osint_integration, :intelligence_workflows]
          }]

        _ ->
          []
      end
    end)

    # Add integration phase for multi-domain tasks
    integration_phases = if length(task_spec.domains) > 1 do
      [%{
        name: :integration,
        description: "Cross-domain integration and testing",
        required_agents: [:px_core_expert, :qa_testing_specialist],
        duration_estimate: 1.5,
        prerequisites: Enum.map(domain_phases, fn phase -> phase.name end),
        deliverables: [:integration_tests, :performance_validation]
      }]
    else
      []
    end

    # Add quality assurance phase
    qa_phases = [
      %{
        name: :quality_assurance,
        description: "Quality validation and approval",
        required_agents: [:qa_review_specialist],
        duration_estimate: 1.0,
        prerequisites: if(length(integration_phases) > 0, do: [:integration], else: Enum.map(domain_phases, fn phase -> phase.name end)),
        deliverables: [:qa_report, :approval_status]
      }
    ]

    base_phases ++ domain_phases ++ integration_phases ++ qa_phases
  end

  defp determine_coordination_pattern(task_spec) do
    case {length(task_spec.domains), task_spec.complexity} do
      {1, :simple} -> :direct_assignment
      {1, :moderate} -> :supervised_execution
      {1, :complex} -> :expert_guidance
      {domains, _} when domains > 1 -> :cross_domain_coordination
      _ -> :standard_workflow
    end
  end

  defp setup_communication_channels(task_spec, correlation_id) do
    channels = []

    # Primary coordination channel
    primary_channel = "workflow:#{correlation_id}:coordination"
    channels = [primary_channel | channels]

    # Domain-specific channels
    domain_channels = Enum.map(task_spec.domains, fn domain ->
      "workflow:#{correlation_id}:#{domain}"
    end)

    channels = channels ++ domain_channels

    # Quality assurance channel
    qa_channel = "workflow:#{correlation_id}:qa"
    channels = [qa_channel | channels]

    # Setup Phoenix PubSub subscriptions
    Enum.each(channels, fn channel ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, channel)
    end)

    channels
  end

  defp define_quality_gates(task_spec) do
    base_gates = [
      %{
        name: :analysis_complete,
        description: "Task analysis and planning completed",
        criteria: [:analysis_report_approved, :execution_plan_validated],
        required_approvers: [:assigned_analyst]
      }
    ]

    domain_gates = Enum.flat_map(task_spec.domains, fn domain ->
      case domain do
        :storage ->
          [%{
            name: :storage_implementation_complete,
            description: "Storage implementation completed and tested",
            criteria: [:storage_tests_pass, :adapter_contracts_valid],
            required_approvers: [:storage_architecture_expert]
          }]

        :web ->
          [%{
            name: :web_implementation_complete,
            description: "Web interface implementation completed",
            criteria: [:ui_tests_pass, :accessibility_validated],
            required_approvers: [:phoenix_liveview_specialist, :ui_flowbite_specialist]
          }]

        _ ->
          []
      end
    end)

    integration_gates = if length(task_spec.domains) > 1 do
      [%{
        name: :integration_complete,
        description: "Cross-domain integration validated",
        criteria: [:integration_tests_pass, :performance_benchmarks_met],
        required_approvers: [:px_core_expert]
      }]
    else
      []
    end

    final_gates = [
      %{
        name: :quality_assurance_complete,
        description: "Final quality validation passed",
        criteria: [:all_tests_pass, :documentation_complete, :security_validated],
        required_approvers: [:qa_review_specialist]
      }
    ]

    base_gates ++ domain_gates ++ integration_gates ++ final_gates
  end

  defp setup_escalation_procedures(task_spec) do
    %{
      technical_issues: %{
        level_1: :assigned_specialist,
        level_2: :domain_lead,
        level_3: :px_core_expert,
        criteria: "Technical implementation blockers"
      },
      quality_issues: %{
        level_1: :qa_testing_specialist,
        level_2: :qa_review_specialist,
        level_3: :px_core_expert,
        criteria: "Quality gate failures or security issues"
      },
      cross_domain_conflicts: %{
        level_1: :domain_leads,
        level_2: :px_architecture_coordinator,
        level_3: :px_core_expert,
        criteria: "Conflicts between domain requirements"
      },
      resource_constraints: %{
        level_1: :project_coordinator,
        level_2: :px_core_expert,
        level_3: :stakeholder_escalation,
        criteria: "Resource availability or timeline issues"
      }
    }
  end

  defp initialize_workflow_execution(workflow) do
    # Start workflow monitoring
    :telemetry.execute(
      [:prismatic_platform, :workflow, :started],
      %{phases_count: length(workflow.phases)},
      %{
        workflow_id: workflow.id,
        correlation_id: workflow.correlation_id,
        coordination_pattern: workflow.coordination_pattern
      }
    )

    # Setup workflow state tracking
    GenServer.start_link(__MODULE__.WorkflowTracker, workflow, name: {:via, Registry, {PrismaticPlatform.WorkflowRegistry, workflow.id}})

    # Initialize first phase
    initialize_workflow_phase(workflow, hd(workflow.phases))
  end

  defp initialize_workflow_phase(workflow, phase) do
    Logger.info("Initializing workflow phase",
      workflow_id: workflow.id,
      phase: phase.name,
      correlation_id: workflow.correlation_id
    )

    # Assign agents to phase
    assigned_agents = assign_agents_to_phase(phase, workflow.task_spec)

    # Notify assigned agents
    Enum.each(assigned_agents, fn agent ->
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "agent:#{agent}:assignments",
        {:phase_assignment, workflow.id, phase, workflow.correlation_id}
      )
    end)

    # Setup phase monitoring
    :telemetry.execute(
      [:prismatic_platform, :workflow, :phase_started],
      %{assigned_agents_count: length(assigned_agents)},
      %{
        workflow_id: workflow.id,
        phase: phase.name,
        agents: assigned_agents,
        correlation_id: workflow.correlation_id
      }
    )
  end

  defp assign_agents_to_phase(phase, task_spec) do
    # Select optimal agents for each required role
    Enum.map(phase.required_agents, fn agent_role ->
      case agent_role do
        :analyst ->
          select_optimal_agent(%{
            type: :analysis,
            domains: task_spec.domains,
            complexity: :moderate
          })

        agent_name when is_atom(agent_name) ->
          {:ok, %{name: agent_name}}

        _ ->
          select_optimal_agent(%{
            type: :implementation,
            domains: [agent_role],
            complexity: task_spec.complexity
          })
      end
    end)
    |> Enum.map(fn {:ok, agent} -> agent.name end)
  end

  # Utility functions
  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp generate_workflow_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "workflow-#{timestamp}-#{random}"
  end
end
```

### 2. **Communication Protocol Enhancement**

Advanced communication patterns for agent coordination.

```elixir
defmodule PrismaticPlatform.AgentCommunication do
  @moduledoc """
  Enhanced communication protocols for agent coordination.
  Provides structured messaging, progress tracking, and conflict resolution.
  """

  use GenServer

  @doc """
  Initialize agent communication coordinator.
  """
  def start_link(opts) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  def init(opts) do
    # Subscribe to all agent communication channels
    communication_channels = [
      "agent:coordination:*",
      "agent:assignments:*",
      "agent:progress:*",
      "agent:escalation:*",
      "workflow:*:*"
    ]

    Enum.each(communication_channels, fn channel ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, channel)
    end)

    {:ok, %{
      active_workflows: %{},
      agent_statuses: %{},
      message_history: [],
      escalation_queue: []
    }}
  end

  @doc """
  Send structured message between agents with correlation tracking.
  """
  def send_agent_message(from_agent, to_agent, message_type, content, opts \\ []) do
    correlation_id = Keyword.get(opts, :correlation_id, generate_correlation_id())
    priority = Keyword.get(opts, :priority, :normal)

    message = %{
      id: generate_message_id(),
      from: from_agent,
      to: to_agent,
      type: message_type,
      content: content,
      correlation_id: correlation_id,
      priority: priority,
      timestamp: DateTime.utc_now(),
      status: :sent
    }

    # Route message based on type and priority
    route_agent_message(message)

    # Log message for audit trail
    :telemetry.execute(
      [:prismatic_platform, :agent_communication, :message_sent],
      %{message_size: byte_size(Jason.encode!(content))},
      %{
        from: from_agent,
        to: to_agent,
        type: message_type,
        priority: priority,
        correlation_id: correlation_id
      }
    )

    {:ok, message.id}
  end

  defp route_agent_message(message) do
    case message.type do
      :task_assignment ->
        route_task_assignment(message)

      :progress_update ->
        route_progress_update(message)

      :collaboration_request ->
        route_collaboration_request(message)

      :escalation ->
        route_escalation(message)

      :status_inquiry ->
        route_status_inquiry(message)

      :resource_request ->
        route_resource_request(message)

      _ ->
        route_general_message(message)
    end
  end

  defp route_task_assignment(message) do
    # High priority routing for task assignments
    channel = "agent:#{message.to}:assignments"

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      channel,
      {:task_assignment, message}
    )

    # Also notify coordination channel
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "agent:coordination:assignments",
      {:agent_assigned, message.to, message.content, message.correlation_id}
    )
  end

  defp route_progress_update(message) do
    channel = "agent:progress:#{message.correlation_id}"

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      channel,
      {:progress_update, message}
    )

    # Update workflow tracking
    GenServer.cast(__MODULE__, {:update_progress, message})
  end

  defp route_collaboration_request(message) do
    # Route to specific agent and coordination channel
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "agent:#{message.to}:collaboration",
      {:collaboration_request, message}
    )

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "agent:coordination:collaboration",
      {:collaboration_initiated, message.from, message.to, message.correlation_id}
    )
  end

  defp route_escalation(message) do
    # High priority escalation routing
    escalation_channel = determine_escalation_channel(message)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      escalation_channel,
      {:escalation, message}
    )

    # Track escalation for metrics
    GenServer.cast(__MODULE__, {:track_escalation, message})
  end

  defp determine_escalation_channel(message) do
    escalation_matrix = %{
      technical_issue: "agent:escalation:technical",
      quality_concern: "agent:escalation:quality",
      resource_conflict: "agent:escalation:resources",
      domain_conflict: "agent:escalation:domains",
      priority_conflict: "agent:escalation:priority"
    }

    escalation_type = Map.get(message.content, :escalation_type, :general)
    Map.get(escalation_matrix, escalation_type, "agent:escalation:general")
  end

  @doc """
  Create collaborative workspace for cross-domain tasks.
  """
  def create_collaborative_workspace(agents, task_spec, correlation_id) do
    workspace_id = generate_workspace_id()

    workspace = %{
      id: workspace_id,
      agents: agents,
      task_spec: task_spec,
      correlation_id: correlation_id,
      communication_channel: "workspace:#{workspace_id}",
      shared_state: %{},
      decision_log: [],
      progress_tracking: %{},
      created_at: DateTime.utc_now()
    }

    # Initialize workspace channels
    setup_workspace_channels(workspace)

    # Invite agents to workspace
    invite_agents_to_workspace(workspace)

    {:ok, workspace}
  end

  defp setup_workspace_channels(workspace) do
    channels = [
      workspace.communication_channel,
      "#{workspace.communication_channel}:decisions",
      "#{workspace.communication_channel}:progress",
      "#{workspace.communication_channel}:resources"
    ]

    Enum.each(channels, fn channel ->
      Phoenix.PubSub.subscribe(Prismatic.PubSub, channel)
    end)

    # Create workspace state tracker
    GenServer.start_link(
      PrismaticPlatform.WorkspaceTracker,
      workspace,
      name: {:via, Registry, {PrismaticPlatform.WorkspaceRegistry, workspace.id}}
    )
  end

  defp invite_agents_to_workspace(workspace) do
    Enum.each(workspace.agents, fn agent ->
      invitation = %{
        workspace_id: workspace.id,
        task_spec: workspace.task_spec,
        communication_channel: workspace.communication_channel,
        correlation_id: workspace.correlation_id,
        role: determine_agent_role(agent, workspace.task_spec)
      }

      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "agent:#{agent}:invitations",
        {:workspace_invitation, invitation}
      )
    end)
  end

  defp determine_agent_role(agent, task_spec) do
    agent_classification = PrismaticPlatform.AgentEcosystem.agent_classification()

    # Find agent in classification
    agent_config = Enum.find_value(agent_classification, fn {_category, agents} ->
      Map.get(agents, agent)
    end)

    case agent_config do
      %{authority: :ultimate} -> :coordinator
      %{authority: :strategic} -> :lead
      %{authority: :domain_lead} -> :domain_expert
      %{authority: authority} when authority in [:technical_lead, :specialist] -> :contributor
      _ -> :participant
    end
  end

  @doc """
  Coordinate decision making across multiple agents.
  """
  def coordinate_decision(workspace_id, decision_spec, opts \\ []) do
    timeout = Keyword.get(opts, :timeout, 300_000) # 5 minutes default

    decision_process = %{
      id: generate_decision_id(),
      workspace_id: workspace_id,
      decision_spec: decision_spec,
      votes: %{},
      discussions: [],
      status: :pending,
      created_at: DateTime.utc_now(),
      timeout_at: DateTime.add(DateTime.utc_now(), timeout, :millisecond)
    }

    # Start decision process
    GenServer.start_link(
      PrismaticPlatform.DecisionCoordinator,
      decision_process,
      name: {:via, Registry, {PrismaticPlatform.DecisionRegistry, decision_process.id}}
    )

    # Notify workspace agents
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "workspace:#{workspace_id}:decisions",
      {:decision_initiated, decision_process}
    )

    {:ok, decision_process.id}
  end

  # GenServer callbacks for communication coordination
  def handle_cast({:update_progress, message}, state) do
    updated_workflows = update_workflow_progress(state.active_workflows, message)

    {:noreply, %{state | active_workflows: updated_workflows}}
  end

  def handle_cast({:track_escalation, message}, state) do
    escalation_entry = %{
      message: message,
      timestamp: DateTime.utc_now(),
      status: :pending
    }

    updated_queue = [escalation_entry | state.escalation_queue]

    {:noreply, %{state | escalation_queue: updated_queue}}
  end

  def handle_info({:progress_update, message}, state) do
    # Handle progress updates from agents
    Logger.info("Progress update received",
      from: message.from,
      correlation_id: message.correlation_id,
      progress: message.content.progress
    )

    # Broadcast to interested parties
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "workflow:#{message.correlation_id}:progress",
      {:agent_progress, message.from, message.content.progress}
    )

    {:noreply, state}
  end

  def handle_info({:escalation, message}, state) do
    # Handle escalation messages
    Logger.warn("Escalation received",
      from: message.from,
      type: message.content.escalation_type,
      correlation_id: message.correlation_id
    )

    # Route to appropriate escalation handler
    route_escalation_to_handler(message)

    {:noreply, state}
  end

  def handle_info(_message, state) do
    {:noreply, state}
  end

  # Utility functions
  defp update_workflow_progress(workflows, message) do
    case Map.get(workflows, message.correlation_id) do
      nil ->
        # New workflow progress tracking
        Map.put(workflows, message.correlation_id, %{
          agents: %{message.from => message.content.progress},
          last_update: DateTime.utc_now()
        })

      workflow_progress ->
        updated_agents = Map.put(workflow_progress.agents, message.from, message.content.progress)
        updated_progress = %{workflow_progress |
          agents: updated_agents,
          last_update: DateTime.utc_now()
        }
        Map.put(workflows, message.correlation_id, updated_progress)
    end
  end

  defp route_escalation_to_handler(message) do
    escalation_handlers = %{
      technical_issue: PrismaticPlatform.TechnicalEscalationHandler,
      quality_concern: PrismaticPlatform.QualityEscalationHandler,
      resource_conflict: PrismaticPlatform.ResourceEscalationHandler,
      domain_conflict: PrismaticPlatform.DomainConflictHandler
    }

    escalation_type = Map.get(message.content, :escalation_type, :general)
    handler = Map.get(escalation_handlers, escalation_type, PrismaticPlatform.GeneralEscalationHandler)

    GenServer.cast(handler, {:handle_escalation, message})
  end

  # ID generation utilities
  defp generate_correlation_id do
    :crypto.strong_rand_bytes(16) |> Base.encode16(case: :lower)
  end

  defp generate_message_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "msg-#{timestamp}-#{random}"
  end

  defp generate_workspace_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower)
    "workspace-#{timestamp}-#{random}"
  end

  defp generate_decision_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix()
    random = :crypto.strong_rand_bytes(6) |> Base.encode16(case: :lower)
    "decision-#{timestamp}-#{random}"
  end
end
```

### 3. **Multi-Agent Coordination Patterns**

Specialized patterns for complex multi-agent workflows.

```elixir
defmodule PrismaticPlatform.MultiAgentCoordination do
  @moduledoc """
  Multi-agent coordination patterns for complex cross-domain tasks.
  Implements specialized coordination strategies for different scenarios.
  """

  @doc """
  Execute parallel agent coordination for independent tasks.
  """
  def parallel_coordination(agents, tasks, correlation_id) do
    Logger.info("Starting parallel agent coordination",
      agents: agents,
      task_count: length(tasks),
      correlation_id: correlation_id
    )

    # Create coordination workspace
    {:ok, workspace} = PrismaticPlatform.AgentCommunication.create_collaborative_workspace(
      agents,
      %{type: :parallel, tasks: tasks},
      correlation_id
    )

    # Assign tasks to agents
    task_assignments = assign_tasks_to_agents(agents, tasks)

    # Execute tasks in parallel
    parallel_results = execute_parallel_tasks(task_assignments, workspace, correlation_id)

    # Aggregate results
    {:ok, aggregate_parallel_results(parallel_results, correlation_id)}
  end

  @doc """
  Execute sequential agent coordination for dependent tasks.
  """
  def sequential_coordination(agents, tasks, correlation_id) do
    Logger.info("Starting sequential agent coordination",
      agents: agents,
      task_count: length(tasks),
      correlation_id: correlation_id
    )

    # Create coordination workspace
    {:ok, workspace} = PrismaticPlatform.AgentCommunication.create_collaborative_workspace(
      agents,
      %{type: :sequential, tasks: tasks},
      correlation_id
    )

    # Execute tasks sequentially with handoffs
    sequential_results = execute_sequential_tasks(agents, tasks, workspace, correlation_id)

    {:ok, sequential_results}
  end

  @doc """
  Execute pipeline coordination for data processing workflows.
  """
  def pipeline_coordination(pipeline_stages, data, correlation_id) do
    Logger.info("Starting pipeline agent coordination",
      stages: length(pipeline_stages),
      correlation_id: correlation_id
    )

    # Create pipeline workspace
    agents = Enum.map(pipeline_stages, fn stage -> stage.agent end)
    {:ok, workspace} = PrismaticPlatform.AgentCommunication.create_collaborative_workspace(
      agents,
      %{type: :pipeline, stages: pipeline_stages},
      correlation_id
    )

    # Execute pipeline stages
    pipeline_result = execute_pipeline_stages(pipeline_stages, data, workspace, correlation_id)

    {:ok, pipeline_result}
  end

  @doc """
  Execute consensus coordination for decision-making tasks.
  """
  def consensus_coordination(agents, decision_spec, correlation_id) do
    Logger.info("Starting consensus agent coordination",
      agents: agents,
      decision_type: decision_spec.type,
      correlation_id: correlation_id
    )

    # Create consensus workspace
    {:ok, workspace} = PrismaticPlatform.AgentCommunication.create_collaborative_workspace(
      agents,
      %{type: :consensus, decision_spec: decision_spec},
      correlation_id
    )

    # Initiate consensus process
    {:ok, decision_id} = PrismaticPlatform.AgentCommunication.coordinate_decision(
      workspace.id,
      decision_spec,
      timeout: 600_000  # 10 minutes for consensus
    )

    # Monitor consensus process
    consensus_result = monitor_consensus_process(decision_id, workspace, correlation_id)

    {:ok, consensus_result}
  end

  # Private implementation functions

  defp assign_tasks_to_agents(agents, tasks) do
    # Simple round-robin assignment for now
    # Can be enhanced with load balancing and capability matching
    agents_cycle = Stream.cycle(agents)

    Enum.zip(tasks, agents_cycle)
    |> Enum.group_by(fn {_task, agent} -> agent end, fn {task, _agent} -> task end)
  end

  defp execute_parallel_tasks(task_assignments, workspace, correlation_id) do
    # Start tasks for each agent
    task_processes = Enum.map(task_assignments, fn {agent, agent_tasks} ->
      Task.async(fn ->
        execute_agent_tasks(agent, agent_tasks, workspace, correlation_id)
      end)
    end)

    # Wait for all tasks to complete
    Task.await_many(task_processes, 300_000) # 5 minute timeout
  end

  defp execute_agent_tasks(agent, tasks, workspace, correlation_id) do
    Logger.info("Agent executing tasks",
      agent: agent,
      task_count: length(tasks),
      correlation_id: correlation_id
    )

    results = Enum.map(tasks, fn task ->
      # Send task assignment to agent
      PrismaticPlatform.AgentCommunication.send_agent_message(
        :coordinator,
        agent,
        :task_assignment,
        %{task: task, workspace_id: workspace.id},
        correlation_id: correlation_id
      )

      # Wait for task completion
      wait_for_task_completion(agent, task, correlation_id)
    end)

    {agent, results}
  end

  defp wait_for_task_completion(agent, task, correlation_id) do
    # Subscribe to progress updates
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "agent:progress:#{correlation_id}")

    # Wait for completion message
    receive do
      {:progress_update, message} when message.from == agent and message.content.status == :completed ->
        message.content.result

      {:progress_update, message} when message.from == agent and message.content.status == :failed ->
        {:error, message.content.error}

    after
      180_000 -> # 3 minute timeout per task
        {:error, :timeout}
    end
  end

  defp execute_sequential_tasks(agents, tasks, workspace, correlation_id) do
    # Execute tasks one by one, passing results between agents
    {final_result, _final_agent} = Enum.reduce(Enum.zip(agents, tasks), {nil, nil}, fn {agent, task}, {previous_result, previous_agent} ->

      # Prepare task with previous result
      enhanced_task = case previous_result do
        nil -> task
        result -> Map.put(task, :input, result)
      end

      # Send task to agent
      PrismaticPlatform.AgentCommunication.send_agent_message(
        previous_agent || :coordinator,
        agent,
        :task_assignment,
        %{task: enhanced_task, workspace_id: workspace.id},
        correlation_id: correlation_id
      )

      # Wait for completion
      result = wait_for_task_completion(agent, enhanced_task, correlation_id)

      {result, agent}
    end)

    final_result
  end

  defp execute_pipeline_stages(stages, initial_data, workspace, correlation_id) do
    # Process data through pipeline stages
    Enum.reduce(stages, initial_data, fn stage, data ->
      Logger.info("Executing pipeline stage",
        stage: stage.name,
        agent: stage.agent,
        correlation_id: correlation_id
      )

      # Send data to stage agent
      PrismaticPlatform.AgentCommunication.send_agent_message(
        :coordinator,
        stage.agent,
        :pipeline_stage,
        %{stage: stage, data: data, workspace_id: workspace.id},
        correlation_id: correlation_id
      )

      # Wait for stage completion
      case wait_for_task_completion(stage.agent, %{type: :pipeline_stage}, correlation_id) do
        {:ok, processed_data} -> processed_data
        {:error, error} ->
          Logger.error("Pipeline stage failed",
            stage: stage.name,
            agent: stage.agent,
            error: error,
            correlation_id: correlation_id
          )
          {:error, {stage.name, error}}
      end
    end)
  end

  defp monitor_consensus_process(decision_id, workspace, correlation_id) do
    # Subscribe to decision updates
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "workspace:#{workspace.id}:decisions")

    # Wait for consensus completion
    receive do
      {:decision_completed, ^decision_id, result} ->
        result

      {:decision_failed, ^decision_id, reason} ->
        {:error, reason}

    after
      600_000 -> # 10 minute timeout
        {:error, :consensus_timeout}
    end
  end

  defp aggregate_parallel_results(results, correlation_id) do
    successful_results = Enum.filter(results, fn {_agent, agent_results} ->
      Enum.all?(agent_results, fn
        {:ok, _} -> true
        {:error, _} -> false
        _ -> true
      end)
    end)

    failed_results = Enum.filter(results, fn {_agent, agent_results} ->
      Enum.any?(agent_results, fn
        {:error, _} -> true
        _ -> false
      end)
    end)

    %{
      success_count: length(successful_results),
      failure_count: length(failed_results),
      successful_results: successful_results,
      failed_results: failed_results,
      correlation_id: correlation_id,
      completed_at: DateTime.utc_now()
    }
  end
end
```

These agent workflow optimization patterns provide a comprehensive framework for managing complex
cross-domain agent coordination in the Prismatic Platform, ensuring efficient task execution, clear
communication, and robust error handling across all domains.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
