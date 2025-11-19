defmodule Prismatic.OsintMvp.TripleTrackCoordinatorTest do
  use ExUnit.Case, async: false

  alias Prismatic.OsintMvp.TripleTrackCoordinator
  alias Prismatic.MCP.Blackboard

  setup do
    # Start Blackboard if not already started
    case GenServer.whereis(Blackboard) do
      nil -> start_supervised!(Blackboard)
      _pid -> :ok
    end

    # Start coordinator
    start_supervised!(TripleTrackCoordinator)

    # Initialize mission with test start date
    start_date = ~D[2025-11-19]
    :ok = TripleTrackCoordinator.initialize_mission(start_date)

    {:ok, start_date: start_date}
  end

  describe "mission initialization" do
    test "initializes mission with start date", %{start_date: start_date} do
      {:ok, timeline} = TripleTrackCoordinator.get_mission_timeline()

      assert timeline.start_date == Date.to_iso8601(start_date)
      assert timeline.duration_days == 21
      assert length(timeline.phases) == 4
      assert length(timeline.gates) == 4
    end

    test "creates master coordination namespace" do
      {:ok, state} = TripleTrackCoordinator.get_coordination_state()

      assert state.mission.mission_name == "OSINT MVP Triple-Track"
      assert state.mission.status == :active
      assert state.mission.squads == ["alpha", "bravo", "delta"]
    end

    test "initializes all squad namespaces" do
      {:ok, all_progress} = TripleTrackCoordinator.get_all_progress()

      assert Map.has_key?(all_progress, :alpha)
      assert Map.has_key?(all_progress, :bravo)
      assert Map.has_key?(all_progress, :delta)
    end

    test "initializes all quality gates" do
      gate_statuses =
        for gate_num <- 1..4 do
          {:ok, gate} = TripleTrackCoordinator.check_gate_status(gate_num)
          gate
        end

      assert length(gate_statuses) == 4
      assert Enum.all?(gate_statuses, &(&1.status == :pending))
    end
  end

  describe "squad progress reporting" do
    test "reports alpha squad progress" do
      progress_data = %{
        phase: 1,
        day: 8,
        progress: 15,
        current_task: "Pattern Recognition Engine - Signal Analysis",
        deliverables: ["Pattern schema POC"],
        blockers: [],
        next_checkpoint: "2025-11-24 EOD"
      }

      assert :ok = TripleTrackCoordinator.report_progress("alpha", progress_data)

      {:ok, alpha_progress} = TripleTrackCoordinator.get_squad_progress("alpha")

      assert alpha_progress.squad == "alpha"
      assert alpha_progress.phase == 1
      assert alpha_progress.progress == 15
      assert alpha_progress.current_task == "Pattern Recognition Engine - Signal Analysis"
    end

    test "reports bravo squad progress" do
      progress_data = %{
        phase: 1,
        day: 8,
        progress: 10,
        current_task: "Dashboard wireframe design",
        deliverables: [],
        blockers: ["Waiting for pattern recognition APIs"],
        next_checkpoint: "2025-11-25"
      }

      assert :ok = TripleTrackCoordinator.report_progress("bravo", progress_data)

      {:ok, bravo_progress} = TripleTrackCoordinator.get_squad_progress("bravo")

      assert bravo_progress.squad == "bravo"
      assert bravo_progress.blockers == ["Waiting for pattern recognition APIs"]
    end

    test "reports delta squad progress" do
      progress_data = %{
        phase: 1,
        day: 5,
        progress: 23,
        current_task: "Eliminating typespec violations",
        deliverables: ["150 warnings eliminated"],
        blockers: [],
        next_checkpoint: "Gate 1 - Day 5"
      }

      assert :ok = TripleTrackCoordinator.report_progress("delta", progress_data)

      {:ok, delta_progress} = TripleTrackCoordinator.get_squad_progress("delta")

      assert delta_progress.squad == "delta"
      assert delta_progress.progress == 23
    end

    test "retrieves all squad progress" do
      # Report progress for all squads
      TripleTrackCoordinator.report_progress("alpha", %{phase: 1, day: 8, progress: 15})
      TripleTrackCoordinator.report_progress("bravo", %{phase: 1, day: 8, progress: 10})
      TripleTrackCoordinator.report_progress("delta", %{phase: 1, day: 5, progress: 23})

      {:ok, all_progress} = TripleTrackCoordinator.get_all_progress()

      assert all_progress.alpha.progress == 15
      assert all_progress.bravo.progress == 10
      assert all_progress.delta.progress == 23
    end
  end

  describe "quality gate management" do
    test "updates gate status" do
      gate_data = %{
        status: :approaching,
        criteria: [
          %{squad: "alpha", requirement: "Pattern POC", status: :in_progress},
          %{squad: "bravo", requirement: "Dashboard wireframes", status: :pending},
          %{squad: "delta", requirement: "150 warnings eliminated", status: :ahead}
        ]
      }

      assert :ok = TripleTrackCoordinator.update_gate_status(1, gate_data)

      {:ok, gate_status} = TripleTrackCoordinator.check_gate_status(1)

      assert gate_status.status == :approaching
      assert length(gate_status.criteria) == 3
    end

    test "tracks multiple gate statuses independently" do
      TripleTrackCoordinator.update_gate_status(1, %{status: :passed})
      TripleTrackCoordinator.update_gate_status(2, %{status: :approaching})

      {:ok, gate1} = TripleTrackCoordinator.check_gate_status(1)
      {:ok, gate2} = TripleTrackCoordinator.check_gate_status(2)

      assert gate1.status == :passed
      assert gate2.status == :approaching
    end

    test "retrieves all gate statuses in coordination state" do
      TripleTrackCoordinator.update_gate_status(1, %{status: :passed})
      TripleTrackCoordinator.update_gate_status(2, %{status: :approaching})

      {:ok, state} = TripleTrackCoordinator.get_coordination_state()

      assert length(state.gates) == 4
      assert Enum.any?(state.gates, &(&1.gate == 1 and &1.status == :passed))
      assert Enum.any?(state.gates, &(&1.gate == 2 and &1.status == :approaching))
    end
  end

  describe "cross-squad dependency tracking" do
    test "reports dependency from alpha to bravo" do
      dependency = %{
        from_squad: "alpha",
        to_squad: "bravo",
        dependency: "Pattern recognition data APIs",
        required_by: "2025-11-30",
        description: "Alpha pattern data → Bravo visualization"
      }

      assert :ok = TripleTrackCoordinator.report_dependency(dependency)

      {:ok, dependencies} = TripleTrackCoordinator.list_dependencies()

      assert length(dependencies) > 0

      assert Enum.any?(dependencies, fn dep ->
               dep.from_squad == "alpha" and dep.to_squad == "bravo"
             end)
    end

    test "tracks dependency status updates" do
      dependency1 = %{
        from_squad: "alpha",
        to_squad: "bravo",
        dependency: "API endpoint",
        status: "pending"
      }

      dependency2 = %{
        from_squad: "bravo",
        to_squad: "alpha",
        dependency: "UI feedback",
        status: "completed"
      }

      TripleTrackCoordinator.report_dependency(dependency1)
      TripleTrackCoordinator.report_dependency(dependency2)

      {:ok, dependencies} = TripleTrackCoordinator.list_dependencies()

      # Should have at least 2 dependencies (may have more from previous tests)
      assert length(dependencies) >= 2
      assert Enum.any?(dependencies, &(&1.status == "pending"))
      assert Enum.any?(dependencies, &(&1.status == "completed"))
    end

    test "includes dependencies in coordination state" do
      dependency = %{
        from_squad: "delta",
        to_squad: "alpha",
        dependency: "Quality fixes for pattern recognition"
      }

      TripleTrackCoordinator.report_dependency(dependency)

      {:ok, state} = TripleTrackCoordinator.get_coordination_state()

      assert length(state.dependencies) > 0
      assert Enum.any?(state.dependencies, &(&1.from_squad == "delta"))
    end
  end

  describe "mission timeline" do
    test "provides correct phase information", %{start_date: start_date} do
      {:ok, timeline} = TripleTrackCoordinator.get_mission_timeline()

      assert timeline.duration_days == 21

      phase1 = Enum.find(timeline.phases, &(&1.phase == 1))
      assert phase1.name == "Foundation (M1-M4)"
      assert phase1.days == "1-7"
      assert phase1.start_date == Date.to_iso8601(start_date)

      phase2 = Enum.find(timeline.phases, &(&1.phase == 2))
      assert phase2.name == "Parallel Tracks (M5+M6)"
      assert phase2.days == "8-14"
    end

    test "includes gate schedule" do
      {:ok, timeline} = TripleTrackCoordinator.get_mission_timeline()

      gate1 = Enum.find(timeline.gates, &(&1.gate == 1))
      assert gate1.day == 5
      assert gate1.name == "Foundation Integration"

      gate4 = Enum.find(timeline.gates, &(&1.gate == 4))
      assert gate4.day == 18
      assert gate4.name == "Production Readiness"
    end
  end

  describe "coordination state" do
    test "provides complete mission overview" do
      # Set up some state
      TripleTrackCoordinator.report_progress("alpha", %{phase: 1, progress: 25})
      TripleTrackCoordinator.update_gate_status(1, %{status: :approaching})

      TripleTrackCoordinator.report_dependency(%{
        from_squad: "alpha",
        to_squad: "bravo",
        dependency: "Test dependency"
      })

      {:ok, state} = TripleTrackCoordinator.get_coordination_state()

      # Verify all components present
      assert state.mission.mission_name == "OSINT MVP Triple-Track"
      assert Map.has_key?(state.progress, :alpha)
      assert Map.has_key?(state.progress, :bravo)
      assert Map.has_key?(state.progress, :delta)
      assert length(state.gates) == 4
      assert length(state.dependencies) > 0
      assert Map.has_key?(state, :retrieved_at)
    end

    test "reflects real-time updates" do
      {:ok, state1} = TripleTrackCoordinator.get_coordination_state()

      # Make update
      TripleTrackCoordinator.report_progress("alpha", %{phase: 1, progress: 50})

      {:ok, state2} = TripleTrackCoordinator.get_coordination_state()

      # Verify update reflected
      assert state2.progress.alpha.progress == 50
      refute state1.retrieved_at == state2.retrieved_at
    end
  end

  describe "performance and concurrency" do
    test "handles concurrent progress updates" do
      tasks =
        for squad <- ["alpha", "bravo", "delta"] do
          Task.async(fn ->
            for i <- 1..10 do
              TripleTrackCoordinator.report_progress(squad, %{
                phase: 1,
                progress: i * 10
              })
            end
          end)
        end

      Task.await_many(tasks, 5000)

      {:ok, all_progress} = TripleTrackCoordinator.get_all_progress()

      # All squads should have progress reported
      assert Map.has_key?(all_progress, :alpha)
      assert Map.has_key?(all_progress, :bravo)
      assert Map.has_key?(all_progress, :delta)
    end

    test "handles rapid dependency reports" do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            TripleTrackCoordinator.report_dependency(%{
              from_squad: "alpha",
              to_squad: "bravo",
              dependency: "Dependency #{i}"
            })
          end)
        end

      Task.await_many(tasks, 5000)

      {:ok, dependencies} = TripleTrackCoordinator.list_dependencies()

      assert length(dependencies) >= 20
    end
  end

  describe "error handling" do
    test "handles missing gate gracefully" do
      result = TripleTrackCoordinator.check_gate_status(999)

      # Should return error for non-existent gate
      assert match?({:error, _}, result)
    end

    test "handles invalid squad name" do
      result = TripleTrackCoordinator.get_squad_progress("invalid_squad")

      # Should handle gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end
end
