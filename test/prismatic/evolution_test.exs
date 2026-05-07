defmodule Prismatic.EvolutionTest do
  @moduledoc """
  Comprehensive test suite for the Evolution Engine.

  Tests all components of the Evolution system including analysis, execution,
  coordination, telemetry, and AIAD integration.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.Evolution
  alias Prismatic.Evolution.{Analyzer, Coordination, Executor, Telemetry}

  describe "Evolution.analyze/1" do
    test "returns analysis with health score" do
      assert {:ok, analysis} = Evolution.analyze(skip_tests: true)

      assert is_map(analysis)
      assert Map.has_key?(analysis, :overall_health)
      assert Map.has_key?(analysis, :recommendations)
      assert Map.has_key?(analysis, :compilation)
      assert Map.has_key?(analysis, :credo)
      assert Map.has_key?(analysis, :todos)
      assert Map.has_key?(analysis, :aiad)

      # Health score should be between 0.0 and 1.0
      assert analysis.overall_health >= 0.0
      assert analysis.overall_health <= 1.0

      # Recommendations should be a list
      assert is_list(analysis.recommendations)
    end

    test "compilation analysis captures warnings correctly" do
      {:ok, analysis} = Evolution.analyze(skip_tests: true)

      compilation = analysis.compilation
      assert Map.has_key?(compilation, :status)
      assert Map.has_key?(compilation, :warning_count)
      assert is_integer(compilation.warning_count)
      assert compilation.warning_count >= 0
    end

    test "credo analysis captures violations" do
      {:ok, analysis} = Evolution.analyze(skip_tests: true)

      credo = analysis.credo
      assert Map.has_key?(credo, :status)
      assert Map.has_key?(credo, :total_issues)
      assert Map.has_key?(credo, :by_priority)
      assert is_integer(credo.total_issues)
      assert credo.total_issues >= 0
    end

    test "todo analysis captures TODO debt" do
      {:ok, analysis} = Evolution.analyze(skip_tests: true)

      todos = analysis.todos
      assert Map.has_key?(todos, :total)
      assert Map.has_key?(todos, :with_ticket)
      assert Map.has_key?(todos, :without_ticket)
      assert is_integer(todos.total)
      assert todos.total >= 0
      assert todos.with_ticket + todos.without_ticket == todos.total
    end

    test "aiad analysis checks registry status" do
      {:ok, analysis} = Evolution.analyze(skip_tests: true)

      aiad = analysis.aiad
      assert Map.has_key?(aiad, :status)
      assert aiad.status in [:available, :missing, :invalid, :error]
    end
  end

  describe "Evolution.quick_check/1" do
    test "provides fast analysis" do
      start_time = System.monotonic_time(:millisecond)
      assert {:ok, results} = Evolution.quick_check()
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 30 seconds
      assert duration < 30_000

      assert Map.has_key?(results, :compilation)
      assert Map.has_key?(results, :todos)
    end
  end

  describe "Evolution.evolve/1" do
    @tag timeout: 120_000
    test "full evolution cycle completes successfully" do
      assert {:ok, result} = Evolution.evolve(skip_tests: true)

      assert Map.has_key?(result, :analysis)
      assert Map.has_key?(result, :execution)
      assert Map.has_key?(result, :summary)

      analysis = result.analysis
      assert is_float(analysis.overall_health)

      execution = result.execution
      assert is_list(execution)
      assert not Enum.empty?(execution)

      summary = result.summary
      assert Map.has_key?(summary, :duration_ms)
      assert Map.has_key?(summary, :completed_at)
    end

    test "respects skip_tests option" do
      assert {:ok, result} = Evolution.evolve(skip_tests: true)

      analysis = result.analysis
      assert analysis.tests.status == :skipped
    end
  end

  describe "Evolution.health_score/1" do
    test "returns numeric health score" do
      assert {:ok, score} = Evolution.health_score()
      assert is_float(score)
      assert score >= 0.0
      assert score <= 1.0
    end
  end

  describe "Analyzer module" do
    test "analyze/1 with various options" do
      # Test with skip_tests
      {:ok, analysis1} = Analyzer.analyze(skip_tests: true)
      assert analysis1.tests.status == :skipped

      # Test with verbose (shouldn't break)
      {:ok, analysis2} = Analyzer.analyze(skip_tests: true, verbose: true)
      assert is_map(analysis2)
    end

    test "quick_analyze/1 is faster than full analyze" do
      start1 = System.monotonic_time(:millisecond)
      {:ok, _quick} = Analyzer.quick_analyze()
      quick_duration = System.monotonic_time(:millisecond) - start1

      start2 = System.monotonic_time(:millisecond)
      {:ok, _full} = Analyzer.analyze(skip_tests: true)
      full_duration = System.monotonic_time(:millisecond) - start2

      # Quick analysis should be faster
      assert quick_duration < full_duration
    end

    property "health score calculation is deterministic" do
      check all warning_count <- integer(0..50),
                credo_issues <- integer(0..100),
                todo_count <- integer(0..200) do
        # Mock results
        mock_results = %{
          compilation: %{warning_count: warning_count},
          credo: %{total_issues: credo_issues, by_priority: %{high: 0, normal: credo_issues, low: 0}},
          todos: %{total: todo_count, without_ticket: div(todo_count, 2)},
          tests: %{status: :pass},
          aiad: %{status: :available, stale: false}
        }

        # Calculate health score multiple times
        score1 = calculate_mock_health(mock_results)
        score2 = calculate_mock_health(mock_results)

        # Should be deterministic
        assert score1 == score2
        assert score1 >= 0.0
        assert score1 <= 1.0
      end
    end
  end

  describe "Executor module" do
    test "execute_phase/3 handles different phases" do
      mock_analysis = %{
        overall_health: 0.8,
        recommendations: [
          %{priority: :low, category: :format, action: "mix format"}
        ]
      }

      # Test format phase
      result = Executor.execute_phase(:format, mock_analysis, [])
      assert Map.has_key?(result, :phase)
      assert Map.has_key?(result, :status)
      assert Map.has_key?(result, :duration_ms)
      assert result.phase == :format
      assert result.status in [:success, :partial, :failed, :skipped]
    end

    test "execute/2 creates execution plan" do
      mock_analysis = %{
        overall_health: 0.7,
        recommendations: [
          %{priority: :medium, category: :aiad, action: "./.aiad/bin/aiad index"}
        ],
        aiad: %{status: :available, stale: true}
      }

      assert {:ok, results} = Executor.execute(mock_analysis, [])
      assert is_list(results)
      assert not Enum.empty?(results)

      # Should include report phase
      report_phase = Enum.find(results, &(&1.phase == :report))
      assert report_phase
      assert report_phase.status in [:success, :partial, :failed]
    end
  end

  describe "Coordination module" do
    setup do
      # Start coordination server for testing
      {:ok, pid} = Coordination.start_link(telemetry_enabled: false)

      on_exit(fn ->
        if Process.alive?(pid) do
          GenServer.stop(pid)
        end
      end)

      :ok
    end

    test "status/0 returns coordination info" do
      status = Coordination.status()

      assert Map.has_key?(status, :coordination_status)
      assert Map.has_key?(status, :active_sessions)
      assert Map.has_key?(status, :subscribed_agents)
      assert status.coordination_status == :active
    end

    test "start_session/1 creates new session" do
      assert {:ok, session_id} = Coordination.start_session(mode: "test")
      assert is_binary(session_id)

      status = Coordination.status()
      assert status.active_sessions == 1
    end

    test "subscribe_agent/2 registers agent" do
      agent_id = "test-agent-123"
      assert :ok = Coordination.subscribe_agent(agent_id, ["analysis", "execution"])

      status = Coordination.status()
      assert status.subscribed_agents == 1
    end

    test "trigger_from_agent/2 starts coordinated evolution" do
      agent_id = "evolution-test-agent"

      # This test might take longer, so we use a reasonable timeout
      assert {:ok, session_id} = Coordination.trigger_from_agent(agent_id, skip_tests: true)
      assert is_binary(session_id)
    end
  end

  describe "Telemetry module" do
    test "setup/0 initializes handlers" do
      assert :ok = Telemetry.setup()

      # Verify handlers are attached (this is a bit tricky to test)
      handlers = :telemetry.list_handlers([])
      evolution_handlers = Enum.filter(handlers, &String.contains?(&1.id, "evolution"))
      assert not Enum.empty?(evolution_handlers)
    end

    test "cycle_started/2 emits telemetry" do
      # Set up a test telemetry handler
      test_pid = self()

      :telemetry.attach(
        "test-evolution-started",
        [:evolution, :cycle, :started],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      session_data = %{id: "test-session", mode: "test"}
      Telemetry.cycle_started(session_data, [])

      assert_receive {:telemetry, [:evolution, :cycle, :started], measurements, metadata}, 1000

      assert Map.has_key?(measurements, :timestamp)
      assert Map.has_key?(metadata, :session_id)
      assert metadata.session_id == "test-session"

      :telemetry.detach("test-evolution-started")
    end

    test "get_metrics_summary/0 returns metrics structure" do
      summary = Telemetry.get_metrics_summary()

      assert Map.has_key?(summary, :cycles_completed_today)
      assert Map.has_key?(summary, :average_health_improvement)
      assert Map.has_key?(summary, :quality_trends)
    end
  end

  describe "Integration tests" do
    @tag integration: true
    test "full evolution with telemetry and coordination" do
      # Start coordination
      {:ok, _coord_pid} = Coordination.start_link(telemetry_enabled: true)

      # Setup telemetry
      Telemetry.setup()

      # Set up telemetry collector
      test_pid = self()
      telemetry_events = []

      :telemetry.attach_many(
        "test-evolution-integration",
        [
          [:evolution, :cycle, :started],
          [:evolution, :analysis, :completed],
          [:evolution, :execution, :completed],
          [:evolution, :cycle, :completed]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry, event, measurements, metadata})
        end,
        nil
      )

      # Trigger evolution through coordination
      {:ok, session_id} = Coordination.trigger_from_agent("integration-test-agent", skip_tests: true)

      # Verify telemetry events were emitted
      assert_receive {:telemetry, [:evolution, :cycle, :started], _, metadata1}, 5000
      assert metadata1.session_id

      # Wait for completion (may take a while)
      assert_receive {:telemetry, [:evolution, :cycle, :completed], _, metadata2}, 60_000
      assert metadata2.session_id

      :telemetry.detach("test-evolution-integration")
    end

    @tag integration: true
    test "AIAD command integration" do
      # Test that the AIAD command specification is valid
      cmd_path = ".aiad/commands/evolve.cmd.md"
      assert File.exists?(cmd_path)

      content = File.read!(cmd_path)
      assert String.contains?(content, "command-spec:")
      assert String.contains?(content, "name: evolve")
      assert String.contains?(content, "authority: supreme")
    end

    @tag integration: true
    test "Agent specification integration" do
      # Test that agent specifications are valid
      analyzer_path = ".aiad/agents/evolution-analyzer-specialist.agent.md"
      executor_path = ".aiad/agents/evolution-executor-specialist.agent.md"

      assert File.exists?(analyzer_path)
      assert File.exists?(executor_path)

      analyzer_content = File.read!(analyzer_path)
      assert String.contains?(analyzer_content, "agent-spec:")
      assert String.contains?(analyzer_content, "evolution-analyzer-specialist")

      executor_content = File.read!(executor_path)
      assert String.contains?(executor_content, "agent-spec:")
      assert String.contains?(executor_content, "evolution-executor-specialist")
    end
  end

  describe "Error handling" do
    test "graceful handling of missing dependencies" do
      # Test when Credo is not available
      original_path = System.get_env("PATH")

      try do
        # Remove mix from PATH temporarily
        System.put_env("PATH", "")

        # Should still work but with limited functionality
        {:ok, result} = Analyzer.quick_analyze()
        assert Map.has_key?(result, :compilation)
      after
        System.put_env("PATH", original_path)
      end
    end

    test "handles invalid input gracefully" do
      # Test with invalid options
      {:ok, result} = Evolution.analyze(invalid_option: true, skip_tests: true)
      assert Map.has_key?(result, :overall_health)
    end
  end

  describe "Performance requirements" do
    @tag performance: true
    test "quick_check meets performance targets" do
      start_time = System.monotonic_time(:millisecond)
      {:ok, _result} = Evolution.quick_check()
      duration = System.monotonic_time(:millisecond) - start_time

      # Should complete in under 30 seconds
      assert duration < 30_000
    end

    @tag performance: true
    test "memory usage stays within bounds" do
      # Get initial memory usage
      {:memory, initial_memory} = Process.info(self(), :memory)

      # Run analysis
      {:ok, _result} = Evolution.analyze(skip_tests: true)

      # Check memory after
      {:memory, final_memory} = Process.info(self(), :memory)
      memory_diff = final_memory - initial_memory

      # Should not use more than 100MB additional memory
      assert memory_diff < 100_000_000
    end
  end

  # ===========================================================================
  # Helper Functions
  # ===========================================================================

  defp calculate_mock_health(results) do
    # Simplified version of health calculation for testing
    compilation_score = max(0.0, 1.0 - results.compilation.warning_count * 0.02)
    credo_score = max(0.0, 1.0 - results.credo.total_issues * 0.01)
    todo_score = max(0.0, 1.0 - results.todos.without_ticket * 0.01)
    test_score = if(results.tests.status == :pass, do: 1.0, else: 0.0)
    aiad_score = if(results.aiad.status == :available and not results.aiad.stale, do: 1.0, else: 0.8)

    # Weighted average
    0.3 * compilation_score + 0.25 * credo_score + 0.1 * todo_score + 0.25 * test_score + 0.1 * aiad_score
  end
end
