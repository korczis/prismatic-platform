defmodule Prismatic.Autoevolve.ObserverInterfaceTest do
  use ExUnit.Case, async: true

  alias Prismatic.Autoevolve.AutonomousEngine
  alias Prismatic.Autoevolve.ObserverInterface

  # Why rewritten (#2125 review): the earlier tests started the observer without :engine_pid,
  # which init/1 rejects with {:stop, :missing_engine_pid}, and called functions the module
  # does not define (activate_kill_switch, get_audit_log, get_current_issue,
  # subscribe_to_events), so the file could never pass and hid any new failure in it. These
  # drive the real API against a real engine whose gate run, issue scan and GitLab writeback
  # refuse, so no test spawns gates or reaches GitLab (#2088).
  defp start_engine do
    AutonomousEngine.start_link(
      name: :"observed_engine_#{:erlang.unique_integer()}",
      config: %{
        gitlab_config: %{token: "test", project_id: "test/project"},
        cycle_interval_ms: 1_000,
        timebox_minutes: 1
      },
      gate_runner: fn -> {:error, :gate_runs_are_stubbed_in_tests} end,
      issue_scanner: fn _gitlab_config -> {:error, :issue_scans_are_stubbed_in_tests} end,
      writeback: fn _context, _gitlab_config -> {:error, {:writebacks_are_stubbed, %{}}} end
    )
  end

  setup do
    {:ok, engine} = start_engine()

    {:ok, observer} =
      ObserverInterface.start_link(
        name: :"observer_#{:erlang.unique_integer()}",
        engine_pid: engine,
        dashboard_enabled: false
      )

    on_exit(fn ->
      for pid <- [observer, engine], Process.alive?(pid), do: GenServer.stop(pid)
    end)

    {:ok, observer: observer, engine: engine}
  end

  describe "start_link/1" do
    test "starts and subscribes to the engine", %{observer: observer, engine: engine} do
      assert Process.alive?(observer)
      assert %{observers_count: 1} = AutonomousEngine.get_status(engine)
    end

    test "refuses to start without an engine to observe" do
      Process.flag(:trap_exit, true)

      assert {:error, :missing_engine_pid} =
               ObserverInterface.start_link(
                 name: :"observer_no_engine_#{:erlang.unique_integer()}"
               )
    end
  end

  describe "get_dashboard_view/1" do
    test "reports the engine status, cycle progress and controls", %{observer: observer} do
      dashboard = ObserverInterface.get_dashboard_view(observer)

      assert %{
               current_status: %{
                 engine_status: :stopped,
                 current_cycle: 0,
                 last_quality_score: nil,
                 paused_by_observer: false
               },
               cycle_progress: %{total_cycles: 0, success_rate: +0.0},
               quality_trends: [],
               human_interventions: 0
             } = dashboard

      assert :start_evolution in dashboard.controls_available
    end

    # Regression (#2125 review): a completed cycle's event had no :cycle key, and the trend
    # builder read it with dot access, so the first dashboard after a successful cycle raised
    # KeyError and took the observer (and its kill switch) down. An unmeasured (nil) score is
    # not a trend point.
    test "builds quality trends from completed cycles without crashing", %{observer: observer} do
      send(
        observer,
        {AutonomousEngine, :cycle_completed, %{status: :success, quality_score_after: 87.5}}
      )

      send(
        observer,
        {AutonomousEngine, :cycle_completed,
         %{status: :success, quality_score_after: 91.0, cycle: 2}}
      )

      send(
        observer,
        {AutonomousEngine, :cycle_completed, %{status: :success, quality_score_after: nil}}
      )

      assert [
               %{quality_score: 87.5, cycle: nil},
               %{quality_score: 91.0, cycle: 2}
             ] = ObserverInterface.get_dashboard_view(observer).quality_trends

      assert Process.alive?(observer)
    end
  end

  describe "emergency_kill_switch/2" do
    test "stops the engine and records the intervention", %{observer: observer, engine: engine} do
      assert :ok = ObserverInterface.emergency_kill_switch(observer, "Test emergency")

      assert %{engine_status: :emergency_stopped, kill_switch_active: true} =
               AutonomousEngine.get_status(engine)

      assert %{human_interventions: 1} = ObserverInterface.get_dashboard_view(observer)
    end
  end

  describe "get_complete_audit_trail/1" do
    test "combines engine events with human interventions", %{observer: observer} do
      assert :ok = ObserverInterface.emergency_kill_switch(observer, "Audit test")

      audit = ObserverInterface.get_complete_audit_trail(observer)

      assert Enum.any?(audit.autonomous_engine_events, &(&1.event_type == :emergency_stop))

      assert [%{type: :emergency_kill_switch, reason: "Audit test"}] =
               audit.human_interventions
    end
  end

  describe "pause_evolution/2 and resume_evolution/1" do
    test "resume is refused unless the observer paused the engine", %{observer: observer} do
      assert {:error, :not_paused_by_observer} = ObserverInterface.resume_evolution(observer)

      assert :ok = ObserverInterface.pause_evolution(observer, "Test pause")

      assert %{current_status: %{paused_by_observer: true}} =
               ObserverInterface.get_dashboard_view(observer)
    end
  end

  # Regression (#2125): AutonomousEngine's config errors are typed terms, and the observer
  # interpolated the reason into its log line, so a rejected update raised
  # Protocol.UndefinedError and took the observer down instead of replying.
  describe "update_engine_config/2 with a rejected config" do
    test "replies with the engine's typed reason and keeps running", %{observer: observer} do
      assert {:error, :gitlab_token_required} =
               ObserverInterface.update_engine_config(observer, %{
                 gitlab_config: %{token: nil, project_id: "test/project"}
               })

      assert {:error, {:missing_config_fields, [:timebox_minutes]}} =
               ObserverInterface.update_engine_config(observer, %{timebox_minutes: nil})

      assert Process.alive?(observer)
    end
  end
end
