defmodule IntegrationTest.EvolutionCycleIntegrationTest do
  @moduledoc """
  End-to-end integration tests for Evolution cycle workflows.

  Tests complete 6-phase evolution cycle:
  1. Analysis Phase - Platform health assessment
  2. Pattern Discovery - Finding improvement patterns
  3. QDP Elimination - Technical debt reduction
  4. Propagation - Cross-domain pattern application
  5. Validation - Quality gate verification
  6. Documentation - Session context saving

  ## Test Coverage

  - Full cycle execution validation
  - QDP elimination workflow testing
  - Rollback and recovery testing
  - Phase transition verification
  - Metrics collection validation
  """

  use ExUnit.Case, async: false

  @moduletag :integration
  @moduletag timeout: 120_000  # 2 minutes

  # ============================================================================
  # Evolution Cycle Simulator
  # ============================================================================

  defmodule EvolutionCycleSimulator do
    @moduledoc """
    Simulates the 6-phase evolution cycle for testing.
    """

    @phases [
      :analysis,
      :pattern_discovery,
      :qdp_elimination,
      :propagation,
      :validation,
      :documentation
    ]

    defstruct [
      :id,
      :started_at,
      :current_phase,
      :phase_index,
      :phase_results,
      :metrics,
      :status,
      :error
    ]

    @type t :: %__MODULE__{
      id: String.t(),
      started_at: DateTime.t(),
      current_phase: atom(),
      phase_index: integer(),
      phase_results: map(),
      metrics: map(),
      status: :pending | :running | :completed | :failed | :rolled_back,
      error: term() | nil
    }

    def new do
      %__MODULE__{
        id: "evolution-#{:rand.uniform(100_000)}",
        started_at: DateTime.utc_now(),
        current_phase: :analysis,
        phase_index: 0,
        phase_results: %{},
        metrics: %{
          start_memory: :erlang.memory(:total),
          phase_durations: %{}
        },
        status: :pending,
        error: nil
      }
    end

    def start(cycle) do
      %{cycle | status: :running}
    end

    def execute_phase(cycle, opts \\ []) do
      simulate_failure = Keyword.get(opts, :simulate_failure, false)
      failure_phase = Keyword.get(opts, :failure_phase, nil)

      current = Enum.at(@phases, cycle.phase_index)

      if simulate_failure and current == failure_phase do
        fail_phase(cycle, "Simulated failure in #{current} phase")
      else
        phase_start = System.monotonic_time(:microsecond)

        result = execute_phase_logic(current, cycle, opts)

        phase_end = System.monotonic_time(:microsecond)
        duration_us = phase_end - phase_start

        updated_metrics = put_in(
          cycle.metrics,
          [:phase_durations, current],
          duration_us
        )

        updated_results = Map.put(cycle.phase_results, current, result)

        %{cycle |
          phase_results: updated_results,
          metrics: updated_metrics
        }
        |> advance_phase()
      end
    end

    def advance_phase(cycle) do
      next_index = cycle.phase_index + 1

      if next_index >= length(@phases) do
        %{cycle | status: :completed}
      else
        %{cycle |
          phase_index: next_index,
          current_phase: Enum.at(@phases, next_index)
        }
      end
    end

    def fail_phase(cycle, error) do
      %{cycle |
        status: :failed,
        error: error
      }
    end

    def rollback(cycle) do
      # Simulate rollback by reverting phase results
      %{cycle |
        status: :rolled_back,
        phase_results: %{},
        current_phase: :analysis,
        phase_index: 0
      }
    end

    def phases, do: @phases

    # Phase-specific logic
    defp execute_phase_logic(:analysis, _cycle, _opts) do
      # Simulate platform analysis
      %{
        compilation_warnings: :rand.uniform(50),
        todo_count: :rand.uniform(100),
        credo_violations: :rand.uniform(80),
        test_pass_rate: 0.9 + :rand.uniform() * 0.1,
        health_score: 70 + :rand.uniform(30)
      }
    end

    defp execute_phase_logic(:pattern_discovery, cycle, _opts) do
      analysis = cycle.Map.get(phase_results, :analysis) || %{}

      # Discover patterns based on analysis
      patterns = [
        %{type: :warning_fix, count: div(Map.get(analysis, :compilation_warnings) || 10, 5)},
        %{type: :todo_resolution, count: div(Map.get(analysis, :todo_count) || 10, 10)},
        %{type: :credo_fix, count: div(Map.get(analysis, :credo_violations) || 10, 8)}
      ]

      %{
        discovered_patterns: patterns,
        total_patterns: length(patterns),
        estimated_improvement: 15 + :rand.uniform(20)
      }
    end

    defp execute_phase_logic(:qdp_elimination, cycle, opts) do
      elimination_count = Keyword.get(opts, :elimination_target, 10)
      patterns = cycle.Map.get(phase_results, :pattern_discovery)[:discovered_patterns] || []

      eliminated = Enum.take(patterns, min(length(patterns), elimination_count))

      %{
        eliminated_patterns: eliminated,
        qdp_before: 100,
        qdp_after: max(0, 100 - length(eliminated) * 5),
        success_rate: 0.9 + :rand.uniform() * 0.1
      }
    end

    defp execute_phase_logic(:propagation, cycle, _opts) do
      elimination = cycle.Map.get(phase_results, :qdp_elimination) || %{}
      patterns = Map.get(elimination, :eliminated_patterns) || []

      propagation_results = Enum.map(patterns, fn pattern ->
        %{
          pattern: pattern,
          target_domains: [:osint, :storage, :web],
          success: :rand.uniform() > 0.1
        }
      end)

      %{
        propagation_results: propagation_results,
        success_count: Enum.count(propagation_results, & &1.success),
        total_propagations: length(propagation_results) * 3
      }
    end

    defp execute_phase_logic(:validation, _cycle, _opts) do
      # Simulate quality gate validation
      %{
        compilation_passed: true,
        tests_passed: :rand.uniform() > 0.05,
        credo_passed: :rand.uniform() > 0.1,
        quality_score: 80 + :rand.uniform(20)
      }
    end

    defp execute_phase_logic(:documentation, cycle, _opts) do
      # Simulate session context documentation
      %{
        session_id: cycle.id,
        documented_at: DateTime.utc_now(),
        phases_completed: cycle.phase_index + 1,
        total_duration_us: Enum.sum(Map.values(cycle.Map.get(metrics, :phase_durations) || %{}))
      }
    end
  end

  # ============================================================================
  # Test Setup
  # ============================================================================

  setup do
    {:ok, %{cycle: EvolutionCycleSimulator.new()}}
  end

  # ============================================================================
  # Full Cycle Tests
  # ============================================================================

  describe "full evolution cycle tests" do
    @tag :integration
    test "complete 6-phase evolution cycle executes successfully", %{cycle: cycle} do
      # Execute all phases
      cycle = EvolutionCycleSimulator.start(cycle)

      final_cycle = Enum.reduce(1..6, cycle, fn _, acc_cycle ->
        if acc_cycle.status == :running do
          EvolutionCycleSimulator.execute_phase(acc_cycle)
        else
          acc_cycle
        end
      end)

      # Verify completion
      assert final_cycle.status == :completed
      assert map_size(final_cycle.phase_results) == 6

      # Verify all phases have results
      for phase <- EvolutionCycleSimulator.phases() do
        assert Map.has_key?(final_cycle.phase_results, phase),
          "Missing result for phase: #{phase}"
      end

      # Verify metrics were collected
      assert final_cycle.Map.get(metrics, :phase_durations) != nil
      assert map_size(final_cycle.Map.get(metrics, :phase_durations)) == 6
    end

    @tag :integration
    test "evolution cycle maintains phase order", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)
      expected_phases = EvolutionCycleSimulator.phases()

      # Track phase execution order
      {final_cycle, executed_phases} = Enum.reduce(1..6, {cycle, []}, fn _, {acc_cycle, phases} ->
        if acc_cycle.status == :running do
          current_phase = acc_cycle.current_phase
          updated_cycle = EvolutionCycleSimulator.execute_phase(acc_cycle)
          {updated_cycle, phases ++ [current_phase]}
        else
          {acc_cycle, phases}
        end
      end)

      assert final_cycle.status == :completed
      assert executed_phases == expected_phases
    end

    @tag :integration
    test "evolution cycle collects timing metrics", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      final_cycle = Enum.reduce(1..6, cycle, fn _, acc_cycle ->
        if acc_cycle.status == :running do
          EvolutionCycleSimulator.execute_phase(acc_cycle)
        else
          acc_cycle
        end
      end)

      # Verify all phase durations were recorded
      durations = final_cycle.Map.get(metrics, :phase_durations)
      assert map_size(durations) == 6

      # All durations should be positive
      for {phase, duration} <- durations do
        assert duration > 0, "Phase #{phase} has non-positive duration"
      end

      # Total duration should be sum of phases
      total = Enum.sum(Map.values(durations))
      doc_result = final_cycle.Map.get(phase_results, :documentation)
      assert Map.get(doc_result, :total_duration_us) == total
    end
  end

  # ============================================================================
  # Phase Transition Tests
  # ============================================================================

  describe "phase transition tests" do
    @tag :integration
    test "analysis phase produces valid results", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)
      cycle = EvolutionCycleSimulator.execute_phase(cycle)

      result = cycle.Map.get(phase_results, :analysis)

      assert is_integer(Map.get(result, :compilation_warnings))
      assert is_integer(Map.get(result, :todo_count))
      assert is_integer(Map.get(result, :credo_violations))
      assert is_float(Map.get(result, :test_pass_rate))
      assert Map.get(result, :test_pass_rate) >= 0.0 and Map.get(result, :test_pass_rate) <= 1.0
      assert is_number(Map.get(result, :health_score))
    end

    @tag :integration
    test "pattern discovery uses analysis results", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute analysis
      cycle = EvolutionCycleSimulator.execute_phase(cycle)
      analysis = cycle.Map.get(phase_results, :analysis)

      # Execute pattern discovery
      cycle = EvolutionCycleSimulator.execute_phase(cycle)
      discovery = cycle.Map.get(phase_results, :pattern_discovery)

      assert is_list(Map.get(discovery, :discovered_patterns))
      assert Map.get(discovery, :total_patterns) == length(Map.get(discovery, :discovered_patterns))

      # Patterns should relate to analysis findings
      assert Map.get(discovery, :estimated_improvement) > 0
    end

    @tag :integration
    test "QDP elimination uses discovered patterns", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute through QDP elimination
      cycle = Enum.reduce(1..3, cycle, fn _, acc ->
        EvolutionCycleSimulator.execute_phase(acc)
      end)

      elimination = cycle.Map.get(phase_results, :qdp_elimination)

      assert is_list(Map.get(elimination, :eliminated_patterns))
      assert is_integer(Map.get(elimination, :qdp_before))
      assert is_integer(Map.get(elimination, :qdp_after))
      assert Map.get(elimination, :qdp_after) <= Map.get(elimination, :qdp_before)
      assert Map.get(elimination, :success_rate) >= 0.0 and Map.get(elimination, :success_rate) <= 1.0
    end

    @tag :integration
    test "propagation spreads patterns to domains", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute through propagation
      cycle = Enum.reduce(1..4, cycle, fn _, acc ->
        EvolutionCycleSimulator.execute_phase(acc)
      end)

      propagation = cycle.Map.get(phase_results, :propagation)

      assert is_list(Map.get(propagation, :propagation_results))
      assert is_integer(Map.get(propagation, :success_count))
      assert is_integer(Map.get(propagation, :total_propagations))
    end

    @tag :integration
    test "validation checks quality gates", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute through validation
      cycle = Enum.reduce(1..5, cycle, fn _, acc ->
        EvolutionCycleSimulator.execute_phase(acc)
      end)

      validation = cycle.Map.get(phase_results, :validation)

      assert is_boolean(Map.get(validation, :compilation_passed))
      assert is_boolean(Map.get(validation, :tests_passed))
      assert is_boolean(Map.get(validation, :credo_passed))
      assert is_number(Map.get(validation, :quality_score))
    end
  end

  # ============================================================================
  # Failure and Recovery Tests
  # ============================================================================

  describe "failure and recovery tests" do
    @tag :integration
    test "cycle fails gracefully on phase error", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute with simulated failure
      final_cycle = EvolutionCycleSimulator.execute_phase(cycle,
        simulate_failure: true,
        failure_phase: :analysis
      )

      assert final_cycle.status == :failed
      assert final_cycle.error != nil
      assert String.contains?(final_cycle.error, "analysis")
    end

    @tag :integration
    test "cycle can fail at any phase", %{cycle: cycle} do
      for failure_phase <- EvolutionCycleSimulator.phases() do
        cycle = EvolutionCycleSimulator.new()
        cycle = EvolutionCycleSimulator.start(cycle)

        # Execute phases until failure
        final_cycle = Enum.reduce_while(1..6, cycle, fn _, acc_cycle ->
          if acc_cycle.status == :running do
            result = EvolutionCycleSimulator.execute_phase(acc_cycle,
              simulate_failure: true,
              failure_phase: failure_phase
            )

            if result.status == :failed do
              {:halt, result}
            else
              {:cont, result}
            end
          else
            {:halt, acc_cycle}
          end
        end)

        assert final_cycle.status == :failed
        assert String.contains?(final_cycle.error, to_string(failure_phase))
      end
    end

    @tag :integration
    test "rollback resets cycle state", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute some phases
      cycle = Enum.reduce(1..3, cycle, fn _, acc ->
        EvolutionCycleSimulator.execute_phase(acc)
      end)

      assert cycle.phase_index == 3
      assert map_size(cycle.phase_results) == 3

      # Perform rollback
      rolled_back = EvolutionCycleSimulator.rollback(cycle)

      assert rolled_back.status == :rolled_back
      assert rolled_back.phase_index == 0
      assert rolled_back.current_phase == :analysis
      assert rolled_back.phase_results == %{}
    end

    @tag :integration
    test "rolled back cycle can be restarted", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute, fail, rollback, restart
      cycle = EvolutionCycleSimulator.execute_phase(cycle)
      cycle = EvolutionCycleSimulator.fail_phase(cycle, "Test failure")
      cycle = EvolutionCycleSimulator.rollback(cycle)

      # Restart from beginning
      cycle = %{cycle | status: :running}
      cycle = EvolutionCycleSimulator.execute_phase(cycle)

      assert cycle.phase_index == 1
      assert cycle.current_phase == :pattern_discovery
      assert Map.has_key?(cycle.phase_results, :analysis)
    end
  end

  # ============================================================================
  # QDP Elimination Workflow Tests
  # ============================================================================

  describe "QDP elimination workflow tests" do
    @tag :integration
    test "QDP elimination reduces technical debt", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute through QDP elimination with specific target
      cycle = cycle
      |> EvolutionCycleSimulator.execute_phase()
      |> EvolutionCycleSimulator.execute_phase()
      |> EvolutionCycleSimulator.execute_phase(elimination_target: 15)

      elimination = cycle.Map.get(phase_results, :qdp_elimination)

      # Verify debt reduction
      assert Map.get(elimination, :qdp_after) < Map.get(elimination, :qdp_before)

      reduction_rate = (Map.get(elimination, :qdp_before) - Map.get(elimination, :qdp_after)) / Map.get(elimination, :qdp_before)
      assert reduction_rate > 0, "No QDP reduction occurred"
    end

    @tag :integration
    test "elimination respects target quota", %{cycle: cycle} do
      targets = [5, 10, 20]

      for target <- targets do
        cycle = EvolutionCycleSimulator.new()
        cycle = EvolutionCycleSimulator.start(cycle)

        cycle = cycle
        |> EvolutionCycleSimulator.execute_phase()
        |> EvolutionCycleSimulator.execute_phase()
        |> EvolutionCycleSimulator.execute_phase(elimination_target: target)

        elimination = cycle.Map.get(phase_results, :qdp_elimination)

        # Eliminated count should not exceed target (may be less if fewer patterns)
        assert length(Map.get(elimination, :eliminated_patterns)) <= target
      end
    end
  end

  # ============================================================================
  # Performance Tests
  # ============================================================================

  describe "performance tests" do
    @tag :integration
    test "full cycle completes within time limit", %{cycle: cycle} do
      start_time = System.monotonic_time(:millisecond)

      cycle = EvolutionCycleSimulator.start(cycle)

      final_cycle = Enum.reduce(1..6, cycle, fn _, acc_cycle ->
        if acc_cycle.status == :running do
          EvolutionCycleSimulator.execute_phase(acc_cycle)
        else
          acc_cycle
        end
      end)

      end_time = System.monotonic_time(:millisecond)
      duration_ms = end_time - start_time

      assert final_cycle.status == :completed
      assert duration_ms < 10_000, "Cycle took #{duration_ms}ms, exceeds 10s limit"
    end

    @tag :integration
    test "multiple concurrent cycles execute correctly" do
      concurrency = 5

      tasks = for _ <- 1..concurrency do
        Task.async(fn ->
          cycle = EvolutionCycleSimulator.new()
          cycle = EvolutionCycleSimulator.start(cycle)

          Enum.reduce(1..6, cycle, fn _, acc_cycle ->
            if acc_cycle.status == :running do
              EvolutionCycleSimulator.execute_phase(acc_cycle)
            else
              acc_cycle
            end
          end)
        end)
      end

      results = Task.await_many(tasks, 30_000)

      # All cycles should complete
      for result <- results do
        assert result.status == :completed
      end

      # Each cycle should have unique ID
      ids = Enum.map(results, & &1.id)
      assert length(Enum.uniq(ids)) == concurrency
    end
  end

  # ============================================================================
  # Metrics Validation Tests
  # ============================================================================

  describe "metrics validation tests" do
    @tag :integration
    test "analysis metrics are within valid ranges", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)
      cycle = EvolutionCycleSimulator.execute_phase(cycle)

      result = cycle.Map.get(phase_results, :analysis)

      assert Map.get(result, :compilation_warnings) >= 0
      assert Map.get(result, :todo_count) >= 0
      assert Map.get(result, :credo_violations) >= 0
      assert Map.get(result, :test_pass_rate) >= 0.0 and Map.get(result, :test_pass_rate) <= 1.0
      assert Map.get(result, :health_score) >= 0 and Map.get(result, :health_score) <= 100
    end

    @tag :integration
    test "propagation success rate is calculated correctly", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      # Execute through propagation
      cycle = Enum.reduce(1..4, cycle, fn _, acc ->
        EvolutionCycleSimulator.execute_phase(acc)
      end)

      propagation = cycle.Map.get(phase_results, :propagation)

      if length(Map.get(propagation, :propagation_results)) > 0 do
        expected_success_count = Enum.count(Map.get(propagation, :propagation_results), & &1.success)
        assert Map.get(propagation, :success_count) == expected_success_count
      end
    end

    @tag :integration
    test "documentation captures complete metrics", %{cycle: cycle} do
      cycle = EvolutionCycleSimulator.start(cycle)

      final_cycle = Enum.reduce(1..6, cycle, fn _, acc_cycle ->
        if acc_cycle.status == :running do
          EvolutionCycleSimulator.execute_phase(acc_cycle)
        else
          acc_cycle
        end
      end)

      doc = final_cycle.Map.get(phase_results, :documentation)

      assert Map.get(doc, :session_id) == final_cycle.id
      assert Map.get(doc, :documented_at) != nil
      assert Map.get(doc, :phases_completed) == 6
      assert Map.get(doc, :total_duration_us) > 0
    end
  end
end
