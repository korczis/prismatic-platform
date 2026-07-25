defmodule Darwinization.Mycelial.IRPropagatorTest do
  @moduledoc """
  Unit test suite for Darwinization.Mycelial.IRPropagator.

  Covers the public client API (propagate_pattern/1, record_evolution_event/1,
  get_patterns_for_task/2, apply_pattern/2, subscribe/0, emit_signal/3,
  get_metrics/0, sync_to_blackboard/0, get_evolution_trajectory/1) as well as
  the rescue clauses that were recently typed with concrete exception lists:

  - `do_propagate_pattern/2` rescues `FunctionClauseError` raised by
    `DateTime.add/3` when `config.pattern_ttl_ms` is not an integer.
  - `apply_mutation_pattern/2` rescues `FunctionClauseError` raised by
    `DarwinEngine.get_lineage/1`'s `is_binary/1` guard when a non-binary
    `lineage_id` is supplied.
  - `get_evolution_trajectory_data/2` uses `catch :exit, _ -> []` to survive
    `GeneticIREngine` not being started in this test environment (it is not
    part of this app's supervision tree), which is exercised here as a real
    missing-dependency path rather than mocked away.

  IRPropagator is a singleton GenServer registered under its own module name
  (`GenServer.start_link(__MODULE__, opts, name: name)` with `name` defaulting
  to `__MODULE__`), and its client API functions always call
  `GenServer.call(__MODULE__, ...)`. Because of that, this suite runs
  `async: false` and owns the default-registered process across tests,
  restarting it where a test needs a non-default config (e.g. a broken
  `pattern_ttl_ms`).
  """

  use ExUnit.Case, async: false

  alias Darwinization.Mycelial.IRPropagator

  setup_all do
    # IRPropagator broadcasts through Phoenix.PubSub.broadcast(Prismatic.PubSub, ...)
    # from several call paths (pattern propagation, signal emission,
    # subscribe/0). Prismatic.PubSub is normally started as part of the
    # :prismatic application's supervision tree, but this app
    # (:prismatic_ir_pvm) does not declare :prismatic as a dependency and
    # its own `test` alias runs with `--no-start`, so nothing guarantees
    # that registry exists by the time these tests run. Ensuring it here
    # (only if not already started) keeps this suite deterministic instead
    # of depending on incidental umbrella start order.
    case Process.whereis(Prismatic.PubSub) do
      nil -> start_supervised!({Phoenix.PubSub, name: Prismatic.PubSub})
      _pid -> :ok
    end

    :ok
  end

  setup do
    stop_if_running()
    {:ok, pid} = IRPropagator.start_link([])

    on_exit(fn ->
      if Process.alive?(pid), do: safe_stop(pid)
    end)

    {:ok, pid: pid}
  end

  defp stop_if_running do
    case GenServer.whereis(IRPropagator) do
      nil -> :ok
      pid -> safe_stop(pid)
    end
  end

  defp safe_stop(pid) do
    if Process.alive?(pid) do
      try do
        GenServer.stop(pid, :normal, 1_000)
      catch
        :exit, _ -> :ok
      end
    end
  end

  defp valid_pattern_spec(overrides \\ %{}) do
    Map.merge(
      %{
        type: :mutation_success,
        pattern: %{mutation: :swap_operator},
        fitness_gain: 0.5,
        task_type: "email_investigation"
      },
      overrides
    )
  end

  # ==========================================================================
  # propagate_pattern/1
  # ==========================================================================

  describe "propagate_pattern/1" do
    test "propagates a pattern whose fitness_gain is above the configured threshold" do
      assert :ok = IRPropagator.propagate_pattern(valid_pattern_spec())

      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.patterns_propagated == 1
      assert metrics.total_patterns == 1
    end

    test "rejects a pattern whose fitness_gain is below the propagation threshold" do
      assert {:error, :below_threshold} =
               IRPropagator.propagate_pattern(valid_pattern_spec(%{fitness_gain: 0.01}))

      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.patterns_propagated == 0
    end

    test "rescues FunctionClauseError from DateTime.add/3 when pattern_ttl_ms is not an integer" do
      # DateTime.add/3 only matches when its amount-to-add argument is an
      # integer; supplying a non-integer pattern_ttl_ms reproduces a real
      # FunctionClauseError inside do_propagate_pattern/2 rather than a
      # simulated one.
      stop_if_running()
      {:ok, _pid} = IRPropagator.start_link(config: [pattern_ttl_ms: "not-an-integer"])

      assert {:error, {:propagation_failed, %FunctionClauseError{}}} =
               IRPropagator.propagate_pattern(valid_pattern_spec())
    end
  end

  # ==========================================================================
  # get_patterns_for_task/2
  # ==========================================================================

  describe "get_patterns_for_task/2" do
    test "returns an empty list when no patterns exist for the task type" do
      assert {:ok, []} = IRPropagator.get_patterns_for_task("nonexistent_task")
    end

    test "returns propagated patterns filtered by task_type" do
      :ok = IRPropagator.propagate_pattern(valid_pattern_spec(%{task_type: "task_a"}))
      :ok = IRPropagator.propagate_pattern(valid_pattern_spec(%{task_type: "task_b"}))

      {:ok, patterns_a} = IRPropagator.get_patterns_for_task("task_a")
      {:ok, patterns_b} = IRPropagator.get_patterns_for_task("task_b")

      assert length(patterns_a) == 1
      assert length(patterns_b) == 1
      assert hd(patterns_a).task_type == "task_a"
    end

    test "filters by min_fitness_impact and respects limit" do
      :ok = IRPropagator.propagate_pattern(valid_pattern_spec(%{fitness_gain: 0.2, task_type: "t"}))
      :ok = IRPropagator.propagate_pattern(valid_pattern_spec(%{fitness_gain: 0.9, task_type: "t"}))

      {:ok, high_only} = IRPropagator.get_patterns_for_task("t", min_fitness_impact: 0.5)
      assert length(high_only) == 1
      assert hd(high_only).fitness_impact == 0.9

      {:ok, limited} = IRPropagator.get_patterns_for_task("t", limit: 1)
      assert length(limited) == 1
    end
  end

  # ==========================================================================
  # apply_pattern/2
  # ==========================================================================

  describe "apply_pattern/2" do
    test "returns {:error, :pattern_not_found} for an unknown pattern id" do
      assert {:error, :pattern_not_found} = IRPropagator.apply_pattern("nope", "lineage-1")
    end

    test "applies a crossover_discovery pattern without external dependencies" do
      :ok =
        IRPropagator.propagate_pattern(valid_pattern_spec(%{type: :crossover_discovery, task_type: "crossover_task"}))

      {:ok, [pattern]} = IRPropagator.get_patterns_for_task("crossover_task")

      assert {:ok, %{applied: true, crossover_suggestion: _}} =
               IRPropagator.apply_pattern(pattern.id, "lineage-xyz")
    end

    test "applies a fitness_spike pattern without external dependencies" do
      :ok =
        IRPropagator.propagate_pattern(valid_pattern_spec(%{type: :fitness_spike, task_type: "fitness_task"}))

      {:ok, [pattern]} = IRPropagator.get_patterns_for_task("fitness_task")

      assert {:ok, %{applied: true, optimization_hints: _}} =
               IRPropagator.apply_pattern(pattern.id, "lineage-abc")
    end

    test "rescues FunctionClauseError from DarwinEngine.get_lineage/1's is_binary guard for a mutation_success pattern with a non-binary lineage_id" do
      # DarwinEngine.get_lineage/1 is guarded `when is_binary(lineage_id)`.
      # A non-binary lineage_id fails that guard before any GenServer.call
      # is attempted, so this reproduces a genuine FunctionClauseError
      # without depending on the (not started in this app's supervision
      # tree) DarwinEngine process being alive.
      :ok =
        IRPropagator.propagate_pattern(valid_pattern_spec(%{type: :mutation_success, task_type: "mutation_task"}))

      {:ok, [pattern]} = IRPropagator.get_patterns_for_task("mutation_task")

      assert {:ok, %{applied: false, reason: reason}} =
               IRPropagator.apply_pattern(pattern.id, :not_a_binary_lineage_id)

      assert reason =~ "FunctionClauseError"
    end

    test "increments propagation_count metrics after a successful application" do
      :ok =
        IRPropagator.propagate_pattern(valid_pattern_spec(%{type: :crossover_discovery, task_type: "counted_task"}))

      {:ok, [pattern]} = IRPropagator.get_patterns_for_task("counted_task")
      {:ok, _} = IRPropagator.apply_pattern(pattern.id, "lineage-1")

      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.patterns_applied == 1
    end
  end

  # ==========================================================================
  # record_evolution_event/1
  # ==========================================================================

  describe "record_evolution_event/1" do
    test "extracts and propagates a fitness_spike pattern for a qualifying generation_complete event" do
      IRPropagator.record_evolution_event(%{
        type: :generation_complete,
        task_type: "gen_task",
        data: %{
          best_fitness: 0.9,
          previous_best: 0.5,
          generation: 3,
          best_genome: %{id: "g1"},
          fitness_trajectory: [0.5, 0.9]
        }
      })

      # GenServer.cast is asynchronous; get_metrics/0 round-trips a call
      # through the same mailbox, guaranteeing the cast above has already
      # been processed by the time it replies.
      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.events_recorded == 1
      assert metrics.metrics.patterns_propagated == 1
    end

    test "skips events that do not meet the fitness_gain threshold" do
      IRPropagator.record_evolution_event(%{
        type: :generation_complete,
        task_type: "gen_task",
        data: %{best_fitness: 0.51, previous_best: 0.5}
      })

      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.events_recorded == 1
      assert metrics.metrics.patterns_propagated == 0
    end

    test "skips unknown event types" do
      IRPropagator.record_evolution_event(%{type: :some_unhandled_event, task_type: "t", data: %{}})

      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.events_recorded == 1
      assert metrics.metrics.patterns_propagated == 0
    end
  end

  # ==========================================================================
  # subscribe/0 and emit_signal/3
  # ==========================================================================

  describe "subscribe/0" do
    test "subscribes the calling process to propagation events and receives broadcasts" do
      :ok = IRPropagator.subscribe()

      :ok = IRPropagator.propagate_pattern(valid_pattern_spec(%{task_type: "subscribed_task"}))

      assert_receive {:ir_propagation, :pattern_created, %{task_type: "subscribed_task"}}, 1_000
    end
  end

  describe "emit_signal/3" do
    test "accepts a recognized signal type and increments the signals_emitted metric" do
      assert :ok = IRPropagator.emit_signal(:fitness_spike, :strong, %{note: "test"})

      {:ok, metrics} = IRPropagator.get_metrics()
      assert metrics.metrics.signals_emitted == 1
    end

    test "raises FunctionClauseError for a signal type outside the recognized allow-list" do
      assert_raise FunctionClauseError, fn ->
        IRPropagator.emit_signal(:totally_unknown_signal, :moderate, %{})
      end
    end
  end

  # ==========================================================================
  # get_metrics/0
  # ==========================================================================

  describe "get_metrics/0" do
    test "returns the expected shape with zeroed counters for a fresh propagator" do
      {:ok, metrics} = IRPropagator.get_metrics()

      assert %{
               propagator_id: propagator_id,
               started_at: %DateTime{},
               uptime_seconds: uptime,
               pattern_counts: %{},
               total_patterns: 0,
               metrics: %{
                 patterns_propagated: 0,
                 events_recorded: 0,
                 signals_emitted: 0,
                 patterns_applied: 0,
                 blackboard_syncs: 0,
                 cross_domain_propagations: 0
               },
               config: _
             } = metrics

      assert is_binary(propagator_id)
      assert uptime >= 0
    end
  end

  # ==========================================================================
  # sync_to_blackboard/0
  # ==========================================================================

  describe "sync_to_blackboard/0" do
    test "never crashes the propagator, regardless of whether PrismaticClaude.Blackboard is available" do
      # :prismatic_ir_pvm does not depend on :prismatic_claude, so
      # PrismaticClaude.Blackboard's GenServer (and the @warm_memory/@stats
      # ETS tables its init/1 creates) is not started in this test
      # environment. store_blackboard_frame/2's own rescue only catches
      # UndefinedFunctionError, so the real ArgumentError from :ets.insert
      # against a nonexistent table propagates out of it -- but
      # do_sync_to_blackboard/1 wraps the whole sync in a catch-all
      # `rescue e ->`, so the result is a well-formed {:ok, count} or
      # {:error, {:sync_failed, _}} tuple either way, never a crash.
      :ok = IRPropagator.propagate_pattern(valid_pattern_spec(%{task_type: "sync_task"}))

      result = IRPropagator.sync_to_blackboard()

      assert match?({:ok, count} when is_integer(count) and count >= 0, result) or
               match?({:error, {:sync_failed, _}}, result)

      # Process must still be alive and responsive after the sync attempt,
      # regardless of whether the underlying Blackboard call succeeded.
      {:ok, _metrics} = IRPropagator.get_metrics()
    end
  end

  # ==========================================================================
  # get_evolution_trajectory/1
  # ==========================================================================

  describe "get_evolution_trajectory/1" do
    test "falls back to empty history when GeneticIREngine is not running (real :exit-catch path)" do
      # GeneticIREngine is a GenServer that is not part of this app's
      # supervision tree in this test environment, so GenServer.call inside
      # GeneticIREngine.get_history/1 exits with :noproc. That exit is
      # caught by `catch :exit, _ -> []` in get_evolution_trajectory_data/2,
      # which is exercised here for real rather than stubbed out.
      assert {:ok, trajectory} = IRPropagator.get_evolution_trajectory("untracked_task_type")

      assert trajectory == %{
               task_type: "untracked_task_type",
               generations_count: 0,
               fitness_trajectory: [],
               diversity_trajectory: [],
               convergence_trajectory: [],
               latest_generation: nil
             }
    end
  end
end
