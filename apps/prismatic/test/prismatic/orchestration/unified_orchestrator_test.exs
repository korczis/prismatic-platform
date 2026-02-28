defmodule Prismatic.Orchestration.UnifiedOrchestratorTest do
  use ExUnit.Case, async: false

  alias Prismatic.Orchestration.UnifiedOrchestrator

  alias Prismatic.Orchestration.UnifiedOrchestrator.{
    MissionAnalyzer,
    CommandSelector,
    AgentDiscovery,
    StrategicPlanner,
    TacticalPlanner,
    ExecutionEngine,
    DashboardManager
  }

  describe "UnifiedOrchestrator.orchestrate/2" do
    setup do
      # Start orchestrator if not already running
      case GenServer.whereis(UnifiedOrchestrator) do
        nil -> start_supervised!(UnifiedOrchestrator)
        _pid -> :ok
      end

      :ok
    end

    test "orchestrates a simple single-domain mission" do
      description = "Implement basic storage interface"

      assert {:ok, mission_id} =
               UnifiedOrchestrator.orchestrate(description, user_id: "test-user")

      assert is_binary(mission_id)
      assert String.starts_with?(mission_id, "mission-")

      # Give it time to start processing
      :timer.sleep(100)

      # Verify mission was created
      assert {:ok, status} = UnifiedOrchestrator.get_mission_status(mission_id)
      assert status.mission_id == mission_id
      assert status.description == description
    end

    test "orchestrates a cross-domain mission" do
      description = "Implement OSINT investigation with web dashboard and analytics"

      assert {:ok, mission_id} =
               UnifiedOrchestrator.orchestrate(description,
                 user_id: "test-user",
                 priority: :high
               )

      # Verify mission created
      assert {:ok, status} = UnifiedOrchestrator.get_mission_status(mission_id)
      assert status.priority == :high
    end

    test "tracks mission status through phases" do
      description = "Simple test mission"

      assert {:ok, mission_id} = UnifiedOrchestrator.orchestrate(description)

      # Initial status
      assert {:ok, status} = UnifiedOrchestrator.get_mission_status(mission_id)
      assert status.phase in [:analysis, :strategic_planning, :tactical_planning]
    end

    test "lists active missions" do
      description1 = "Mission 1"
      description2 = "Mission 2"

      assert {:ok, _mission_id1} = UnifiedOrchestrator.orchestrate(description1)
      assert {:ok, _mission_id2} = UnifiedOrchestrator.orchestrate(description2)

      assert {:ok, missions} = UnifiedOrchestrator.list_missions()
      assert length(missions) >= 2
    end

    test "can cancel a mission" do
      description = "Cancellable mission"

      assert {:ok, mission_id} = UnifiedOrchestrator.orchestrate(description)

      assert :ok = UnifiedOrchestrator.cancel_mission(mission_id)

      assert {:ok, status} = UnifiedOrchestrator.get_mission_status(mission_id)
      assert status.phase == :failed
    end
  end

  describe "MissionAnalyzer.analyze/1" do
    test "analyzes single-domain mission" do
      description = "Implement storage adapter"

      assert {:ok, analysis} = MissionAnalyzer.analyze(description)
      assert analysis.scope == :single_domain
      assert :storage in analysis.domains
      assert is_list(analysis.required_capabilities)
      assert is_float(analysis.estimated_duration_hours)
    end

    test "analyzes cross-domain mission" do
      description = "Implement OSINT platform with web interface and analytics"

      assert {:ok, analysis} = MissionAnalyzer.analyze(description)
      assert analysis.scope == :cross_domain
      assert :osint in analysis.domains
      assert :web in analysis.domains
      assert :analytics in analysis.domains
    end

    test "analyzes platform-wide mission" do
      description = "Complete platform-wide infrastructure migration"

      assert {:ok, analysis} = MissionAnalyzer.analyze(description)
      assert analysis.scope == :platform_wide
    end

    test "assesses risk levels correctly" do
      critical_desc = "Critical security authentication system"
      assert {:ok, analysis} = MissionAnalyzer.analyze(critical_desc)
      assert analysis.risk_level == :critical

      high_desc = "Platform-wide architecture migration"
      assert {:ok, analysis} = MissionAnalyzer.analyze(high_desc)
      assert analysis.risk_level == :high

      medium_desc = "Optimize performance of queries"
      assert {:ok, analysis} = MissionAnalyzer.analyze(medium_desc)
      assert analysis.risk_level == :medium

      low_desc = "Add new feature to dashboard"
      assert {:ok, analysis} = MissionAnalyzer.analyze(low_desc)
      assert analysis.risk_level == :low
    end

    test "calculates complexity score" do
      simple_desc = "Add button to interface"
      assert {:ok, simple_analysis} = MissionAnalyzer.analyze(simple_desc)

      complex_desc = "Implement complete OSINT platform with multi-domain integration"
      assert {:ok, complex_analysis} = MissionAnalyzer.analyze(complex_desc)

      assert complex_analysis.complexity_score > simple_analysis.complexity_score
    end
  end

  describe "CommandSelector.select/1" do
    test "selects supreme command for platform-wide mission" do
      analysis = %{scope: :platform_wide, risk_level: :high, domains: [:storage, :web]}

      structure = CommandSelector.select(analysis)

      assert structure.supreme_command == "supreme-commander"
      assert structure.strategic_command == "strategic-command"
      assert structure.tactical_command == "tactical-command"
    end

    test "selects strategic command for cross-domain mission" do
      analysis = %{scope: :cross_domain, risk_level: :medium, domains: [:storage, :web]}

      structure = CommandSelector.select(analysis)

      assert structure.supreme_command == nil
      assert structure.strategic_command == "strategic-command"
      assert structure.tactical_command == "tactical-command"
    end

    test "selects only tactical command for single-domain mission" do
      analysis = %{scope: :single_domain, risk_level: :low, domains: [:storage]}

      structure = CommandSelector.select(analysis)

      assert structure.supreme_command == nil
      assert structure.strategic_command == nil
      assert structure.tactical_command == "tactical-command"
    end

    test "selects supreme command for critical risk" do
      analysis = %{scope: :single_domain, risk_level: :critical, domains: [:security]}

      structure = CommandSelector.select(analysis)

      assert structure.supreme_command == "supreme-commander"
    end
  end

  describe "AgentDiscovery.assemble_teams/2" do
    test "assembles teams for cross-domain mission" do
      command_structure = %{
        supreme_command: nil,
        strategic_command: "strategic-command",
        tactical_command: "tactical-command"
      }

      analysis = %{
        domains: [:storage, :web, :osint],
        scope: :cross_domain
      }

      teams = AgentDiscovery.assemble_teams(command_structure, analysis)

      assert teams.strategic_team != nil
      assert teams.strategic_team.commander == "strategic-command"
      assert is_list(teams.strategic_team.analysts)

      assert is_list(teams.tactical_teams.alpha_squad)
      assert is_list(teams.tactical_teams.bravo_squad)
      assert is_list(teams.tactical_teams.charlie_squad)

      assert teams.qa_team != nil
      assert is_list(teams.qa_team.reviewers)
    end

    test "does not assemble strategic team for single-domain mission" do
      command_structure = %{
        supreme_command: nil,
        strategic_command: nil,
        tactical_command: "tactical-command"
      }

      analysis = %{
        domains: [:storage],
        scope: :single_domain
      }

      teams = AgentDiscovery.assemble_teams(command_structure, analysis)

      assert teams.strategic_team == nil
      assert teams.tactical_teams != nil
      assert teams.qa_team != nil
    end
  end

  describe "StrategicPlanner.plan/1" do
    test "creates strategic plan" do
      analysis = %{
        scope: :cross_domain,
        domains: [:storage, :web],
        risk_level: :high,
        required_capabilities: ["real_time", "api"],
        estimated_duration_hours: 20.0,
        dependencies: ["database_schema"],
        complexity_score: 15.0
      }

      assert {:ok, plan} = StrategicPlanner.plan(analysis)

      assert plan.intelligence != nil
      assert plan.requirements != nil
      assert plan.solution != nil
      assert is_list(plan.risks)
      assert plan.ready_for_tactical == true
    end

    test "includes appropriate risk assessment for high-risk mission" do
      analysis = %{
        scope: :platform_wide,
        domains: [:storage],
        risk_level: :critical,
        required_capabilities: [],
        estimated_duration_hours: 10.0,
        dependencies: [],
        complexity_score: 10.0
      }

      assert {:ok, plan} = StrategicPlanner.plan(analysis)

      assert !Enum.empty?(plan.risks)
      assert Enum.any?(plan.risks, &(&1.type == :critical))
    end
  end

  describe "TacticalPlanner.plan/2" do
    test "creates tactical plan with task decomposition" do
      analysis = %{
        domains: [:storage, :web],
        scope: :cross_domain,
        risk_level: :medium
      }

      strategic_plan = %{
        intelligence: %{},
        requirements: %{},
        solution: %{},
        risks: []
      }

      assert {:ok, plan} = TacticalPlanner.plan(analysis, strategic_plan)

      assert is_list(plan.tasks)
      assert !Enum.empty?(plan.tasks)
      assert is_map(plan.assignments)
      assert is_list(plan.sequence)
      assert is_list(plan.qa_gates)
      assert plan.ready_for_execution == true
    end

    test "assigns tasks to appropriate squads" do
      analysis = %{
        domains: [:storage, :web, :osint],
        scope: :cross_domain,
        risk_level: :medium
      }

      strategic_plan = %{intelligence: %{}, requirements: %{}, solution: %{}, risks: []}

      assert {:ok, plan} = TacticalPlanner.plan(analysis, strategic_plan)

      # Alpha squad should have storage tasks
      assert !Enum.empty?(plan.assignments.alpha_squad)
      assert Enum.all?(plan.assignments.alpha_squad, &(&1.domain in [:storage, :backend]))

      # Bravo squad should have web tasks
      assert !Enum.empty?(plan.assignments.bravo_squad)
      assert Enum.all?(plan.assignments.bravo_squad, &(&1.domain == :web))

      # Charlie squad should have OSINT tasks
      assert !Enum.empty?(plan.assignments.charlie_squad)
      assert Enum.all?(plan.assignments.charlie_squad, &(&1.domain == :osint))
    end

    test "creates execution sequence with phases" do
      analysis = %{domains: [:storage], scope: :single_domain, risk_level: :low}
      strategic_plan = %{intelligence: %{}, requirements: %{}, solution: %{}, risks: []}

      assert {:ok, plan} = TacticalPlanner.plan(analysis, strategic_plan)

      assert !Enum.empty?(plan.sequence)
      assert Enum.all?(plan.sequence, &(&1.phase >= 1))
      assert Enum.all?(plan.sequence, &is_list(&1.tasks))
    end
  end

  describe "ExecutionEngine.execute/2" do
    test "executes mission successfully" do
      strategic_plan = %{
        intelligence: %{},
        requirements: %{},
        solution: %{},
        risks: []
      }

      tactical_plan = %{
        tasks: [
          %{
            id: "task-1",
            name: "Test task",
            domain: :storage,
            priority: :high,
            estimated_hours: 0.01,
            dependencies: []
          }
        ],
        assignments: %{
          alpha_squad: [],
          bravo_squad: [],
          charlie_squad: [],
          delta_squad: [],
          qa_team: []
        },
        sequence: [
          %{
            phase: 1,
            name: "Test Phase",
            tasks: [
              %{
                id: "task-1",
                name: "Test task",
                domain: :storage,
                priority: :high,
                estimated_hours: 0.01,
                dependencies: []
              }
            ],
            execution: :parallel,
            estimated_duration_hours: 0.01
          }
        ],
        qa_gates: [
          %{
            name: "Test Gate",
            description: "Test validation",
            after_phase: 1,
            checks: ["All tasks complete"]
          }
        ]
      }

      assert {:ok, result} = ExecutionEngine.execute(strategic_plan, tactical_plan)

      assert is_list(result.phases)
      assert is_list(result.quality_gates)
      assert is_integer(result.total_duration_ms)
      assert is_boolean(result.success)
    end
  end

  describe "DashboardManager.build/1" do
    test "builds comprehensive dashboard" do
      mission = %{
        mission_id: "test-mission",
        description: "Test mission",
        phase: :execution,
        strategic_plan: %{
          intelligence: %{},
          requirements: %{},
          solution: %{},
          risks: []
        },
        tactical_plan: %{
          tasks: [%{id: "task-1"}],
          sequence: [%{phase: 1}],
          qa_gates: [%{name: "gate-1"}],
          assignments: %{
            alpha_squad: [],
            bravo_squad: [],
            charlie_squad: [],
            delta_squad: [],
            qa_team: []
          }
        },
        execution_state: nil,
        started_at: DateTime.utc_now()
      }

      dashboard = DashboardManager.build(mission)

      assert dashboard.mission_id == "test-mission"
      assert is_number(dashboard.overall_progress)
      assert dashboard.phase == :execution
      assert is_map(dashboard.strategic)
      assert is_map(dashboard.tactical)
      assert is_map(dashboard.execution)
      assert is_map(dashboard.timeline)
      assert is_map(dashboard.health)
    end
  end
end
