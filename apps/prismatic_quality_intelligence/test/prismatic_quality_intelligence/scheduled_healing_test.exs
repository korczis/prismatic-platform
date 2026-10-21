defmodule PrismaticQualityIntelligence.ScheduledHealingTest do
  @moduledoc """
  Guards the 2026-10-06 incident: the 15-minute healing timer ran a writing `mix format`
  child under every `mix mcp.stdio` node.

  Covers the pure policy functions (`fix_permitted?/3`, `permitted_fixes/3`,
  `schedule_plan/2`, `gate_violation?/1`, `dormant_reason/0`) and drives the GenServer
  callbacks directly. The app-level singleton is never started, stopped or called here.

  The quality gates and the formatter are replaced through the `:quality_gates_runner` and
  `:formatter` start options, so no test spawns `mix` or touches the working tree.

  Since #2126 a heal runs in a task under `:task_supervisor`, and the callback only starts
  it. `await_gate_run/1` plays the GenServer's part: it feeds the task's result message back
  into `handle_info/2`, and `heal/2` collects the `GenServer.reply/2` the caller would get.
  """

  # Why: these tests mutate MCP_STDIO_MODE and the application environment, and init/1
  # arms timers that deliver to the test process.
  use ExUnit.Case, async: false

  alias PrismaticQualityIntelligence, as: QI

  @loop_flags [
    :scheduled_evolution_enabled,
    :scheduled_healing_enabled,
    :scheduled_gitlab_sync_enabled
  ]

  @loop_messages [:scheduled_evolution, :scheduled_healing, :scheduled_gitlab_sync]

  # init/1 asks for this continue (#2126); the tests below drive init/1 directly and never
  # run it, so they reap no task supervisor.
  @reap_orphans {:continue, :reap_orphaned_gate_runs}

  setup do
    previous_mode = System.get_env("MCP_STDIO_MODE")

    previous_flags =
      Enum.map(@loop_flags, &{&1, Application.fetch_env(:prismatic_quality_intelligence, &1)})

    System.delete_env("MCP_STDIO_MODE")

    on_exit(fn ->
      case previous_mode do
        nil -> System.delete_env("MCP_STDIO_MODE")
        value -> System.put_env("MCP_STDIO_MODE", value)
      end

      Enum.each(previous_flags, fn
        {key, {:ok, value}} -> Application.put_env(:prismatic_quality_intelligence, key, value)
        {key, :error} -> Application.delete_env(:prismatic_quality_intelligence, key)
      end)
    end)

    # Why: heal runs in a task under this supervisor (#2126). A fixed name is safe because
    # the module is async: false.
    start_supervised!({Task.Supervisor, name: __MODULE__.TaskSupervisor})
    :ok
  end

  defp failing_format_gates do
    {:ok,
     %{
       gates: [
         %{name: :compilation, status: :pass, output: "", metadata: %{}},
         %{name: :format, status: :fail, output: "lib/a.ex not formatted", metadata: %{}}
       ]
     }}
  end

  # Builds a fully initialized state through the real callbacks, with the two side-effecting
  # steps replaced by functions that report to the test process.
  defp ready_state(extra_opts \\ []) do
    test_pid = self()

    opts =
      Keyword.merge(
        [
          task_supervisor: __MODULE__.TaskSupervisor,
          scheduled_evolution_enabled: false,
          scheduled_healing_enabled: false,
          scheduled_gitlab_sync_enabled: false,
          gitlab_config: %{token: nil, project_id: "x", base_url: "x"},
          quality_gates_runner: fn ->
            send(test_pid, :gates_ran)
            failing_format_gates()
          end,
          formatter: fn ->
            send(test_pid, :formatter_ran)
            true
          end
        ],
        extra_opts
      )

    {:ok, state, @reap_orphans} = QI.init(opts)
    assert_received :initialize_subsystems
    {:noreply, state} = QI.handle_info(:initialize_subsystems, state)
    state
  end

  defp cancel_timers(%QI{timers: timers}) do
    Enum.each(timers, fn {_message, ref} -> Process.cancel_timer(ref) end)
  end

  # Plays the GenServer's part once a callback has started a gate run: waits for the task's
  # result (or its :DOWN) and hands it to handle_info/2, as the process would.
  defp await_gate_run(%QI{gate_run: %{ref: ref}} = state) do
    receive do
      {^ref, _result} = message ->
        {:noreply, finished} = QI.handle_info(message, state)
        finished

      {:DOWN, ^ref, :process, _pid, _reason} = message ->
        {:noreply, finished} = QI.handle_info(message, state)
        finished
    after
      5_000 -> flunk("the gate run did not finish within 5 s")
    end
  end

  # An explicit heal through the callbacks: the call itself only starts the run, and the
  # caller's answer arrives through GenServer.reply/2 when the run finishes.
  defp heal(state, opts) do
    tag = make_ref()

    assert {:noreply, running} = QI.handle_call({:heal, [], opts}, {self(), tag}, state)
    assert %{kind: :heal, origin: :explicit} = running.gate_run

    finished = await_gate_run(running)
    assert finished.gate_run == nil
    assert_received {^tag, reply}
    {reply, finished}
  end

  describe "mutating_fix?/1" do
    test "the formatter fix rewrites the working tree, the others do not" do
      assert QI.mutating_fix?(:run_formatter)
      refute QI.mutating_fix?(:credo_suggestion)
      refute QI.mutating_fix?(:syntax_correction)
      refute QI.mutating_fix?(:skip_flaky_test)
    end
  end

  describe "fix_permitted?/3" do
    test "a scheduled cycle is never granted a mutating fix, whatever the options" do
      refute QI.fix_permitted?(:run_formatter, :scheduled, [])
      refute QI.fix_permitted?(:run_formatter, :scheduled, apply_fixes: true)
      refute QI.fix_permitted?(:run_formatter, :scheduled, apply_fixes: true, dry_run: false)
    end

    # Why: heal/2 is a public API whose explicit calls applied fixes before the incident fix;
    # only the timer-driven origin was the defect, so the explicit default stays "apply".
    test "an explicit request applies mutating fixes unless told not to" do
      assert QI.fix_permitted?(:run_formatter, :explicit, [])
      assert QI.fix_permitted?(:run_formatter, :explicit, apply_fixes: true)

      refute QI.fix_permitted?(:run_formatter, :explicit, apply_fixes: false)
      refute QI.fix_permitted?(:run_formatter, :explicit, dry_run: true)
      refute QI.fix_permitted?(:run_formatter, :explicit, apply_fixes: true, dry_run: true)
    end

    test "an unknown origin is treated like a background cycle" do
      refute QI.fix_permitted?(:run_formatter, :timer, apply_fixes: true)
    end

    test "non-mutating fixes are permitted for both origins" do
      assert QI.fix_permitted?(:credo_suggestion, :scheduled, [])
      assert QI.fix_permitted?(:credo_suggestion, :explicit, [])
    end
  end

  describe "withheld_reason/2" do
    test "names the cause, or nil when mutating fixes are granted" do
      assert QI.withheld_reason(:scheduled, apply_fixes: true) == :background_origin
      assert QI.withheld_reason(:explicit, dry_run: true) == :dry_run
      assert QI.withheld_reason(:explicit, apply_fixes: false) == :apply_fixes_disabled
      assert QI.withheld_reason(:explicit, []) == nil
    end

    test "agrees with fix_permitted?/3 for a mutating fix" do
      for origin <- [:explicit, :scheduled],
          opts <- [[], [apply_fixes: false], [dry_run: true], [apply_fixes: true]] do
        assert QI.fix_permitted?(:run_formatter, origin, opts) ==
                 is_nil(QI.withheld_reason(origin, opts))
      end
    end
  end

  describe "permitted_fixes/3" do
    test "drops the formatter fix for a scheduled cycle and keeps it for an explicit apply" do
      formatter = %{type: :auto_fix, fix: :run_formatter, violation: %{type: :format}}
      credo = %{type: :auto_fix, fix: :credo_suggestion, violation: %{type: :credo}}
      fixes = [formatter, credo]

      assert QI.permitted_fixes(fixes, :scheduled, apply_fixes: true) == [credo]
      assert QI.permitted_fixes(fixes, :explicit, apply_fixes: false) == [credo]
      assert QI.permitted_fixes(fixes, :explicit, []) == fixes
    end
  end

  describe "gate_violation?/1" do
    test "only a gate that reached a failing verdict is a violation" do
      assert QI.gate_violation?(%{name: :format, status: :fail})

      refute QI.gate_violation?(%{name: :format, status: :pass})
      refute QI.gate_violation?(%{name: :format, status: :error})
      refute QI.gate_violation?(%{name: :format, status: :timeout})
      refute QI.gate_violation?(%{name: :format})
    end
  end

  describe "dormant_reason/0" do
    test "is nil without MCP_STDIO_MODE and :stdio_mode with MCP_STDIO_MODE=1" do
      assert QI.dormant_reason() == nil

      System.put_env("MCP_STDIO_MODE", "1")
      assert {:stdio_mode, message} = QI.dormant_reason()
      assert message =~ "MCP_STDIO_MODE"

      System.put_env("MCP_STDIO_MODE", "0")
      assert QI.dormant_reason() == nil
    end
  end

  describe "schedule_plan/2" do
    @all_enabled %{
      scheduled_evolution_enabled: true,
      scheduled_healing_enabled: true,
      scheduled_gitlab_sync_enabled: true,
      evolution_interval: 3_000,
      healing_interval: 2_000,
      gitlab_sync_interval: 1_000
    }

    test "plans every enabled loop with its own interval" do
      assert Enum.sort(QI.schedule_plan(@all_enabled, nil)) == [
               scheduled_evolution: 3_000,
               scheduled_gitlab_sync: 1_000,
               scheduled_healing: 2_000
             ]
    end

    test "plans nothing for a dormant node even when every loop is enabled" do
      assert QI.schedule_plan(@all_enabled, {:stdio_mode, "stdio"}) == []
    end

    test "reads MCP_STDIO_MODE when no dormant reason is passed" do
      refute QI.schedule_plan(@all_enabled) == []

      System.put_env("MCP_STDIO_MODE", "1")
      assert QI.schedule_plan(@all_enabled) == []
    end

    test "leaves out a disabled loop, a missing flag and a non-boolean flag" do
      config =
        @all_enabled
        |> Map.put(:scheduled_healing_enabled, false)
        |> Map.delete(:scheduled_gitlab_sync_enabled)

      assert QI.schedule_plan(config, nil) == [scheduled_evolution: 3_000]

      stringly = QI.schedule_plan(%{@all_enabled | scheduled_healing_enabled: "true"}, nil)
      refute Keyword.has_key?(stringly, :scheduled_healing)
    end

    test "leaves out a loop without a usable interval" do
      config = Map.delete(@all_enabled, :healing_interval)

      refute Keyword.has_key?(QI.schedule_plan(config, nil), :scheduled_healing)
    end
  end

  describe "init/1 timers" do
    @fast_enabled [
      scheduled_evolution_enabled: true,
      scheduled_healing_enabled: true,
      scheduled_gitlab_sync_enabled: true,
      evolution_interval: 10,
      healing_interval: 10,
      gitlab_sync_interval: 10
    ]

    test "arms no timer at all under MCP_STDIO_MODE=1, even with every loop enabled" do
      System.put_env("MCP_STDIO_MODE", "1")

      assert {:ok, state, @reap_orphans} = QI.init(@fast_enabled)
      assert_received :initialize_subsystems

      assert state.timers == %{}

      for message <- @loop_messages do
        refute_receive ^message, 100
      end
    end

    test "positive control: the same options arm all three timers outside stdio mode" do
      assert {:ok, state, @reap_orphans} = QI.init(@fast_enabled)
      assert_received :initialize_subsystems

      assert Enum.sort(Map.keys(state.timers)) == Enum.sort(@loop_messages)
      assert Enum.all?(Map.values(state.timers), &is_reference/1)

      for message <- @loop_messages do
        assert_receive ^message, 1_000
      end
    end

    test "by default only the in-memory evolution loop is armed" do
      Enum.each(@loop_flags, &Application.delete_env(:prismatic_quality_intelligence, &1))

      assert {:ok, state, @reap_orphans} = QI.init([])
      assert_received :initialize_subsystems
      cancel_timers(state)

      assert Map.keys(state.timers) == [:scheduled_evolution]
      refute state.config.scheduled_healing_enabled
      refute state.config.scheduled_gitlab_sync_enabled
    end

    test "the application environment enables a loop and a start option overrides it" do
      Application.put_env(:prismatic_quality_intelligence, :scheduled_healing_enabled, true)

      assert {:ok, from_env, @reap_orphans} = QI.init(scheduled_evolution_enabled: false)
      assert_received :initialize_subsystems
      cancel_timers(from_env)
      assert Map.keys(from_env.timers) == [:scheduled_healing]

      assert {:ok, overridden, @reap_orphans} =
               QI.init(scheduled_evolution_enabled: false, scheduled_healing_enabled: false)

      assert_received :initialize_subsystems
      cancel_timers(overridden)
      assert overridden.timers == %{}
    end
  end

  describe "handle_info(:scheduled_healing, _)" do
    test "detects and reports but never runs the formatter" do
      state = ready_state()

      assert {:noreply, running} = QI.handle_info(:scheduled_healing, state)
      assert %{kind: :heal, origin: :scheduled, from: nil} = running.gate_run
      new_state = await_gate_run(running)

      # Positive control: the cycle really ran detection and saw the :format violation.
      assert_received :gates_ran
      assert %DateTime{} = new_state.last_healing
      assert new_state.metrics.healings_count == 1

      refute_received :formatter_ran
      assert new_state.metrics.total_violations_healed == 0
    end

    test "does not re-arm itself when the loop is disabled" do
      state = ready_state()

      assert {:noreply, running} = QI.handle_info(:scheduled_healing, state)
      new_state = await_gate_run(running)

      assert new_state.timers == %{}
      refute_receive :scheduled_healing, 50
    end

    test "re-arms itself when the loop is enabled, and stops doing so in stdio mode" do
      state = ready_state(scheduled_healing_enabled: true, healing_interval: 60_000)
      cancel_timers(state)

      assert {:noreply, rearmed} = QI.handle_info(:scheduled_healing, state)
      assert is_reference(rearmed.timers.scheduled_healing)
      refute rearmed.timers.scheduled_healing == state.timers.scheduled_healing
      cancel_timers(rearmed)
      await_gate_run(rearmed)

      # Dormancy only stops re-arming (schedule_plan/2): a tick that was already delivered
      # still runs its one detection cycle, so a run exists here and is awaited.
      System.put_env("MCP_STDIO_MODE", "1")
      assert {:noreply, dormant} = QI.handle_info(:scheduled_healing, state)
      assert dormant.timers == state.timers
      assert %{origin: :scheduled} = dormant.gate_run
      await_gate_run(dormant)
      refute_received :formatter_ran
    end

    # #2169: a tick that arrived while the loop's timer was still pending armed a second
    # timer and left the first one running, so every extra tick stacked one more timer.
    test "an extra tick replaces the pending timer instead of stacking a second one" do
      {:ok, state, @reap_orphans} =
        QI.init(
          scheduled_evolution_enabled: false,
          scheduled_healing_enabled: true,
          scheduled_gitlab_sync_enabled: false,
          healing_interval: 60_000
        )

      assert_received :initialize_subsystems
      pending = state.timers.scheduled_healing
      assert is_integer(Process.read_timer(pending))

      # The subsystems are not initialized, so this tick only re-arms (no gate run).
      assert {:noreply, rearmed} = QI.handle_info(:scheduled_healing, state)
      fresh = rearmed.timers.scheduled_healing

      refute fresh == pending
      assert Process.read_timer(pending) == false, "the pending timer was left running"
      assert is_integer(Process.read_timer(fresh))
      assert Map.keys(rearmed.timers) == [:scheduled_healing]

      cancel_timers(rearmed)
    end

    test "skips the cycle entirely before the subsystems are initialized" do
      test_pid = self()

      {:ok, state, @reap_orphans} =
        QI.init(
          scheduled_evolution_enabled: false,
          scheduled_healing_enabled: false,
          scheduled_gitlab_sync_enabled: false,
          quality_gates_runner: fn ->
            send(test_pid, :gates_ran)
            failing_format_gates()
          end
        )

      assert_received :initialize_subsystems

      assert {:noreply, ^state} = QI.handle_info(:scheduled_healing, state)
      refute_received :gates_ran
    end
  end

  describe "handle_call({:heal, _, _}, _, _) - explicit requests" do
    test "positive control: apply_fixes: true runs the formatter" do
      state = ready_state()

      assert {{:ok, result}, _new_state} = heal(state, apply_fixes: true)

      assert_received :gates_ran
      assert_received :formatter_ran
      assert result.origin == :explicit
      assert result.violations_found == 1
      assert result.fixes_applied == 1
      assert result.fixes_withheld == 0
    end

    test "an explicit heal applies the formatter by default" do
      state = ready_state()

      assert {{:ok, result}, _new_state} = heal(state, [])

      assert_received :formatter_ran
      assert result.fixes_withheld == 0
      assert result.fixes_applied == 1
    end

    test "with apply_fixes: false the formatter fix is withheld and reported" do
      state = ready_state()

      assert {{:ok, result}, _new_state} = heal(state, apply_fixes: false)

      refute_received :formatter_ran
      assert result.violations_found == 1
      assert result.fixes_generated == 1
      assert result.fixes_withheld == 1
      assert result.fixes_applied == 0
    end

    test "dry_run wins over apply_fixes" do
      state = ready_state()

      assert {{:ok, result}, _new_state} = heal(state, apply_fixes: true, dry_run: true)

      refute_received :formatter_ran
      assert result.fixes_applied == 0
    end

    test "gates that end in :error or :timeout are unknown, not violations" do
      test_pid = self()

      state =
        ready_state(
          quality_gates_runner: fn ->
            send(test_pid, :gates_ran)

            {:ok,
             %{
               gates: [
                 %{name: :format, status: :error, output: "error: badarg", metadata: %{}},
                 %{name: :tests, status: :timeout, output: "", metadata: %{}}
               ]
             }}
          end
        )

      assert {{:ok, result}, _new_state} = heal(state, apply_fixes: true)

      assert_received :gates_ran
      refute_received :formatter_ran
      assert result.violations_found == 0
      # Why: zero violations here means "nothing could be checked", not "clean".
      assert result.gates_inconclusive == 2
      assert result.fixes_generated == 0
      assert result.gate_verdict == {:no_verdict, :all_gates_inconclusive}
    end

    # Regression (#2088): a gate run that failed outright used to report
    # `{violations: [], gates_inconclusive: 0}`, the exact shape of a clean tree.
    test "a gate run that returns an error has no verdict, not zero violations" do
      state = ready_state(quality_gates_runner: fn -> {:error, :nested_gate_run} end)

      assert {{:ok, result}, _new_state} = heal(state, dry_run: true)

      assert result.violations_found == 0
      assert result.gate_verdict == {:no_verdict, :nested_gate_run}
    end

    # Regression (#2088 review): without a loadable QualityGates the default runner fell back
    # to unbounded `mix compile --force` and `mix format` children that ignored every guard
    # the gates have (deadline, nested-run marker, `real_commands: false`).
    test "without a loadable QualityGates module the run has no verdict and spawns nothing" do
      state =
        ready_state(
          quality_gates_runner: nil,
          quality_gates_module: PrismaticQualityIntelligence.NoSuchQualityGates
        )

      started = System.monotonic_time(:millisecond)

      assert {{:ok, result}, _new_state} = heal(state, dry_run: true)

      assert result.gate_verdict == {:no_verdict, :quality_gates_unavailable}
      assert result.violations_found == 0
      # A `mix compile --force` child takes far longer than this.
      assert System.monotonic_time(:millisecond) - started < 5_000
    end

    test "a run with some inconclusive gates is :incomplete, a full run is :complete" do
      partial = [
        %{name: :format, status: :pass, output: "", metadata: %{}},
        %{name: :tests, status: :timeout, output: "", metadata: %{}}
      ]

      full = [%{name: :format, status: :pass, output: "", metadata: %{}}]

      for {gates, verdict} <- [{partial, :incomplete}, {full, :complete}] do
        state = ready_state(quality_gates_runner: fn -> {:ok, %{gates: gates}} end)

        assert {{:ok, result}, _new_state} = heal(state, dry_run: true)

        assert result.gate_verdict == verdict
      end
    end
  end
end
