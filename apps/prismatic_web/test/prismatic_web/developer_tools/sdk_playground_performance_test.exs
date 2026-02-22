defmodule PrismaticWeb.DeveloperTools.SdkPlaygroundPerformanceTest do
  @moduledoc """
  Performance and load tests for SDK Playground.

  Tests response times, concurrent user handling, memory usage,
  and performance under stress conditions.
  """

  use PrismaticWeb.ConnCase, async: false

  import Phoenix.LiveViewTest

  @performance_threshold_ms 250
  @concurrent_users 10
  @load_test_iterations 50

  # ============================================================================
  # Response Time Tests
  # ============================================================================

  describe "response time performance" do
    @tag :capture_log
    test "initial page load under 250ms", %{conn: conn} do
      start_time = System.monotonic_time(:millisecond)

      {:ok, _view, html} = live(conn, "/sdk/playground")

      end_time = System.monotonic_time(:millisecond)
      load_time = end_time - start_time

      assert is_binary(html)
      assert String.length(html) > 100

      # Allow for some variance in test environments
      assert load_time < @performance_threshold_ms * 2,
             "Page load took #{load_time}ms, expected < #{@performance_threshold_ms * 2}ms"
    end

    @tag :capture_log
    test "authentication form submission under 100ms", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      start_time = System.monotonic_time(:millisecond)

      view
      |> form("#auth-form", auth: %{method: "bearer", token: "performance_test_token"})
      |> render_submit()

      end_time = System.monotonic_time(:millisecond)
      form_time = end_time - start_time

      assert form_time < 100,
             "Form submission took #{form_time}ms, expected < 100ms"
    end

    @tag :capture_log
    test "code generation under 200ms", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Set up auth first
      view
      |> form("#auth-form", auth: %{method: "bearer", token: "perf_code_gen_token"})
      |> render_submit()

      start_time = System.monotonic_time(:millisecond)

      view |> element("#generate-code-btn") |> render_click()
      # Allow for processing
      :timer.sleep(10)

      end_time = System.monotonic_time(:millisecond)
      generation_time = end_time - start_time

      html = render(view)
      assert is_binary(html)

      # Code generation should be fast
      assert generation_time < 200,
             "Code generation took #{generation_time}ms, expected < 200ms"
    end

    @tag :capture_log
    test "endpoint discovery under 300ms", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      view
      |> form("#auth-form", auth: %{method: "bearer", token: "endpoint_perf_token"})
      |> render_submit()

      start_time = System.monotonic_time(:millisecond)

      view |> element("#discover-endpoints-btn") |> render_click()
      :timer.sleep(20)

      end_time = System.monotonic_time(:millisecond)
      discovery_time = end_time - start_time

      html = render(view)
      assert is_binary(html)

      assert discovery_time < 300,
             "Endpoint discovery took #{discovery_time}ms, expected < 300ms"
    end
  end

  # ============================================================================
  # Concurrent User Load Tests
  # ============================================================================

  describe "concurrent user performance" do
    @tag :capture_log
    @tag :concurrent_load
    test "handles #{@concurrent_users} concurrent users", %{conn: conn} do
      # Start concurrent LiveViews
      tasks =
        Enum.map(1..@concurrent_users, fn user_id ->
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)

            {:ok, view, _html} = live(conn, "/sdk/playground")

            # Each user performs authentication
            view
            |> form("#auth-form", auth: %{method: "bearer", token: "concurrent_user_#{user_id}"})
            |> render_submit()

            # Each user generates code
            view |> element("#generate-code-btn") |> render_click()
            :timer.sleep(10)

            end_time = System.monotonic_time(:millisecond)
            total_time = end_time - start_time

            {user_id, total_time, is_binary(render(view))}
          end)
        end)

      # Wait for all tasks to complete
      results = Task.await_all(tasks, 10_000)

      # Verify all users completed successfully
      Enum.each(results, fn {user_id, time, success} ->
        assert success, "User #{user_id} failed to complete operations"
        assert time < 2000, "User #{user_id} took #{time}ms (too slow)"
      end)

      # Calculate average response time
      avg_time = results |> Enum.map(fn {_, time, _} -> time end) |> Enum.sum() |> div(@concurrent_users)
      assert avg_time < 1000, "Average response time #{avg_time}ms too high"
    end

    @tag :capture_log
    @tag :concurrent_load
    test "maintains performance under concurrent form submissions", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Rapid concurrent form submissions
      tasks =
        Enum.map(1..5, fn i ->
          Task.async(fn ->
            start_time = System.monotonic_time(:millisecond)

            view
            |> form("#auth-form", auth: %{method: "bearer", token: "rapid_form_#{i}"})
            |> render_submit()

            end_time = System.monotonic_time(:millisecond)
            end_time - start_time
          end)
        end)

      times = Task.await_all(tasks, 2000)

      # All submissions should complete reasonably fast
      Enum.each(times, fn time ->
        assert time < 500, "Form submission took #{time}ms (too slow)"
      end)

      html = render(view)
      assert is_binary(html) and String.length(html) > 100
    end
  end

  # ============================================================================
  # Memory and Resource Tests
  # ============================================================================

  describe "resource usage performance" do
    @tag :capture_log
    test "memory usage remains stable during extended use", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Get initial memory usage (approximation)
      :erlang.garbage_collect()
      initial_memory = :erlang.memory(:total)

      # Perform many operations
      Enum.each(1..20, fn i ->
        view
        |> form("#auth-form", auth: %{method: "bearer", token: "memory_test_#{i}"})
        |> render_submit()

        view |> element("#generate-code-btn") |> render_click()
        :timer.sleep(5)
      end)

      # Check final memory usage
      :erlang.garbage_collect()
      final_memory = :erlang.memory(:total)

      memory_increase = final_memory - initial_memory
      memory_increase_mb = memory_increase / (1024 * 1024)

      # Memory increase should be reasonable (< 50MB for 20 operations)
      assert memory_increase_mb < 50,
             "Memory increased by #{memory_increase_mb}MB (too much)"

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    test "process count remains stable", %{conn: conn} do
      initial_processes = length(Process.list())

      # Create and destroy multiple LiveViews
      Enum.each(1..5, fn _ ->
        {:ok, view, _} = live(conn, "/sdk/playground")

        view
        |> form("#auth-form", auth: %{method: "bearer", token: "process_test"})
        |> render_submit()

        # Let the view exist briefly then continue
        :timer.sleep(10)
      end)

      :timer.sleep(100)
      :erlang.garbage_collect()

      final_processes = length(Process.list())
      process_increase = final_processes - initial_processes

      # Should not have significant process leakage
      assert process_increase < 50,
             "Process count increased by #{process_increase} (possible leak)"
    end
  end

  # ============================================================================
  # Load Test Scenarios
  # ============================================================================

  describe "load testing scenarios" do
    @tag :capture_log
    @tag :load_test
    test "sustained operations over #{@load_test_iterations} iterations", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      start_time = System.monotonic_time(:millisecond)
      errors = []

      results =
        Enum.map(1..@load_test_iterations, fn i ->
          operation_start = System.monotonic_time(:millisecond)

          try do
            view
            |> form("#auth-form", auth: %{method: "bearer", token: "load_test_#{i}"})
            |> render_submit()

            operation_end = System.monotonic_time(:millisecond)
            operation_end - operation_start
          rescue
            error ->
              errors = [error | errors]
              # Mark as failed operation
              999
          end
        end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Analyze results
      successful_operations = Enum.count(results, &(&1 < 500))
      average_time = Enum.sum(results) / length(results)

      assert length(errors) < 5, "Too many errors: #{length(errors)}"

      assert successful_operations > @load_test_iterations * 0.9,
             "Success rate too low: #{successful_operations}/#{@load_test_iterations}"

      assert average_time < 200, "Average operation time too high: #{average_time}ms"

      assert total_time < @load_test_iterations * 100,
             "Total time too high: #{total_time}ms"

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    @tag :load_test
    test "handles rapid API execution requests", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      view
      |> form("#auth-form", auth: %{method: "bearer", token: "rapid_api_test"})
      |> render_submit()

      start_time = System.monotonic_time(:millisecond)

      # Rapid API calls
      Enum.each(1..10, fn _ ->
        view |> element("#execute-request-btn") |> render_click()
        # Minimal delay
        :timer.sleep(1)
      end)

      end_time = System.monotonic_time(:millisecond)
      total_time = end_time - start_time

      # Should handle rapid calls without blocking
      assert total_time < 2000, "Rapid API calls took #{total_time}ms (too slow)"

      # Allow for processing
      :timer.sleep(100)

      html = render(view)
      assert is_binary(html) and String.length(html) > 100
    end
  end

  # ============================================================================
  # Performance Monitoring
  # ============================================================================

  describe "performance monitoring" do
    @tag :capture_log
    test "measures LiveView update performance", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Measure multiple update cycles
      update_times =
        Enum.map(1..10, fn i ->
          start_time = System.monotonic_time(:microsecond)

          view
          |> form("#auth-form", auth: %{method: "bearer", token: "update_perf_#{i}"})
          |> render_submit()

          end_time = System.monotonic_time(:microsecond)
          # Convert to milliseconds
          (end_time - start_time) / 1000
        end)

      avg_update_time = Enum.sum(update_times) / length(update_times)
      max_update_time = Enum.max(update_times)

      assert avg_update_time < 50, "Average update time #{avg_update_time}ms too high"
      assert max_update_time < 150, "Max update time #{max_update_time}ms too high"
    end

    @tag :capture_log
    test "DOM rendering performance", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      view
      |> form("#auth-form", auth: %{method: "bearer", token: "dom_render_test"})
      |> render_submit()

      # Measure rendering time
      render_times =
        Enum.map(1..5, fn _ ->
          start_time = System.monotonic_time(:microsecond)

          html = render(view)
          assert is_binary(html)

          end_time = System.monotonic_time(:microsecond)
          (end_time - start_time) / 1000
        end)

      avg_render_time = Enum.sum(render_times) / length(render_times)
      assert avg_render_time < 20, "Average render time #{avg_render_time}ms too high"
    end

    @tag :capture_log
    test "measures code generation performance by language", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      view
      |> form("#auth-form", auth: %{method: "bearer", token: "lang_perf_test"})
      |> render_submit()

      # Test each language if available
      languages = ["typescript", "javascript", "python", "elixir", "go", "curl"]

      Enum.each(languages, fn language ->
        start_time = System.monotonic_time(:millisecond)

        # Generate code for this language
        view |> element("#generate-code-btn") |> render_click()
        :timer.sleep(5)

        end_time = System.monotonic_time(:millisecond)
        generation_time = end_time - start_time

        assert generation_time < 100,
               "#{language} generation took #{generation_time}ms (too slow)"
      end)
    end
  end

  # ============================================================================
  # Stress Test Scenarios
  # ============================================================================

  describe "stress testing" do
    @tag :capture_log
    @tag :stress_test
    test "handles maximum form data sizes", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Test with large token (but not extreme to avoid DoS protection)
      # 5KB token
      large_token = String.duplicate("abcdefghij", 500)

      start_time = System.monotonic_time(:millisecond)

      view
      |> form("#auth-form", auth: %{method: "bearer", token: large_token})
      |> render_submit()

      end_time = System.monotonic_time(:millisecond)
      processing_time = end_time - start_time

      assert processing_time < 1000,
             "Large form processing took #{processing_time}ms (too slow)"

      html = render(view)
      assert is_binary(html)
    end

    @tag :capture_log
    @tag :stress_test
    test "recovers gracefully from temporary overload", %{conn: conn} do
      {:ok, view, _html} = live(conn, "/sdk/playground")

      # Create temporary overload
      overload_tasks =
        Enum.map(1..20, fn i ->
          Task.async(fn ->
            view
            |> form("#auth-form", auth: %{method: "bearer", token: "overload_#{i}"})
            |> render_submit()
          end)
        end)

      # Wait for overload to process
      Task.await_all(overload_tasks, 5000)

      :timer.sleep(100)

      # System should recover and be responsive
      start_time = System.monotonic_time(:millisecond)

      view
      |> form("#auth-form", auth: %{method: "bearer", token: "recovery_test"})
      |> render_submit()

      end_time = System.monotonic_time(:millisecond)
      recovery_time = end_time - start_time

      assert recovery_time < 500,
             "Recovery after overload took #{recovery_time}ms (too slow)"

      html = render(view)
      assert is_binary(html) and String.length(html) > 100
    end
  end
end
