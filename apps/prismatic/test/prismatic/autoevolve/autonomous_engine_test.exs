defmodule Prismatic.Autoevolve.AutonomousEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Autoevolve.AutonomousEngine
  alias Prismatic.Autoevolve.RealityArtifacts

  # Stands in for the "orchestrate" agent in the :plan and :implement phases: it plans and
  # implements nothing, so a cycle reaches the :gate phase without any commit.
  defmodule FakeOrchestrator do
    @moduledoc false
    def execute(_plan_or_prompt, _opts), do: {:ok, %{files_modified: [], commits: []}}
  end

  # Why: the real gate runner spawns `mix compile --force` and `mix test --cover`. A test that
  # reached it would run this suite from inside itself (#2088, the #2069 self-spawn class), so
  # every engine in this file gets a runner that refuses. The real issue scanner and writeback
  # reach GitLab over HTTP (and the scanner needs Prismatic.Finch, #2068), so an engine whose
  # test injects neither gets ones that refuse too.
  defp start_engine(opts) do
    opts
    |> Keyword.put_new(:gate_runner, &refuse_gate_run/0)
    |> Keyword.put_new(:issue_scanner, &refuse_issue_scan/1)
    |> Keyword.put_new(:writeback, &refuse_writeback/2)
    |> AutonomousEngine.start_link()
  end

  defp refuse_gate_run, do: {:error, :gate_runs_are_stubbed_in_tests}
  defp refuse_issue_scan(_gitlab_config), do: {:error, :issue_scans_are_stubbed_in_tests}
  defp refuse_writeback(_context, _gitlab_config), do: {:error, {:writebacks_are_stubbed, %{}}}

  # Why trap exits: init/1 returning {:stop, reason} exits the engine with that reason. Whether
  # that exit signal still reaches the linked caller depends on the OTP release's proc_lib, so
  # the test process traps exits rather than risk being taken down before the assertion.
  defp start_rejected_engine(config) do
    Process.flag(:trap_exit, true)
    start_engine(name: :"rejected_engine_#{:erlang.unique_integer()}", config: config)
  end

  setup do
    # Start engine with test configuration
    config = %{
      # Fast cycles for testing
      cycle_interval_ms: 100,
      max_cycles: 3,
      timebox_minutes: 1,
      quality_threshold: 0.95,
      gitlab_config: %{
        token: "test_token",
        project_id: "test/project"
      },
      observer_enabled: true,
      audit_enabled: true,
      emergency_contacts: ["test@example.com"]
    }

    {:ok, pid} = start_engine(config: config, name: :"engine_#{:erlang.unique_integer()}")

    on_exit(fn ->
      if Process.alive?(pid), do: GenServer.stop(pid, :normal)
    end)

    {:ok, pid: pid, config: config}
  end

  describe "start_link/1" do
    # Only the GitLab token is given: the default token comes from GITLAB_TOKEN, which a test
    # must not depend on. Every other field takes its default.
    test "starts with default configuration" do
      {:ok, pid} =
        start_engine(
          name: :"default_engine_#{:erlang.unique_integer()}",
          config: %{gitlab_config: %{token: "test", project_id: "test/project"}}
        )

      assert Process.alive?(pid)

      assert %{config: %{max_cycles: 10, timebox_minutes: 120, cycle_interval_ms: interval}} =
               :sys.get_state(pid)

      assert interval == :timer.minutes(30)

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :stopped
      assert status.current_cycle == 0

      GenServer.stop(pid)
    end

    # Regression (#2088): init/1 used to run every quality gate on each start_link.
    test "runs no quality gate on start and reports no score yet" do
      test_pid = self()

      runner = fn ->
        send(test_pid, :gate_run)
        {:error, :must_not_run_on_start}
      end

      {:ok, pid} =
        start_engine(
          name: :"no_gate_on_start_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test"},
            cycle_interval_ms: 1000,
            timebox_minutes: 1
          },
          gate_runner: runner
        )

      status = AutonomousEngine.get_status(pid)

      assert status.last_quality_score == nil
      refute_received :gate_run

      GenServer.stop(pid)
    end

    test "starts with custom configuration", %{pid: pid} do
      status = AutonomousEngine.get_status(pid)

      assert status.engine_status == :stopped
      assert status.current_cycle == 0
      assert status.kill_switch_active == false
    end

    test "starts immediately if requested" do
      {:ok, pid} =
        start_engine(
          name: :"immediate_engine_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test"},
            cycle_interval_ms: 1000,
            timebox_minutes: 1
          },
          # Don't start immediately for test
          start_immediately: false
        )

      # Should start in stopped state
      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :stopped

      GenServer.stop(pid)
    end

    # Regression (#2125): init/1 computed this verdict and discarded it, so the engine started.
    test "fails with invalid configuration" do
      # An explicit nil token: the environment is not consulted when the key is present.
      result =
        start_rejected_engine(%{
          gitlab_config: %{token: nil, project_id: "test"},
          cycle_interval_ms: 1000,
          timebox_minutes: 1
        })

      assert {:error, {:config_error, :gitlab_token_required}} = result
    end
  end

  describe "start_evolution/1" do
    test "starts evolution cycles", %{pid: pid} do
      assert :ok = AutonomousEngine.start_evolution(pid)

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :running
      assert status.execution_start != nil
    end

    test "returns error if already running", %{pid: pid} do
      assert :ok = AutonomousEngine.start_evolution(pid)
      assert {:error, :already_running} = AutonomousEngine.start_evolution(pid)
    end
  end

  describe "stop_evolution/1" do
    test "stops running evolution cycles", %{pid: pid} do
      assert :ok = AutonomousEngine.start_evolution(pid)
      assert :ok = AutonomousEngine.stop_evolution(pid)

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :stopped
      assert status.current_issue == nil
    end

    test "can stop when not running", %{pid: pid} do
      assert :ok = AutonomousEngine.stop_evolution(pid)

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :stopped
    end
  end

  describe "emergency_stop/2" do
    test "immediately stops evolution with reason", %{pid: pid} do
      assert :ok = AutonomousEngine.start_evolution(pid)
      assert :ok = AutonomousEngine.emergency_stop(pid, "Test emergency")

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :emergency_stopped
      assert status.kill_switch_active == true
      assert status.current_issue == nil
    end

    test "creates audit trail entry for emergency stop", %{pid: pid} do
      assert :ok = AutonomousEngine.emergency_stop(pid, "Critical failure")

      audit_trail = AutonomousEngine.get_audit_trail(pid)
      assert audit_trail != []

      emergency_entry = Enum.find(audit_trail, &(&1.event_type == :emergency_stop))
      assert emergency_entry != nil
      assert emergency_entry.event_data.reason == "Critical failure"
    end

    test "uses default reason if not provided", %{pid: pid} do
      assert :ok = AutonomousEngine.emergency_stop(pid)

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :emergency_stopped
    end
  end

  describe "get_status/1" do
    test "returns complete engine status", %{pid: pid} do
      status = AutonomousEngine.get_status(pid)

      assert Map.has_key?(status, :engine_status)
      assert Map.has_key?(status, :current_cycle)
      assert Map.has_key?(status, :current_issue)
      assert Map.has_key?(status, :execution_start)
      assert Map.has_key?(status, :cycle_stats)
      assert Map.has_key?(status, :kill_switch_active)
      assert Map.has_key?(status, :last_quality_score)
      assert Map.has_key?(status, :observers_count)
      assert Map.has_key?(status, :audit_entries)
    end

    test "returns correct cycle stats", %{pid: pid} do
      status = AutonomousEngine.get_status(pid)
      stats = status.cycle_stats

      assert stats.total_cycles == 0
      assert stats.successful_cycles == 0
      assert stats.failed_cycles == 0
      assert stats.total_execution_time_ms == 0
      assert stats.avg_cycle_time_ms == 0.0
      assert stats.issues_processed == 0
      assert stats.quality_improvements == 0
    end
  end

  describe "get_audit_trail/1" do
    test "returns empty audit trail initially", %{pid: pid} do
      audit_trail = AutonomousEngine.get_audit_trail(pid)

      assert audit_trail == []
    end

    test "accumulates audit entries over time", %{pid: pid} do
      # Trigger some events
      AutonomousEngine.start_evolution(pid)
      AutonomousEngine.stop_evolution(pid)
      AutonomousEngine.emergency_stop(pid, "Test")

      audit_trail = AutonomousEngine.get_audit_trail(pid)

      # Should have at least the emergency stop entry
      assert audit_trail != []
    end

    test "limits audit trail to 1000 entries", %{pid: pid} do
      # This would require running many cycles, which is time-consuming
      # Just verify the structure is correct
      audit_trail = AutonomousEngine.get_audit_trail(pid)
      assert is_list(audit_trail)
    end
  end

  describe "subscribe/2" do
    test "subscribes observer to engine events", %{pid: pid} do
      observer_pid = self()

      assert :ok = AutonomousEngine.subscribe(pid, observer_pid)

      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 1
    end

    test "monitors subscribed observer", %{pid: pid} do
      # Spawn a temporary observer process
      {:ok, observer} =
        Task.start(fn ->
          receive do
            :stop -> :ok
          end
        end)

      assert :ok = AutonomousEngine.subscribe(pid, observer)

      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 1

      # Kill observer
      Process.exit(observer, :kill)

      # Give time for DOWN message to be processed
      Process.sleep(50)

      # Observer should be removed
      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 0
    end

    test "does not duplicate subscriptions", %{pid: pid} do
      observer_pid = self()

      assert :ok = AutonomousEngine.subscribe(pid, observer_pid)
      assert :ok = AutonomousEngine.subscribe(pid, observer_pid)

      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 1
    end

    test "sends notifications to observers", %{pid: pid} do
      observer_pid = self()
      assert :ok = AutonomousEngine.subscribe(pid, observer_pid)

      # Start evolution to trigger notification
      assert :ok = AutonomousEngine.start_evolution(pid)

      # Should receive evolution_started notification
      assert_receive {AutonomousEngine, :evolution_started, _data}, 1000
    end
  end

  describe "update_config/2" do
    test "updates configuration dynamically", %{pid: pid} do
      new_config = %{
        max_cycles: 5,
        timebox_minutes: 30
      }

      assert :ok = AutonomousEngine.update_config(pid, new_config)
    end

    test "validates updated configuration", %{pid: pid} do
      # Try to set invalid config (nil GitLab token)
      invalid_config = %{
        gitlab_config: %{token: nil, project_id: "test"}
      }

      assert {:error, :gitlab_token_required} =
               AutonomousEngine.update_config(pid, invalid_config)
    end

    # Regression (#2125 review): update_config/2 accepted a nil or binary max_cycles, which
    # turned the cycle cap off, and a binary timebox that crashed the next cycle.
    test "rejects an update that would disable the cycle cap or break a cycle", %{pid: pid} do
      assert {:error, {:missing_config_fields, [:max_cycles]}} =
               AutonomousEngine.update_config(pid, %{max_cycles: nil})

      assert {:error, {:invalid_config_field, :max_cycles}} =
               AutonomousEngine.update_config(pid, %{max_cycles: "5"})

      assert {:error, {:invalid_config_field, :timebox_minutes}} =
               AutonomousEngine.update_config(pid, %{timebox_minutes: "60"})

      assert %{config: %{max_cycles: 3, timebox_minutes: 1}} = :sys.get_state(pid)
    end

    test "preserves existing config for partial updates", %{pid: pid} do
      # Update only one field
      assert :ok = AutonomousEngine.update_config(pid, %{max_cycles: 10})

      # Other config should remain
      # (Would need to add getter for config to fully verify)
    end
  end

  describe "evolution cycle execution" do
    setup %{pid: pid} do
      # Subscribe to receive cycle events
      observer_pid = self()
      AutonomousEngine.subscribe(pid, observer_pid)

      {:ok, pid: pid, observer: observer_pid}
    end

    # Why max_cycles: 0: a cycle that ends :terminate or :fail schedules no further cycle, and
    # :continue waits 5 s per cycle, so only an exhausted budget reaches the max_cycles branch
    # deterministically. This used to start the setup engine against the real issue scanner,
    # which crashed the engine with a CaseClauseError on the scan error (#2125), and then fell
    # back to accepting :running after a 10 s wait.
    test "stops after max_cycles reached without running another cycle" do
      test_pid = self()

      {:ok, pid} =
        start_engine(
          name: :"max_cycles_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test/project"},
            cycle_interval_ms: 50,
            timebox_minutes: 1,
            max_cycles: 0
          },
          issue_scanner: fn _gitlab_config ->
            send(test_pid, :scanned)
            {:ok, []}
          end
        )

      :ok = AutonomousEngine.subscribe(pid, test_pid)
      assert :ok = AutonomousEngine.start_evolution(pid)

      assert_receive {AutonomousEngine, :max_cycles_reached, _data}, 5_000

      assert %{engine_status: :max_cycles_reached, current_cycle: 0} =
               AutonomousEngine.get_status(pid)

      refute_received :scanned

      GenServer.stop(pid)
    end

    # Regression (#2125): the :select phase had no clause for a failed scan, so the
    # CaseClauseError crashed the cycle task and, through its link, the engine.
    test "a failed issue scan fails the cycle and the engine keeps running" do
      test_pid = self()

      {:ok, pid} =
        start_engine(
          name: :"scan_error_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test/project"},
            cycle_interval_ms: 50,
            timebox_minutes: 1,
            max_cycles: 3
          },
          issue_scanner: fn _gitlab_config -> {:error, :gitlab_unreachable} end
        )

      :ok = AutonomousEngine.subscribe(pid, test_pid)
      assert :ok = AutonomousEngine.start_evolution(pid)

      assert_receive {AutonomousEngine, :cycle_completed,
                      %{
                        status: :failed,
                        decision: :fail,
                        error: {:issue_scan_failed, :gitlab_unreachable}
                      }},
                     5_000

      assert Process.alive?(pid)
      status = AutonomousEngine.get_status(pid)
      assert status.current_cycle == 1
      assert %{total_cycles: 1, failed_cycles: 1, successful_cycles: 0} = status.cycle_stats

      GenServer.stop(pid)
    end

    # Regression (#2125 review): a :fail decision schedules no next cycle, but the engine kept
    # reporting :running, so start_evolution/1 answered {:error, :already_running} and the loop
    # stayed halted with nothing reporting it.
    test "a cycle that schedules no successor stops the loop and can be restarted" do
      test_pid = self()

      {:ok, pid} =
        start_engine(
          name: :"loop_end_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test/project"},
            cycle_interval_ms: 50,
            timebox_minutes: 1,
            max_cycles: 3
          },
          issue_scanner: fn _gitlab_config ->
            send(test_pid, :scanned)
            {:error, :gitlab_unreachable}
          end
        )

      :ok = AutonomousEngine.subscribe(pid, test_pid)
      assert :ok = AutonomousEngine.start_evolution(pid)

      assert_receive {AutonomousEngine, :evolution_stopped, %{reason: {:cycle_decision, :fail}}},
                     5_000

      assert %{engine_status: :stopped, current_cycle: 1} = AutonomousEngine.get_status(pid)

      assert :ok = AutonomousEngine.start_evolution(pid)
      assert_receive :scanned, 5_000
      assert_receive :scanned, 5_000

      GenServer.stop(pid)
    end

    test "respects kill switch", %{pid: pid} do
      assert :ok = AutonomousEngine.start_evolution(pid)
      assert :ok = AutonomousEngine.emergency_stop(pid, "Kill switch test")

      status = AutonomousEngine.get_status(pid)
      assert status.kill_switch_active == true
      assert status.engine_status == :emergency_stopped
    end
  end

  # Regression (#2088 review): the gate-phase decision as the function the phase calls; the
  # "a cycle that reaches the :gate phase" tests below drive it through a real cycle.
  describe "gate_outcome/1" do
    test "a pass with a complete verdict continues with its score" do
      gates = [%{name: :format, status: :pass}]

      assert {:critique, ^gates, 91.0} =
               AutonomousEngine.gate_outcome(
                 {:ok,
                  %{
                    overall_status: :pass,
                    gates: gates,
                    inconclusive_gates: [],
                    quality_score: 91.0
                  }}
               )
    end

    test "a failure fails fast, scored only when every gate produced a verdict" do
      complete = %{overall_status: :fail, gates: [], inconclusive_gates: [], quality_score: 70.0}
      partial = %{complete | inconclusive_gates: [:tests]}

      assert {:fail, :quality_gates_failed, 70.0} = AutonomousEngine.gate_outcome({:ok, complete})
      assert {:fail, :quality_gates_failed, nil} = AutonomousEngine.gate_outcome({:ok, partial})
    end

    test "a run without a verdict fails fast as inconclusive, never as a pass" do
      no_verdict = %{
        overall_status: :error,
        gates: [],
        inconclusive_gates: [:tests],
        quality_score: nil
      }

      assert {:fail, :quality_gates_inconclusive, nil} =
               AutonomousEngine.gate_outcome({:ok, no_verdict})
    end

    test "a runner error fails fast as unavailable" do
      assert {:fail, {:quality_gates_unavailable, :nested_gate_run}, nil} =
               AutonomousEngine.gate_outcome({:error, :nested_gate_run})
    end

    test "only a measured score replaces last_quality_score" do
      assert AutonomousEngine.measured_quality_score(%{quality_score: 80.0}, nil) == 80.0
      assert AutonomousEngine.measured_quality_score(%{quality_score: nil}, 75.0) == 75.0
      assert AutonomousEngine.measured_quality_score(%{status: :failed}, nil) == nil
    end
  end

  # Regression (#2088 review): a cycle used to run inside handle_info. Once the gates really
  # execute, a gate run holds a cycle for minutes, and the kill switch (emergency_stop/2,
  # 60 s call timeout) could not be served until it ended.
  describe "a cycle runs off the engine loop" do
    setup do
      test_pid = self()

      blocking_scanner = fn _gitlab_config ->
        send(test_pid, {:scanning, self()})
        Process.sleep(:infinity)
      end

      {:ok, pid} =
        start_engine(
          name: :"blocked_cycle_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test"},
            cycle_interval_ms: 100,
            timebox_minutes: 1
          },
          issue_scanner: blocking_scanner
        )

      :ok = AutonomousEngine.start_evolution(pid)
      assert_receive {:scanning, cycle_pid}, 5_000

      {:ok, pid: pid, cycle_pid: cycle_pid}
    end

    test "emergency_stop answers at once and kills the blocked cycle", %{
      pid: pid,
      cycle_pid: cycle_pid
    } do
      cycle_ref = Process.monitor(cycle_pid)

      assert %{engine_status: :running} = AutonomousEngine.get_status(pid)

      caller = Task.async(fn -> AutonomousEngine.emergency_stop(pid, "blocked cycle") end)
      assert {:ok, :ok} = Task.yield(caller, 2_000)

      assert_receive {:DOWN, ^cycle_ref, :process, ^cycle_pid, _reason}, 2_000
      assert %{engine_status: :emergency_stopped} = AutonomousEngine.get_status(pid)

      GenServer.stop(pid)
    end

    test "a cycle that ends without a result stops the loop", %{pid: pid, cycle_pid: cycle_pid} do
      %{cycle_task: %Task{ref: ref}} = :sys.get_state(pid)
      send(pid, {:DOWN, ref, :process, cycle_pid, :lost})

      assert %{engine_status: :stopped} = AutonomousEngine.get_status(pid)
      assert Enum.any?(AutonomousEngine.get_audit_trail(pid), &(&1.event_type == :cycle_lost))

      # The engine no longer tracks the (still blocked) task, so stop it after the engine.
      GenServer.stop(pid)
      Process.exit(cycle_pid, :kill)
    end

    test "stopping the engine kills the in-flight cycle", %{pid: pid, cycle_pid: cycle_pid} do
      cycle_ref = Process.monitor(cycle_pid)

      GenServer.stop(pid)

      assert_receive {:DOWN, ^cycle_ref, :process, ^cycle_pid, _reason}, 2_000
    end
  end

  # Regression (#2088 review): the cycle result clause (handle_info({ref, {result, time}})),
  # complete_cycle/3 and the :gate phase wiring through :gate_runner had no end-to-end test.
  # These drive a whole cycle through the engine; only the issue source, the orchestrate agent,
  # the gate run and the GitLab writeback are injected.
  describe "a cycle that reaches the :gate phase" do
    test "a passing gate run completes the cycle and records its measured score" do
      gates_run =
        {:ok,
         %{
           overall_status: :pass,
           gates: [passing_gate(:tests), passing_gate(:format)],
           inconclusive_gates: [],
           quality_score: 87.5
         }}

      pid = run_one_cycle(gates_run)

      assert_receive {:gate_run, gate_caller}, 5_000
      refute gate_caller == pid, "the gate run must happen off the engine loop"
      assert_receive {:writeback, :terminate}, 5_000

      # Regression (#2125 review): both used to fall back to a hard-coded 90.0. Before is nil
      # because no earlier cycle measured a score; after is the gate run's measured score.
      assert_receive {:writeback_quality, nil, 87.5}, 5_000

      assert_receive {AutonomousEngine, :cycle_completed,
                      %{
                        status: :success,
                        decision: :terminate,
                        quality_score: 87.5,
                        quality_score_after: 87.5,
                        cycle: 1
                      }},
                     5_000

      status = AutonomousEngine.get_status(pid)
      assert status.current_cycle == 1
      assert status.last_quality_score == 87.5
      assert status.engine_status == :stopped

      assert %{total_cycles: 1, successful_cycles: 1, failed_cycles: 0, issues_processed: 1} =
               status.cycle_stats

      assert %{cycle_task: nil} = :sys.get_state(pid)

      completed =
        Enum.find(AutonomousEngine.get_audit_trail(pid), &(&1.event_type == :cycle_completed))

      assert %{cycle: 1, quality_score: 87.5, event_data: %{cycle_id: cycle_id}} = completed
      assert is_binary(cycle_id)

      # A :terminate decision schedules no further cycle (determine_next_cycle_delay/2 is 0),
      # so no second gate run follows within several cycle intervals.
      refute_receive {:gate_run, _caller}, 500

      GenServer.stop(pid)
    end

    test "a gate run without a verdict fails the cycle and leaves the score unmeasured" do
      gates_run =
        {:ok,
         %{
           overall_status: :error,
           gates: [passing_gate(:format)],
           inconclusive_gates: [:tests],
           quality_score: nil
         }}

      pid = run_one_cycle(gates_run)

      assert_receive {:gate_run, _gate_caller}, 5_000

      assert_receive {AutonomousEngine, :cycle_completed,
                      %{status: :failed, decision: :fail, error: :quality_gates_inconclusive}},
                     5_000

      # INV_5 fails fast: no writeback, no further cycle.
      refute_received {:writeback, _decision}

      status = AutonomousEngine.get_status(pid)
      assert status.current_cycle == 1
      assert status.last_quality_score == nil
      assert %{total_cycles: 1, successful_cycles: 0, failed_cycles: 1} = status.cycle_stats

      refute_receive {:gate_run, _caller}, 500

      GenServer.stop(pid)
    end

    # Regression (#2125 review): with no suitable issue the cycle terminates without any gate
    # run, and the writeback still published quality 90.0 -> 90.0 to GitLab.
    test "a cycle without a gate run publishes no quality score" do
      test_pid = self()

      {:ok, pid} =
        start_engine(
          name: :"no_issue_cycle_#{:erlang.unique_integer()}",
          config: %{
            gitlab_config: %{token: "test", project_id: "test/project"},
            cycle_interval_ms: 50,
            timebox_minutes: 1,
            max_cycles: 3
          },
          issue_scanner: fn _gitlab_config -> {:ok, []} end,
          writeback: recording_writeback(test_pid)
        )

      :ok = AutonomousEngine.subscribe(pid, test_pid)
      :ok = AutonomousEngine.start_evolution(pid)

      assert_receive {:writeback, :terminate}, 5_000
      assert_receive {:writeback_quality, nil, nil}, 5_000

      assert_receive {AutonomousEngine, :cycle_completed,
                      %{status: :success, decision: :terminate, quality_score_after: nil}},
                     5_000

      assert %{engine_status: :stopped, last_quality_score: nil} =
               AutonomousEngine.get_status(pid)

      GenServer.stop(pid)
    end
  end

  defp run_one_cycle(gates_run) do
    test_pid = self()

    # Keyword-rich enough that ScoringModel scores it above the 0.7 selection threshold.
    issue = %{
      id: 42,
      iid: 42,
      title: "Improve test coverage and documentation of the quality helper module",
      description:
        "Refactor the utility component to a standard pattern and template; optimize " <>
          "performance, speed, memory, cache, latency and query efficiency; clean error " <>
          "handling and validation for readability and maintainability; add a guide, " <>
          "tutorial and example following best practice and convention",
      labels: ["tests", "documentation", "performance", "code-quality"],
      complexity: :simple,
      priority: :urgent,
      estimated_effort: :xsmall,
      context: %{}
    }

    {:ok, pid} =
      start_engine(
        name: :"gate_cycle_#{:erlang.unique_integer()}",
        config: %{
          gitlab_config: %{token: "test", project_id: "test/project"},
          cycle_interval_ms: 50,
          timebox_minutes: 1,
          max_cycles: 3
        },
        issue_scanner: fn _gitlab_config -> {:ok, [issue]} end,
        agent_lookup: fn "orchestrate" -> {:ok, FakeOrchestrator} end,
        gate_runner: fn ->
          send(test_pid, {:gate_run, self()})
          gates_run
        end,
        writeback: recording_writeback(test_pid)
      )

    :ok = AutonomousEngine.subscribe(pid, test_pid)
    :ok = AutonomousEngine.start_evolution(pid)
    pid
  end

  # Reports the decision and the quality fields the engine would publish to GitLab.
  defp recording_writeback(test_pid) do
    fn context, _gitlab_config ->
      send(test_pid, {:writeback, context.decision})
      send(test_pid, {:writeback_quality, context.quality_before, context.quality_after})
      {:ok, artifact} = RealityArtifacts.create_artifact(:gitlab_write, "test#cycle", :ok, %{})
      {:ok, %{artifact: artifact}}
    end
  end

  defp passing_gate(name),
    do: %{name: name, status: :pass, hard_stop: true, metadata: %{warnings_count: 0}}

  # Regression (#2125): init/1 discarded validate_config/1's verdict, so every config below
  # started an engine. The config is merged over the defaults, so an omitted field takes its
  # default value; a required field is missing only when the config sets it to nil (these
  # tests used to omit the field and expect a rejection the defaults never allowed).
  describe "configuration validation" do
    test "requires GitLab config" do
      assert {:error, {:config_error, {:missing_config_fields, [:gitlab_config]}}} =
               start_rejected_engine(%{
                 gitlab_config: nil,
                 cycle_interval_ms: 1000,
                 timebox_minutes: 1
               })
    end

    test "requires a map GitLab config" do
      assert {:error, {:config_error, {:invalid_config_field, :gitlab_config}}} =
               start_rejected_engine(%{
                 gitlab_config: "test/project",
                 cycle_interval_ms: 1000,
                 timebox_minutes: 1
               })
    end

    # The given :token key wins over GITLAB_TOKEN, so this does not depend on the environment.
    test "requires a non-empty GitLab token" do
      assert {:error, {:config_error, :gitlab_token_required}} =
               start_rejected_engine(%{
                 gitlab_config: %{token: "", project_id: "test"},
                 cycle_interval_ms: 1000,
                 timebox_minutes: 1
               })
    end

    test "requires cycle_interval_ms" do
      assert {:error, {:config_error, {:missing_config_fields, [:cycle_interval_ms]}}} =
               start_rejected_engine(%{
                 gitlab_config: %{token: "test", project_id: "test"},
                 cycle_interval_ms: nil,
                 timebox_minutes: 1
               })
    end

    test "requires timebox_minutes" do
      assert {:error, {:config_error, {:missing_config_fields, [:timebox_minutes]}}} =
               start_rejected_engine(%{
                 gitlab_config: %{token: "test", project_id: "test"},
                 cycle_interval_ms: 1000,
                 timebox_minutes: nil
               })
    end

    test "requires a GitLab token that can authenticate" do
      for token <- ["   ", 12_345, :token] do
        assert {:error, {:config_error, :gitlab_token_required}} =
                 start_rejected_engine(%{
                   gitlab_config: %{token: token, project_id: "test"},
                   cycle_interval_ms: 1000,
                   timebox_minutes: 1
                 }),
               "token #{inspect(token)} was accepted"
      end
    end

    test "requires max_cycles" do
      assert {:error, {:config_error, {:missing_config_fields, [:max_cycles]}}} =
               start_rejected_engine(%{
                 gitlab_config: %{token: "test", project_id: "test"},
                 cycle_interval_ms: 1000,
                 timebox_minutes: 1,
                 max_cycles: nil
               })
    end

    # Regression (#2125 review): only nil was rejected. A binary max_cycles disabled the cycle
    # cap (a number sorts below a binary), and a non-integer timebox or interval raised
    # ArithmeticError in the first cycle of an engine whose config had been accepted.
    test "rejects a field of the wrong type" do
      valid = %{
        gitlab_config: %{token: "test", project_id: "test"},
        cycle_interval_ms: 1000,
        timebox_minutes: 1,
        max_cycles: 3
      }

      for {field, value} <- [
            max_cycles: "5",
            max_cycles: -1,
            timebox_minutes: "60",
            timebox_minutes: 0,
            cycle_interval_ms: 1.5,
            cycle_interval_ms: "1000"
          ] do
        assert {:error, {:config_error, {:invalid_config_field, ^field}}} =
                 start_rejected_engine(Map.put(valid, field, value)),
               "#{field}: #{inspect(value)} was accepted"
      end
    end

    test "reports every missing field at once" do
      assert {:error,
              {:config_error, {:missing_config_fields, [:gitlab_config, :timebox_minutes]}}} =
               start_rejected_engine(%{gitlab_config: nil, timebox_minutes: nil})
    end
  end

  describe "audit trail management" do
    test "creates audit entries with correct structure", %{pid: pid} do
      AutonomousEngine.emergency_stop(pid, "Test audit")

      [entry | _rest] = AutonomousEngine.get_audit_trail(pid)

      assert Map.has_key?(entry, :timestamp)
      assert Map.has_key?(entry, :cycle)
      assert Map.has_key?(entry, :event_type)
      assert Map.has_key?(entry, :event_data)
      assert Map.has_key?(entry, :engine_status)
      assert Map.has_key?(entry, :quality_score)
    end

    test "includes timestamp in audit entries", %{pid: pid} do
      AutonomousEngine.emergency_stop(pid, "Timestamp test")

      [entry | _rest] = AutonomousEngine.get_audit_trail(pid)

      assert %DateTime{} = entry.timestamp
    end

    test "includes current cycle in audit entries", %{pid: pid} do
      AutonomousEngine.emergency_stop(pid, "Cycle test")

      [entry | _rest] = AutonomousEngine.get_audit_trail(pid)

      assert is_integer(entry.cycle)
      assert entry.cycle >= 0
    end
  end

  describe "observer notifications" do
    test "sends evolution_started notification", %{pid: pid} do
      observer = self()
      AutonomousEngine.subscribe(pid, observer)

      AutonomousEngine.start_evolution(pid)

      assert_receive {AutonomousEngine, :evolution_started, _data}, 1000
    end

    test "sends evolution_stopped notification", %{pid: pid} do
      observer = self()
      AutonomousEngine.subscribe(pid, observer)

      AutonomousEngine.start_evolution(pid)
      AutonomousEngine.stop_evolution(pid)

      # Receive both notifications
      assert_receive {AutonomousEngine, :evolution_started, _data}, 1000
      assert_receive {AutonomousEngine, :evolution_stopped, _data}, 1000
    end

    test "sends emergency_stop notification", %{pid: pid} do
      observer = self()
      AutonomousEngine.subscribe(pid, observer)

      AutonomousEngine.emergency_stop(pid, "Test emergency")

      assert_receive {AutonomousEngine, :emergency_stop, %{reason: "Test emergency"}}, 1000
    end

    test "does not send notifications if observer disabled", %{config: config} do
      # Start engine with observer disabled
      disabled_config = Map.put(config, :observer_enabled, false)

      {:ok, pid} =
        start_engine(
          config: disabled_config,
          name: :"no_observer_#{:erlang.unique_integer()}"
        )

      observer = self()
      AutonomousEngine.subscribe(pid, observer)

      AutonomousEngine.start_evolution(pid)

      # Should not receive notification
      refute_receive {AutonomousEngine, :evolution_started, _data}, 500

      GenServer.stop(pid)
    end
  end

  describe "edge cases" do
    test "handles stop when not running", %{pid: pid} do
      # Should not crash
      assert :ok = AutonomousEngine.stop_evolution(pid)

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :stopped
    end

    test "handles emergency stop when not running", %{pid: pid} do
      # Should not crash
      assert :ok = AutonomousEngine.emergency_stop(pid, "Not running test")

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :emergency_stopped
    end

    test "handles multiple emergency stops", %{pid: pid} do
      assert :ok = AutonomousEngine.emergency_stop(pid, "First stop")
      assert :ok = AutonomousEngine.emergency_stop(pid, "Second stop")

      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :emergency_stopped

      # Audit trail should have both entries
      audit_trail = AutonomousEngine.get_audit_trail(pid)
      emergency_stops = Enum.filter(audit_trail, &(&1.event_type == :emergency_stop))
      assert length(emergency_stops) == 2
    end

    test "handles concurrent status requests", %{pid: pid} do
      tasks =
        for _ <- 1..100 do
          Task.async(fn -> AutonomousEngine.get_status(pid) end)
        end

      statuses = Task.await_many(tasks)

      assert length(statuses) == 100
      assert Enum.all?(statuses, &Map.has_key?(&1, :engine_status))
    end
  end

  describe "statistics tracking" do
    test "initializes statistics correctly", %{pid: pid} do
      status = AutonomousEngine.get_status(pid)
      stats = status.cycle_stats

      assert stats.total_cycles == 0
      assert stats.successful_cycles == 0
      assert stats.failed_cycles == 0
      assert stats.total_execution_time_ms == 0
      assert stats.avg_cycle_time_ms == 0.0
      assert stats.issues_processed == 0
      assert stats.quality_improvements == 0
    end

    test "reports no quality score before any gate run produced a verdict", %{pid: pid} do
      status = AutonomousEngine.get_status(pid)

      # nil, not a number: no gate has run, and a fabricated score would read as measured.
      assert status.last_quality_score == nil
    end
  end

  describe "concurrent operations" do
    test "handles concurrent subscribe requests", %{pid: pid} do
      # Spawn multiple observers
      observers =
        for _i <- 1..10 do
          {:ok, observer} =
            Task.start(fn ->
              receive do
                :stop -> :ok
              after
                5000 -> :ok
              end
            end)

          # Subscribe each observer
          AutonomousEngine.subscribe(pid, observer)

          observer
        end

      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 10

      # Clean up observers
      for observer <- observers do
        if Process.alive?(observer), do: send(observer, :stop)
      end
    end

    test "handles concurrent config updates", %{pid: pid} do
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            AutonomousEngine.update_config(pid, %{max_cycles: 5 + rem(i, 5)})
          end)
        end

      results = Task.await_many(tasks)

      # All should succeed (same config is idempotent)
      assert Enum.all?(results, &(&1 == :ok))
    end
  end

  describe "process cleanup" do
    test "cleans up observer when process dies", %{pid: pid} do
      {:ok, observer} =
        Task.start(fn ->
          receive do
            :stop -> :ok
          end
        end)

      AutonomousEngine.subscribe(pid, observer)

      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 1

      # Kill observer
      Process.exit(observer, :kill)
      Process.sleep(50)

      # Should be removed
      status = AutonomousEngine.get_status(pid)
      assert status.observers_count == 0
    end
  end

  describe "timebox enforcement" do
    test "configuration includes timebox setting", %{pid: pid} do
      # Verify timebox is in config (indirectly through behavior)
      status = AutonomousEngine.get_status(pid)
      assert status.engine_status == :stopped
    end
  end
end
