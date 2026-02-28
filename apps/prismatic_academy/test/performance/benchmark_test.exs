defmodule PrismaticAcademy.BenchmarkTest do
  @moduledoc """
  Performance benchmarks for Academy functionality.

  Validates that Academy meets performance requirements:
  - API response time < 100ms for most operations
  - Session creation < 2s
  - Evidence recording < 500ms
  - Memory usage within acceptable limits
  """

  use PrismaticAcademy.CaseTest

  @tag :performance
  describe "API Performance Benchmarks" do
    test "list_cases/0 responds within 100ms", %{} do
      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.list_cases()
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 100,
             "list_cases took #{execution_time}ms, must be < 100ms"
    end

    test "get_case/1 responds within 100ms", %{} do
      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.get_case("osint-signal-synthesis")
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 100,
             "get_case took #{execution_time}ms, must be < 100ms"
    end

    test "health_check/0 responds within 50ms", %{} do
      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.health_check()
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 50,
             "health_check took #{execution_time}ms, must be < 50ms"
    end
  end

  @tag :performance
  describe "Session Performance Benchmarks" do
    test "start_case_session/2 completes within 2 seconds", %{} do
      user_id = "perf_test_user_#{:rand.uniform(1000)}"

      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis")
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 2000,
             "start_case_session took #{execution_time}ms, must be < 2000ms"
    end

    test "record_evidence/2 completes within 500ms", %{session_id: session_id} do
      evidence = build_evidence()

      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.record_evidence(session_id, evidence)
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 500,
             "record_evidence took #{execution_time}ms, must be < 500ms"
    end

    test "get_session/1 responds within 100ms", %{session_id: session_id} do
      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.get_session(session_id)
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 100,
             "get_session took #{execution_time}ms, must be < 100ms"
    end
  end

  @tag :performance
  describe "Memory Usage Benchmarks" do
    test "list_cases/0 uses reasonable memory", %{} do
      {result, memory_used} =
        measure_memory_usage(fn ->
          PrismaticAcademy.list_cases()
        end)

      assert match?({:ok, _}, result)
      # Should use less than 1MB for listing cases
      assert memory_used < 1_048_576,
             "list_cases used #{memory_used} bytes, should be < 1MB"
    end

    test "session creation uses reasonable memory", %{} do
      user_id = "mem_test_user_#{:rand.uniform(1000)}"

      {result, memory_used} =
        measure_memory_usage(fn ->
          PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis")
        end)

      assert match?({:ok, _}, result)
      # Should use less than 5MB for session creation
      assert memory_used < 5_242_880,
             "Session creation used #{memory_used} bytes, should be < 5MB"
    end

    test "evidence recording uses reasonable memory", %{session_id: session_id} do
      evidence = build_evidence()

      {result, memory_used} =
        measure_memory_usage(fn ->
          PrismaticAcademy.record_evidence(session_id, evidence)
        end)

      assert match?({:ok, _}, result)
      # Should use less than 2MB for evidence recording
      assert memory_used < 2_097_152,
             "Evidence recording used #{memory_used} bytes, should be < 2MB"
    end
  end

  @tag :performance
  describe "Concurrent Load Benchmarks" do
    test "handles multiple simultaneous sessions", %{} do
      # Create 10 concurrent sessions
      tasks =
        Enum.map(1..10, fn i ->
          Task.async(fn ->
            user_id = "concurrent_user_#{i}"
            start_time = :os.timestamp()

            result = PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis")

            end_time = :os.timestamp()
            execution_time = :timer.now_diff(end_time, start_time) / 1000

            {result, execution_time}
          end)
        end)

      results = Task.await_many(tasks, 10_000)

      # All sessions should succeed
      Enum.each(results, fn {result, execution_time} ->
        assert match?({:ok, _}, result)
        # Even under load, should complete within 5 seconds
        assert execution_time < 5000,
               "Concurrent session took #{execution_time}ms, should be < 5000ms"
      end)

      # Average time should still be reasonable
      avg_time =
        results
        |> Enum.map(fn {_result, time} -> time end)
        |> Enum.sum()
        |> Kernel./(length(results))

      assert avg_time < 3000,
             "Average concurrent session time #{avg_time}ms should be < 3000ms"
    end

    test "handles concurrent evidence recording", %{} do
      # Set up session
      user_id = "evidence_load_user"
      {:ok, session_info} = PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis")

      # Record 20 evidence items concurrently
      tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            evidence = build_evidence(%{"type" => "load_test_evidence_#{i}"})
            start_time = :os.timestamp()

            result = PrismaticAcademy.record_evidence(session_info.session_id, evidence)

            end_time = :os.timestamp()
            execution_time = :timer.now_diff(end_time, start_time) / 1000

            {result, execution_time}
          end)
        end)

      results = Task.await_many(tasks, 15_000)

      # All evidence should be recorded successfully
      Enum.each(results, fn {result, execution_time} ->
        assert match?({:ok, _}, result)

        assert execution_time < 2000,
               "Concurrent evidence recording took #{execution_time}ms, should be < 2000ms"
      end)
    end
  end

  @tag :performance
  describe "Analytics Performance Benchmarks" do
    test "get_analytics/0 responds within 200ms with data", %{} do
      # First, create some test data
      user_id = "analytics_test_user"
      {:ok, session_info} = PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis")

      # Record some evidence
      evidence = build_evidence()
      {:ok, _} = PrismaticAcademy.record_evidence(session_info.session_id, evidence)

      # Now test analytics performance
      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.get_analytics()
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 200,
             "get_analytics took #{execution_time}ms, should be < 200ms"
    end

    test "get_user_progress/1 responds within 150ms", %{user_id: user_id} do
      {result, execution_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.get_user_progress(user_id)
        end)

      assert match?({:ok, _}, result)

      assert execution_time < 150,
             "get_user_progress took #{execution_time}ms, should be < 150ms"
    end
  end

  @tag :performance
  describe "Stress Testing" do
    @tag :stress
    test "system remains stable under high load" do
      # This test runs only when specifically tagged
      # Create 100 sessions and record 1000 evidence items
      session_count = 100
      evidence_per_session = 10

      IO.puts(
        "Starting stress test: #{session_count} sessions, #{evidence_per_session} evidence each"
      )

      start_time = :os.timestamp()

      # Create sessions
      sessions =
        Enum.map(1..session_count, fn i ->
          user_id = "stress_user_#{i}"

          {:ok, session_info} =
            PrismaticAcademy.start_case_session(user_id, "osint-signal-synthesis")

          session_info.session_id
        end)

      # Record evidence for each session
      Enum.each(sessions, fn session_id ->
        Enum.each(1..evidence_per_session, fn j ->
          evidence = build_evidence(%{"type" => "stress_evidence_#{j}"})
          {:ok, _} = PrismaticAcademy.record_evidence(session_id, evidence)
        end)
      end)

      end_time = :os.timestamp()
      total_time = :timer.now_diff(end_time, start_time) / 1000

      IO.puts("Stress test completed in #{total_time}ms")

      # Should complete within 2 minutes even under extreme load
      assert total_time < 120_000,
             "Stress test took #{total_time}ms, should complete within 2 minutes"

      # System should still be responsive
      {_result, health_check_time} =
        measure_execution_time(fn ->
          PrismaticAcademy.health_check()
        end)

      assert health_check_time < 1000,
             "Health check after stress test took #{health_check_time}ms, should be < 1000ms"
    end
  end
end
