defmodule Prismatic.Orchestration.UnifiedOrchestrator.TacticalPlanner do
  @moduledoc """
  Tactical planning phase - Task decomposition and squad assignments.

  Executes tactical-level planning:
  - Mission decomposition into tasks
  - Squad assignments
  - Dependency sequencing
  - Quality gate definition
  """

  require Logger

  @type tactical_plan :: %{
          tasks: [map()],
          assignments: map(),
          sequence: [map()],
          qa_gates: [map()],
          ready_for_execution: boolean()
        }

  @doc """
  Create tactical plan for mission.

  ## Examples

      iex> TacticalPlanner.plan(analysis, strategic_plan)
      {:ok, %{
        tasks: [...],
        assignments: %{alpha_squad: [...], ...},
        sequence: [...],
        qa_gates: [...],
        ready_for_execution: true
      }}
  """
  @spec plan(map(), map()) :: {:ok, tactical_plan()} | {:error, term()}
  def plan(analysis, strategic_plan) do
    Logger.info("⚔️  Creating tactical plan...")

    # Decompose into tasks
    tasks = decompose_into_tasks(strategic_plan, analysis)

    # Assign to squads
    assignments = assign_to_squads(tasks)

    # Create execution sequence
    sequence = create_execution_sequence(assignments)

    # Define quality gates
    qa_gates = define_quality_gates(sequence, analysis.risk_level)

    plan = %{
      tasks: tasks,
      assignments: assignments,
      sequence: sequence,
      qa_gates: qa_gates,
      ready_for_execution: true
    }

    log_plan_summary(plan)

    {:ok, plan}
  end

  ## Private Functions

  defp decompose_into_tasks(strategic_plan, analysis) do
    # Generate tasks for each domain
    domain_tasks = Enum.flat_map(analysis.domains, &domain_tasks(&1, strategic_plan))

    # Add infrastructure tasks
    infra_tasks = infrastructure_tasks(analysis.scope)

    # Add quality assurance tasks
    qa_tasks = quality_assurance_tasks()

    all_tasks = domain_tasks ++ infra_tasks ++ qa_tasks

    # Assign task IDs and metadata
    all_tasks
    |> Enum.with_index(1)
    |> Enum.map(fn {task, index} ->
      Map.merge(task, %{
        id: "task-#{index}",
        created_at: DateTime.utc_now() |> DateTime.truncate(:second)
      })
    end)
  end

  defp domain_tasks(:storage, _strategic_plan) do
    [
      %{
        name: "Implement storage interface",
        domain: :storage,
        priority: :high,
        estimated_hours: 4,
        dependencies: []
      },
      %{
        name: "Create database migrations",
        domain: :storage,
        priority: :high,
        estimated_hours: 2,
        dependencies: []
      },
      %{
        name: "Implement data adapters",
        domain: :storage,
        priority: :medium,
        estimated_hours: 3,
        dependencies: ["Implement storage interface"]
      }
    ]
  end

  defp domain_tasks(:web, _strategic_plan) do
    [
      %{
        name: "Create LiveView interface",
        domain: :web,
        priority: :high,
        estimated_hours: 3,
        dependencies: []
      },
      %{
        name: "Implement dashboard components",
        domain: :web,
        priority: :medium,
        estimated_hours: 4,
        dependencies: ["Create LiveView interface"]
      },
      %{
        name: "Add real-time updates",
        domain: :web,
        priority: :medium,
        estimated_hours: 2,
        dependencies: ["Implement dashboard components"]
      }
    ]
  end

  defp domain_tasks(:backend, _strategic_plan) do
    [
      %{
        name: "Implement business logic",
        domain: :backend,
        priority: :high,
        estimated_hours: 4,
        dependencies: []
      },
      %{
        name: "Create API endpoints",
        domain: :backend,
        priority: :high,
        estimated_hours: 3,
        dependencies: ["Implement business logic"]
      }
    ]
  end

  defp domain_tasks(:osint, _strategic_plan) do
    [
      %{
        name: "Implement OSINT collectors",
        domain: :osint,
        priority: :high,
        estimated_hours: 5,
        dependencies: []
      },
      %{
        name: "Create investigation workflow",
        domain: :osint,
        priority: :medium,
        estimated_hours: 3,
        dependencies: ["Implement OSINT collectors"]
      }
    ]
  end

  defp domain_tasks(_domain, _strategic_plan) do
    [
      %{
        name: "Implement domain functionality",
        domain: :general,
        priority: :medium,
        estimated_hours: 3,
        dependencies: []
      }
    ]
  end

  defp infrastructure_tasks(:platform_wide) do
    [
      %{
        name: "Setup CI/CD pipeline",
        domain: :infrastructure,
        priority: :high,
        estimated_hours: 2,
        dependencies: []
      },
      %{
        name: "Configure deployment",
        domain: :infrastructure,
        priority: :high,
        estimated_hours: 2,
        dependencies: ["Setup CI/CD pipeline"]
      }
    ]
  end

  defp infrastructure_tasks(_scope) do
    [
      %{
        name: "Configure deployment",
        domain: :infrastructure,
        priority: :medium,
        estimated_hours: 1,
        dependencies: []
      }
    ]
  end

  defp quality_assurance_tasks do
    [
      %{
        name: "Write unit tests",
        domain: :qa,
        priority: :high,
        estimated_hours: 3,
        dependencies: []
      },
      %{
        name: "Write integration tests",
        domain: :qa,
        priority: :medium,
        estimated_hours: 2,
        dependencies: ["Write unit tests"]
      },
      %{
        name: "Perform code review",
        domain: :qa,
        priority: :high,
        estimated_hours: 1,
        dependencies: []
      }
    ]
  end

  defp assign_to_squads(tasks) do
    %{
      alpha_squad: assign_squad_tasks(tasks, :alpha),
      bravo_squad: assign_squad_tasks(tasks, :bravo),
      charlie_squad: assign_squad_tasks(tasks, :charlie),
      delta_squad: assign_squad_tasks(tasks, :delta),
      qa_team: assign_squad_tasks(tasks, :qa)
    }
  end

  defp assign_squad_tasks(tasks, :alpha) do
    # Alpha Squad: Storage & Database
    Enum.filter(tasks, &(&1.domain in [:storage, :backend]))
  end

  defp assign_squad_tasks(tasks, :bravo) do
    # Bravo Squad: Web & Frontend
    Enum.filter(tasks, &(&1.domain == :web))
  end

  defp assign_squad_tasks(tasks, :charlie) do
    # Charlie Squad: OSINT & Intelligence
    Enum.filter(tasks, &(&1.domain == :osint))
  end

  defp assign_squad_tasks(tasks, :delta) do
    # Delta Squad: Infrastructure & Specialized
    Enum.filter(tasks, &(&1.domain == :infrastructure))
  end

  defp assign_squad_tasks(tasks, :qa) do
    # QA Team: Quality Assurance
    Enum.filter(tasks, &(&1.domain == :qa))
  end

  defp create_execution_sequence(assignments) do
    # Phase 1: Core functionality (parallel)
    phase_1_tasks =
      (assignments.alpha_squad ++ assignments.bravo_squad ++ assignments.charlie_squad)
      |> Enum.filter(&(&1.priority == :high and Enum.empty?(&1.dependencies)))

    # Phase 2: Dependent tasks (after phase 1)
    phase_2_tasks =
      (assignments.alpha_squad ++ assignments.bravo_squad ++ assignments.charlie_squad)
      |> Enum.filter(&(not Enum.empty?(&1.dependencies)))

    # Phase 3: Infrastructure & QA (after phase 2)
    phase_3_tasks = assignments.delta_squad ++ assignments.qa_team

    [
      %{
        phase: 1,
        name: "Core Implementation",
        tasks: phase_1_tasks,
        execution: :parallel,
        estimated_duration_hours: calculate_parallel_duration(phase_1_tasks)
      },
      %{
        phase: 2,
        name: "Integration & Features",
        tasks: phase_2_tasks,
        execution: :parallel,
        estimated_duration_hours: calculate_parallel_duration(phase_2_tasks)
      },
      %{
        phase: 3,
        name: "Infrastructure & QA",
        tasks: phase_3_tasks,
        execution: :parallel,
        estimated_duration_hours: calculate_parallel_duration(phase_3_tasks)
      }
    ]
  end

  defp calculate_parallel_duration(tasks) do
    if Enum.empty?(tasks) do
      0
    else
      tasks
      |> Enum.map(& &1.estimated_hours)
      |> Enum.max()
    end
  end

  defp define_quality_gates(_sequence, risk_level) do
    base_gates = [
      %{
        name: "Phase 1 Complete",
        description: "All core implementations finished",
        after_phase: 1,
        checks: ["All tasks complete", "Code compiles", "Unit tests pass"]
      },
      %{
        name: "Phase 2 Complete",
        description: "Integration complete",
        after_phase: 2,
        checks: ["Integration tests pass", "No critical issues"]
      },
      %{
        name: "Final Validation",
        description: "Mission complete",
        after_phase: 3,
        checks: ["All tests pass", "Code review complete", "Documentation updated"]
      }
    ]

    if risk_level in [:high, :critical] do
      base_gates ++
        [
          %{
            name: "Security Review",
            description: "Security validation",
            after_phase: 2,
            checks: ["Security scan complete", "No vulnerabilities"]
          }
        ]
    else
      base_gates
    end
  end

  defp log_plan_summary(plan) do
    Logger.info("   Total Tasks: #{length(plan.tasks)}")
    Logger.info("   Alpha Squad: #{length(plan.assignments.alpha_squad)} tasks")
    Logger.info("   Bravo Squad: #{length(plan.assignments.bravo_squad)} tasks")
    Logger.info("   Charlie Squad: #{length(plan.assignments.charlie_squad)} tasks")
    Logger.info("   Delta Squad: #{length(plan.assignments.delta_squad)} tasks")
    Logger.info("   QA Team: #{length(plan.assignments.qa_team)} tasks")
    Logger.info("   Execution Phases: #{length(plan.sequence)}")
    Logger.info("   Quality Gates: #{length(plan.qa_gates)}")

    total_duration =
      plan.sequence
      |> Enum.map(& &1.estimated_duration_hours)
      |> Enum.sum()

    Logger.info("   Estimated Duration: #{total_duration} hours")
  end
end
