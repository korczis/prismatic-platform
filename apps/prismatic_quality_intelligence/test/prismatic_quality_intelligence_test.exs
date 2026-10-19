defmodule PrismaticQualityIntelligenceTest do
  @moduledoc """
  Tests for `PrismaticQualityIntelligence`, the self-evolving quality GenServer.

  Two complementary strategies are used:

  1. Direct calls to `handle_call/3` and `handle_info/2` with hand-built state
     structs. These are ordinary public functions (no `defp`), so calling them
     directly is a legitimate, deterministic way to exercise the exact code
     paths behind `evolve/1`, `heal/2`, `analyze/2`, `sync_gitlab/1`, etc. -
     including the async-init race window - without depending on GenServer
     message-arrival timing (which would otherwise make a "call it too early"
     test flaky) and without triggering real side effects (e.g. `mix format`
     writing to the working tree, or a real GitLab network call).

  2. A `start_link/1` test that boots a real, independently-named GenServer to
     confirm the actual OTP wiring (registration, init, async subsystem boot)
     works end to end.
  """

  use ExUnit.Case, async: true

  alias PrismaticQualityIntelligence, as: QI

  setup do
    {:ok, task_supervisor: start_supervised!(Task.Supervisor)}
  end

  # heal and a token-configured sync run in a task under config.task_supervisor (#2126), so
  # handle_call/3 only starts the run. This plays the GenServer's part: it hands the task's
  # result to handle_info/2 and returns the GenServer.reply/2 the caller would receive,
  # with the state after the run.
  defp call_through_gate_run(request, state) do
    tag = make_ref()
    assert {:noreply, running} = QI.handle_call(request, {self(), tag}, state)
    ref = running.gate_run.ref

    assert_receive {^ref, _result} = message, 5_000
    assert {:noreply, finished} = QI.handle_info(message, running)
    assert_received {^tag, reply}
    {reply, finished}
  end

  defp with_task_supervisor(state, task_supervisor) do
    config =
      Map.merge(state.config, %{task_supervisor: task_supervisor, gate_run_timeout: 60_000})

    %{state | config: config}
  end

  # Mirrors the state produced once `handle_info(:initialize_subsystems, _)` has
  # run: every subsystem populated, matching real `init/1` + async-boot output.
  defp initialized_state(overrides) do
    base = %QI{
      three_nl_core: %{
        l1_logic: %{status: :ready, engine: :prolog},
        l2_neural: %{status: :ready, patterns_loaded: 0},
        l3_linguistic: %{status: :ready, models_loaded: true},
        fusion: %{strategy: :weighted, weights: %{l1: 0.3, l2: 0.4, l3: 0.3}}
      },
      evolution_engine: %{
        population_size: 100,
        mutation_rate: 0.15,
        crossover_rate: 0.7,
        elite_size: 10,
        fitness_function: :quality_score_based,
        selection_method: :tournament
      },
      healing_engine: %{
        healing_levels: [:reactive, :predictive, :preventive, :autonomous],
        auto_rollback: true,
        max_auto_fixes_per_cycle: 50,
        fix_templates_loaded: true
      },
      gitlab_sync: %{connected: true, last_sync: nil, issues_synced: 0, mrs_monitored: 0},
      rule_engine: %{rules_loaded: 0, custom_rules: [], rule_categories: []},
      pattern_recognizer: %{
        patterns_loaded: 0,
        degradation_patterns: [],
        improvement_patterns: []
      },
      predictive_analyzer: %{
        model_loaded: true,
        prediction_horizon_hours: 24,
        confidence_threshold: 0.75
      },
      quality_score: 100,
      evolution_generation: 0,
      last_evolution: nil,
      last_healing: nil,
      last_sync: nil,
      metrics: %{
        analyses_count: 0,
        evolutions_count: 0,
        healings_count: 0,
        syncs_count: 0,
        total_violations_detected: 0,
        total_violations_healed: 0,
        predictions_made: 0,
        predictions_accurate: 0,
        average_analysis_time_ms: 0,
        started_at: DateTime.utc_now() |> DateTime.truncate(:second)
      },
      config: %{
        evolution_interval: :timer.hours(1),
        healing_interval: :timer.minutes(15),
        gitlab_sync_interval: :timer.minutes(5),
        gitlab_config: %{token: nil, project_id: "korczis/prismatic-platform", base_url: "x"},
        three_nl_config: %{},
        quality_floor: 95,
        evolution_threshold: 0.85
      }
    }

    Map.merge(base, Map.new(overrides))
  end

  defp initialized_state, do: initialized_state([])

  # Mirrors the state that exists during the real async-init race window: the
  # process has been registered and `init/1` has returned, but the
  # `:initialize_subsystems` message sent via `send(self(), ...)` has not been
  # processed yet, so every subsystem field is still `nil`. This is the exact
  # window documented by the BadMapError rescue clauses in `evolve/1` and the
  # `:scheduled_evolution` handler.
  defp preinit_state do
    %QI{
      three_nl_core: nil,
      evolution_engine: nil,
      healing_engine: nil,
      gitlab_sync: nil,
      rule_engine: nil,
      pattern_recognizer: nil,
      predictive_analyzer: nil,
      quality_score: 100,
      evolution_generation: 0,
      metrics: %{evolutions_count: 0, healings_count: 0},
      config: %{evolution_threshold: 0.85, gitlab_config: %{token: nil}}
    }
  end

  describe "evolve/1 - async-init race window" do
    test "raises a real BadMapError when evolution_engine is still nil, caught by the rescue clause" do
      state = preinit_state()

      # run_genetic_algorithm/2 dereferences state.evolution_engine.elite_size;
      # with evolution_engine still nil (pre-init), this is a genuine
      # `%BadMapError{term: nil}`, not a simulated one.
      assert {:reply, {:error, message}, ^state} = QI.handle_call({:evolve, []}, self(), state)

      assert message =~ "map"
    end
  end

  describe "evolve/1 - real success path after subsystem initialization" do
    test "runs the genetic algorithm and returns an evolution result" do
      state = initialized_state()

      assert {:reply, {:ok, result}, new_state} =
               QI.handle_call({:evolve, [dry_run: true, generations: 1]}, self(), state)

      assert result.generation == 1
      assert result.dry_run == true
      assert is_float(result.best_fitness)
      assert new_state.evolution_generation == 1
      assert new_state.metrics.evolutions_count == 1
    end
  end

  describe "heal/2" do
    test "processes explicitly supplied violations without any filesystem side effects (dry_run)",
         context do
      state = with_task_supervisor(initialized_state(), context.task_supervisor)
      violations = [%{type: :credo, severity: :medium, details: %{}, output: ""}]

      assert {{:ok, result}, new_state} =
               call_through_gate_run({:heal, violations, [dry_run: true]}, state)

      assert result.violations_found == 1
      assert result.fixes_generated == 1
      assert result.fixes_applied == 0
      assert result.dry_run == true
      assert new_state.metrics.healings_count == 1
    end

    test "defaults to the :reactive healing level", context do
      state = with_task_supervisor(initialized_state(), context.task_supervisor)
      violations = [%{type: :format, severity: :low, details: %{}, output: ""}]

      assert {{:ok, result}, _state} =
               call_through_gate_run({:heal, violations, [dry_run: true]}, state)

      assert result.level == :reactive
    end
  end

  describe "analyze/2" do
    test "produces a fused 3NL analysis with a quality score" do
      state = initialized_state()

      assert {:reply, {:ok, analysis}, new_state} =
               QI.handle_call({:analyze, %{}, []}, self(), state)

      assert analysis.quality_score in 0..100
      assert Map.has_key?(analysis, :l1_findings)
      assert Map.has_key?(analysis, :l2_patterns)
      assert Map.has_key?(analysis, :l3_insights)
      assert is_float(analysis.confidence)
      assert new_state.quality_score == analysis.quality_score
    end
  end

  describe "get_status/0" do
    test "reports every subsystem as ready once initialized" do
      state = initialized_state()

      assert {:reply, {:ok, status}, ^state} = QI.handle_call(:get_status, self(), state)

      assert status.subsystems.evolution_engine == true
      assert status.subsystems.three_nl_core == true
      assert status.subsystems.healing_engine == true
      assert status.quality_score == 100
    end

    test "reports subsystems as not-ready before async init has run" do
      state = preinit_state()

      assert {:reply, {:ok, status}, ^state} = QI.handle_call(:get_status, self(), state)

      assert status.subsystems.evolution_engine == false
      assert status.subsystems.three_nl_core == false
    end
  end

  describe "predict_degradation/1" do
    test "returns the (currently stubbed) empty prediction list" do
      state = initialized_state()

      assert {:reply, {:ok, []}, ^state} = QI.handle_call({:predict, 24}, self(), state)
    end
  end

  describe "get_evolution_history/1" do
    test "returns the (currently stubbed) empty history" do
      state = initialized_state()

      assert {:reply, {:ok, []}, ^state} =
               QI.handle_call({:get_evolution_history, []}, self(), state)
    end
  end

  describe "sync_gitlab/1" do
    test "skips synchronization when no GitLab token is configured" do
      state = initialized_state()

      assert {:reply, {:ok, %{skipped: true, reason: :no_token}}, _new_state} =
               QI.handle_call({:sync_gitlab, []}, self(), state)
    end

    test "syncs and updates last_sync/metrics when a token is configured", context do
      # Why: with a token, sync runs the quality gates. Since #2088 they really execute
      # (`mix compile --force`, `mix test --cover`), so the runner is replaced here.
      state =
        initialized_state(
          config: %{
            gitlab_config: %{token: "fake-token-for-test", project_id: "x", base_url: "x"},
            quality_gates_runner: fn -> {:ok, %{gates: []}} end
          }
        )
        |> with_task_supervisor(context.task_supervisor)

      assert {{:ok, result}, new_state} = call_through_gate_run({:sync_gitlab, []}, state)

      assert result.issues_created == 0
      assert result.issues_updated == 0
      # An empty gate list is no verdict, so zero issues here does not mean a clean tree.
      assert result.gate_verdict == {:no_verdict, :no_gates_ran}
      assert new_state.metrics.syncs_count == 1
      assert %DateTime{} = new_state.last_sync
    end
  end

  describe "handle_info(:initialize_subsystems, _)" do
    test "populates every subsystem from nil" do
      state = preinit_state()

      assert {:noreply, new_state} = QI.handle_info(:initialize_subsystems, state)

      # is_map/1, not `!= nil`: the type checker knows these fields are always maps, so a nil
      # comparison is a compile-time warning (fatal under --warnings-as-errors).
      assert is_map(new_state.evolution_engine)
      assert is_map(new_state.three_nl_core)
      assert is_map(new_state.healing_engine)
      assert is_map(new_state.gitlab_sync)
      assert is_map(new_state.rule_engine)
      assert is_map(new_state.pattern_recognizer)
      assert is_map(new_state.predictive_analyzer)
    end
  end

  describe "handle_info(:scheduled_evolution, _) / (:scheduled_healing, _)" do
    test "scheduled evolution during the pre-init window is rescued, not crashed" do
      state = preinit_state()

      assert {:noreply, ^state} = QI.handle_info(:scheduled_evolution, state)
    end

    test "scheduled healing during the pre-init window is rescued, not crashed" do
      state = preinit_state()

      assert {:noreply, ^state} = QI.handle_info(:scheduled_healing, state)
    end
  end

  describe "start_link/1" do
    test "starts the GenServer under a custom name and responds to real calls", context do
      name = :"qi_test_#{System.unique_integer([:positive])}"

      # Why: an instance reaps every task under its task supervisor at start-up, so the
      # default (the app singleton's) would cost the singleton any run it has in flight.
      assert {:ok, pid} = QI.start_link(name: name, task_supervisor: context.task_supervisor)
      assert Process.alive?(pid)

      assert {:ok, status} = GenServer.call(name, :get_status, 5_000)
      assert status.quality_score == 100

      GenServer.stop(pid)
    end
  end
end
