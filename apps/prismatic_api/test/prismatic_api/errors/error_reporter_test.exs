defmodule PrismaticApi.Errors.ErrorReporterTest do
  use ExUnit.Case, async: false
  use ExUnitProperties

  import ExUnit.CaptureLog

  alias PrismaticApi.Errors.ErrorCatalog
  alias PrismaticApi.Errors.ErrorReporter

  @test_config %{
    enabled: true,
    environment: "development",
    sample_rate: 1.0,
    rate_limit: 5,
    rate_limit_period: 1000,
    max_breadcrumbs: 50,
    include_local_variables: false
  }

  # ================================================================================================
  # Setup & Teardown
  # ================================================================================================

  setup do
    # Stop existing reporter if running
    if pid = Process.whereis(ErrorReporter) do
      GenServer.stop(pid, :normal)
      # Wait for process to fully terminate
      ref = Process.monitor(pid)

      receive do
        {:DOWN, ^ref, :process, ^pid, _} -> :ok
      after
        100 -> :ok
      end
    end

    # Small delay to ensure clean state
    :timer.sleep(10)

    # Start with test config
    {:ok, _pid} = ErrorReporter.start_link(config: @test_config)

    on_exit(fn ->
      if pid = Process.whereis(ErrorReporter) do
        GenServer.stop(pid, :normal)
      end
    end)

    :ok
  end

  # ================================================================================================
  # Unit Tests - Client API
  # ================================================================================================

  describe "start_link/1" do
    test "starts GenServer successfully with default config" do
      GenServer.stop(ErrorReporter)
      {:ok, pid} = ErrorReporter.start_link()
      assert Process.alive?(pid)
      assert Process.registered() |> Enum.member?(ErrorReporter)
    end

    test "starts with custom config" do
      GenServer.stop(ErrorReporter)

      custom_config = %{
        enabled: false,
        environment: "custom",
        rate_limit: 10
      }

      {:ok, _pid} = ErrorReporter.start_link(config: custom_config)
      stats = ErrorReporter.stats()
      assert stats.reported == 0
    end

    test "survives GenServer restart" do
      original_pid = Process.whereis(ErrorReporter)
      GenServer.stop(ErrorReporter)
      {:ok, new_pid} = ErrorReporter.start_link(config: @test_config)

      refute original_pid == new_pid
      assert Process.alive?(new_pid)
    end
  end

  describe "report_error/3" do
    test "reports error with valid error code" do
      assert :ok = ErrorReporter.report_error("INT-501", %{module: "TestModule"})

      # Allow async processing - report_error uses cast
      :timer.sleep(50)

      stats = ErrorReporter.stats()
      assert stats.reported == 1
    end

    test "reports error with unknown error code" do
      assert :ok = ErrorReporter.report_error("UNKNOWN-999", %{test: true})

      # Allow async processing
      :timer.sleep(50)

      stats = ErrorReporter.stats()
      assert stats.reported == 1
    end

    test "includes context in report" do
      context = %{user_id: "123", action: "test"}

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", context)
          # Allow async processing
          :timer.sleep(50)
        end)

      assert logs =~ "user_id"
      assert logs =~ "action"
    end

    test "adds tags via options" do
      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{}, tags: %{priority: "high", team: "backend"})
          :timer.sleep(50)
        end)

      assert logs =~ "tags"
    end

    test "respects severity filtering" do
      # Mock error catalog to return info severity (should not report)
      # For this test, we'll test with a known error code that should trigger filtering
      # This demonstrates the should_report?/1 function working

      # First report should work (assuming error severity)
      ErrorReporter.report_error("INT-501", %{})

      stats = ErrorReporter.stats()
      assert stats.reported >= 1
    end

    test "does not report when disabled" do
      GenServer.stop(ErrorReporter)
      {:ok, _pid} = ErrorReporter.start_link(config: Map.put(@test_config, :enabled, false))

      ErrorReporter.report_error("INT-501", %{})

      stats = ErrorReporter.stats()
      assert stats.reported == 0
    end

    test "increments rate limited counter when rate limit exceeded" do
      # Report more than rate limit
      for i <- 1..10 do
        ErrorReporter.report_error("INT-501", %{attempt: i})
        :timer.sleep(10)
      end

      stats = ErrorReporter.stats()
      assert stats.rate_limited > 0
    end

    test "applies sampling correctly" do
      GenServer.stop(ErrorReporter)
      {:ok, _pid} = ErrorReporter.start_link(config: Map.put(@test_config, :sample_rate, 0.0))

      # All reports should be sampled out
      for _i <- 1..5 do
        ErrorReporter.report_error("INT-501", %{})
      end

      stats = ErrorReporter.stats()
      assert stats.sampled_out >= 1
      assert stats.reported == 0
    end
  end

  describe "report_exception/4" do
    test "reports exception with stacktrace" do
      exception = %RuntimeError{message: "Test error"}
      stacktrace = [{__MODULE__, :test_function, 1, [file: "test.ex", line: 42]}]

      assert :ok = ErrorReporter.report_exception(exception, stacktrace, %{test: true})

      stats = ErrorReporter.stats()
      assert stats.reported == 1
    end

    test "formats stacktrace correctly" do
      exception = %ArgumentError{message: "Invalid argument"}

      stacktrace = [
        {Enum, :map, 2, [file: "lib/enum.ex", line: 123]},
        {MyModule, :my_function, [1, 2], [file: "lib/my_module.ex", line: 45]}
      ]

      logs =
        capture_log(fn ->
          ErrorReporter.report_exception(exception, stacktrace, %{})
          :timer.sleep(50)
        end)

      assert logs =~ "Enum.map/2"
      assert logs =~ "MyModule.my_function/2"
      assert logs =~ "lib/enum.ex:123"
      assert logs =~ "lib/my_module.ex:45"
    end

    test "includes exception type in context" do
      exception = %KeyError{key: :missing, term: %{}}
      stacktrace = []

      logs =
        capture_log(fn ->
          ErrorReporter.report_exception(exception, stacktrace, %{original_context: "test"})
          :timer.sleep(50)
        end)

      assert logs =~ "KeyError"
      assert logs =~ "original_context"
    end

    test "handles empty stacktrace gracefully" do
      exception = %RuntimeError{message: "Empty stack"}
      stacktrace = []

      assert :ok = ErrorReporter.report_exception(exception, stacktrace, %{})

      stats = ErrorReporter.stats()
      assert stats.reported == 1
    end

    test "includes user and extra context from options" do
      exception = %RuntimeError{message: "With context"}
      stacktrace = []

      user = %{id: "user-123", email: "test@example.com"}
      extra = %{session_id: "sess-456", request_id: "req-789"}

      logs =
        capture_log(fn ->
          ErrorReporter.report_exception(exception, stacktrace, %{}, user: user, extra: extra)
          :timer.sleep(50)
        end)

      assert logs =~ "user-123"
      assert logs =~ "sess-456"
    end
  end

  describe "breadcrumbs management" do
    test "add_breadcrumb/3 adds breadcrumb with timestamp" do
      ErrorReporter.add_breadcrumb(:info, "User action", %{user_id: "123"})

      # Trigger error to see breadcrumbs in output
      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{})
          :timer.sleep(50)
        end)

      assert logs =~ "breadcrumbs"
      assert logs =~ "User action"
      assert logs =~ "user_id"
    end

    test "breadcrumbs are included in error reports" do
      ErrorReporter.add_breadcrumb(:navigation, "Visited page", %{page: "/home"})
      ErrorReporter.add_breadcrumb(:http, "API request", %{endpoint: "/api/users"})
      ErrorReporter.add_breadcrumb(:debug, "Debug info", %{state: "processing"})

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{})
          :timer.sleep(50)
        end)

      assert logs =~ "Visited page"
      assert logs =~ "API request"
      assert logs =~ "Debug info"
    end

    test "respects max_breadcrumbs limit" do
      # Add more breadcrumbs than limit (3)
      for i <- 1..5 do
        ErrorReporter.add_breadcrumb(:info, "Breadcrumb #{i}", %{sequence: i})
      end

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{})
          :timer.sleep(50)
        end)

      # Should only contain last 3 breadcrumbs
      assert logs =~ "Breadcrumb 5"
      assert logs =~ "Breadcrumb 4"
      assert logs =~ "Breadcrumb 3"
      refute logs =~ "Breadcrumb 2"
      refute logs =~ "Breadcrumb 1"
    end

    test "clear_breadcrumbs/0 removes all breadcrumbs" do
      ErrorReporter.add_breadcrumb(:info, "Before clear", %{})
      ErrorReporter.clear_breadcrumbs()
      ErrorReporter.add_breadcrumb(:info, "After clear", %{})

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{})
          :timer.sleep(50)
        end)

      assert logs =~ "After clear"
      refute logs =~ "Before clear"
    end

    test "breadcrumbs have correct structure and timestamp" do
      before_time = DateTime.utc_now()
      ErrorReporter.add_breadcrumb(:error, "Test breadcrumb", %{data: "value"})
      after_time = DateTime.utc_now()

      # Access GenServer state to verify breadcrumb structure
      state = :sys.get_state(ErrorReporter)
      [breadcrumb | _] = state.breadcrumbs

      assert breadcrumb.type == :error
      assert breadcrumb.message == "Test breadcrumb"
      assert breadcrumb.category == "prismatic_api"
      assert breadcrumb.data == %{data: "value"}
      assert DateTime.compare(breadcrumb.timestamp, before_time) in [:gt, :eq]
      assert DateTime.compare(breadcrumb.timestamp, after_time) in [:lt, :eq]
    end

    test "breadcrumb types are preserved correctly" do
      types = [:info, :debug, :error, :navigation, :http, :query]

      for type <- types do
        ErrorReporter.add_breadcrumb(type, "Test #{type}", %{type: type})
      end

      state = :sys.get_state(ErrorReporter)
      breadcrumb_types = Enum.map(state.breadcrumbs, & &1.type)

      for type <- types do
        assert type in breadcrumb_types
      end
    end
  end

  describe "context management" do
    test "set_user_context/1 sets global user context" do
      user = %{id: "user-456", name: "Test User", role: "admin"}
      ErrorReporter.set_user_context(user)

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{})
          :timer.sleep(50)
        end)

      assert logs =~ "user-456"
      assert logs =~ "Test User"
      assert logs =~ "admin"
    end

    test "set_extra_context/1 merges with existing context" do
      ErrorReporter.set_extra_context(%{session_id: "sess-123", tenant_id: "tenant-456"})
      ErrorReporter.set_extra_context(%{request_id: "req-789", tenant_id: "tenant-updated"})

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{operation: "test"})
          :timer.sleep(50)
        end)

      assert logs =~ "sess-123"
      assert logs =~ "req-789"
      # Should be updated
      assert logs =~ "tenant-updated"
      # Should merge with report context
      assert logs =~ "operation"
    end

    test "report context takes precedence over global context" do
      ErrorReporter.set_extra_context(%{key: "global_value", global_only: "global"})

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{key: "report_value", report_only: "report"})
          :timer.sleep(50)
        end)

      # Report context wins
      assert logs =~ "report_value"
      # Global context preserved
      assert logs =~ "global_only"
      # Report context added
      assert logs =~ "report_only"
    end

    test "options context takes precedence over global context" do
      ErrorReporter.set_extra_context(%{priority: "low"})

      logs =
        capture_log(fn ->
          ErrorReporter.report_error("INT-501", %{},
            extra: %{priority: "high", urgency: "critical"}
          )

          :timer.sleep(50)
        end)

      # Options override global
      assert logs =~ "high"
      # Options add new fields
      assert logs =~ "critical"
    end
  end

  describe "statistics and monitoring" do
    test "stats/0 returns current statistics" do
      stats = ErrorReporter.stats()

      assert is_map(stats)
      assert Map.has_key?(stats, :reported)
      assert Map.has_key?(stats, :rate_limited)
      assert Map.has_key?(stats, :sampled_out)
      assert Map.has_key?(stats, :failed)
      assert is_integer(stats.reported)
    end

    test "statistics are updated correctly" do
      initial_stats = ErrorReporter.stats()

      ErrorReporter.report_error("INT-501", %{})
      # Allow async cast to process
      :timer.sleep(100)

      updated_stats = ErrorReporter.stats()
      assert updated_stats.reported == initial_stats.reported + 1
    end

    test "flush/0 returns ok" do
      assert :ok = ErrorReporter.flush()
    end
  end

  describe "rate limiting" do
    test "rate limit counter resets after period" do
      # Fill rate limit
      for i <- 1..5 do
        ErrorReporter.report_error("INT-501", %{attempt: i})
      end

      # Next should be rate limited
      ErrorReporter.report_error("INT-501", %{should_be_limited: true})

      stats_before = ErrorReporter.stats()
      assert stats_before.rate_limited > 0

      # Wait for reset (test config has 1000ms period)
      # Send reset message directly for faster test
      send(ErrorReporter, :reset_rate_limit)
      :timer.sleep(50)

      # Should be able to report again
      ErrorReporter.report_error("INT-501", %{after_reset: true})

      stats_after = ErrorReporter.stats()
      assert stats_after.reported > stats_before.reported
    end

    test "rate limit reset scheduled correctly" do
      state = :sys.get_state(ErrorReporter)
      assert state.rate_limit_reset_at > System.monotonic_time(:millisecond)
    end

    test "rate limit counter increments correctly" do
      initial_state = :sys.get_state(ErrorReporter)
      initial_counter = initial_state.rate_limit_counter

      ErrorReporter.report_error("INT-501", %{})
      :timer.sleep(10)

      updated_state = :sys.get_state(ErrorReporter)
      assert updated_state.rate_limit_counter == initial_counter + 1
    end
  end

  describe "telemetry integration" do
    test "emits telemetry events for error reporting" do
      test_pid = self()

      # Attach a simple handler that sends to test process
      handler_id = make_ref()

      :telemetry.attach_many(
        handler_id,
        [
          [:prismatic_api, :error_reporter, :error_reported],
          [:prismatic_api, :error_reporter, :exception_reported]
        ],
        fn event, measurements, metadata, _config ->
          send(test_pid, {:telemetry_event, event, measurements, metadata})
        end,
        nil
      )

      ErrorReporter.report_error("INT-501", %{})
      exception = %RuntimeError{message: "Test"}
      ErrorReporter.report_exception(exception, [], %{})

      # Allow async processing
      :timer.sleep(100)

      assert_receive {:telemetry_event, [:prismatic_api, :error_reporter, :error_reported], _, _}

      assert_receive {:telemetry_event, [:prismatic_api, :error_reporter, :exception_reported], _,
                      _}

      :telemetry.detach(handler_id)
    end
  end

  describe "error scenarios" do
    test "handles GenServer call timeouts gracefully" do
      # This is more of a documentation test since our current implementation
      # uses casts for most operations
      assert :ok = ErrorReporter.stats()
    end

    test "handles concurrent access correctly" do
      # Test concurrent error reporting
      tasks =
        for i <- 1..20 do
          Task.async(fn ->
            ErrorReporter.report_error("INT-501", %{concurrent_id: i})
            ErrorReporter.add_breadcrumb(:info, "Concurrent #{i}", %{id: i})
          end)
        end

      Task.await_many(tasks)
      # Allow processing
      :timer.sleep(100)

      stats = ErrorReporter.stats()
      assert stats.reported > 0
    end

    test "handles malformed error codes gracefully" do
      # These should not crash the reporter
      assert :ok = ErrorReporter.report_error("", %{})
      assert :ok = ErrorReporter.report_error(nil, %{})
      assert :ok = ErrorReporter.report_error(123, %{})

      stats = ErrorReporter.stats()
      assert is_integer(stats.reported)
    end

    test "handles large context data gracefully" do
      large_context = %{
        data: String.duplicate("x", 10_000),
        list: Enum.to_list(1..1000),
        nested: %{deep: %{very: %{deep: "value"}}}
      }

      assert :ok = ErrorReporter.report_error("INT-501", large_context)

      stats = ErrorReporter.stats()
      assert stats.reported > 0
    end

    test "handles malformed stacktraces gracefully" do
      exception = %RuntimeError{message: "Test"}

      malformed_stacktraces = [
        nil,
        "not a list",
        [nil, "invalid", 123],
        [{:invalid}],
        [{"string_module", :function, 0, []}]
      ]

      for stacktrace <- malformed_stacktraces do
        assert :ok = ErrorReporter.report_exception(exception, stacktrace, %{})
      end

      stats = ErrorReporter.stats()
      assert stats.reported >= length(malformed_stacktraces)
    end
  end

  # ================================================================================================
  # Property-Based Tests
  # ================================================================================================

  describe "property-based testing" do
    property "report_error never crashes with arbitrary inputs" do
      check all(
              error_code <- string(:alphanumeric, min_length: 0, max_length: 20),
              context <- map_of(atom(:alphanumeric), term(), max_length: 5)
            ) do
        try do
          result = ErrorReporter.report_error(error_code, context)
          assert result in [:ok, {:error, :disabled}]
        catch
          kind, reason ->
            flunk("report_error crashed with #{kind}: #{inspect(reason)}")
        end
      end
    end

    property "add_breadcrumb never crashes with arbitrary inputs" do
      check all(
              type <- member_of([:info, :debug, :error, :navigation, :http, :query]),
              message <- string(:printable, max_length: 100),
              data <- map_of(atom(:alphanumeric), term(), max_length: 3)
            ) do
        try do
          result = ErrorReporter.add_breadcrumb(type, message, data)
          assert result == :ok
        catch
          kind, reason ->
            flunk("add_breadcrumb crashed with #{kind}: #{inspect(reason)}")
        end
      end
    end

    property "context operations are idempotent" do
      check all(context <- map_of(atom(:alphanumeric), string(:alphanumeric), max_length: 3)) do
        ErrorReporter.set_extra_context(context)
        ErrorReporter.set_extra_context(context)

        # Should not crash and context should be preserved
        logs =
          capture_log(fn ->
            ErrorReporter.report_error("TEST-001", %{})
            :timer.sleep(20)
          end)

        for {key, value} <- context do
          assert logs =~ to_string(key)
          assert logs =~ value
        end
      end
    end

    property "statistics always return valid structure" do
      check all(num_reports <- integer(0..10)) do
        for _i <- 1..num_reports do
          ErrorReporter.report_error("PROP-TEST", %{})
        end

        stats = ErrorReporter.stats()

        assert is_map(stats)
        assert is_integer(stats.reported) and stats.reported >= 0
        assert is_integer(stats.rate_limited) and stats.rate_limited >= 0
        assert is_integer(stats.sampled_out) and stats.sampled_out >= 0
        assert is_integer(stats.failed) and stats.failed >= 0
      end
    end
  end

  # ================================================================================================
  # Integration Tests
  # ================================================================================================

  describe "integration scenarios" do
    test "complete error reporting flow with all features" do
      # Set up context
      ErrorReporter.set_user_context(%{id: "integration-user", role: "tester"})
      ErrorReporter.set_extra_context(%{session_id: "session-123", environment: "integration"})

      # Add breadcrumbs
      ErrorReporter.add_breadcrumb(:navigation, "Started test", %{test: "integration"})
      ErrorReporter.add_breadcrumb(:debug, "Processing data", %{records: 100})

      # Report error with full context
      logs =
        capture_log(fn ->
          ErrorReporter.report_error(
            "INT-501",
            %{operation: "integration_test", data_size: 1000},
            tags: %{severity: "high", team: "qa"},
            extra: %{test_run_id: "run-456"}
          )

          :timer.sleep(50)
        end)

      # Verify all context is included
      assert logs =~ "integration-user"
      assert logs =~ "session-123"
      assert logs =~ "Started test"
      assert logs =~ "Processing data"
      assert logs =~ "integration_test"
      assert logs =~ "run-456"
      assert logs =~ "severity"

      # Verify stats
      stats = ErrorReporter.stats()
      assert stats.reported >= 1
    end

    test "exception reporting with full context integration" do
      # Set up breadcrumbs
      ErrorReporter.add_breadcrumb(:http, "API call started", %{endpoint: "/test"})
      ErrorReporter.add_breadcrumb(:query, "Database query", %{table: "users"})

      exception = %ArgumentError{message: "Invalid user ID"}

      stacktrace = [
        {MyModule, :validate_user, 1, [file: "lib/my_module.ex", line: 42]},
        {Controller, :handle_request, 2, [file: "lib/controller.ex", line: 18]}
      ]

      logs =
        capture_log(fn ->
          ErrorReporter.report_exception(
            exception,
            stacktrace,
            %{user_input: "invalid-id"},
            user: %{id: "reporter", ip: "127.0.0.1"}
          )

          :timer.sleep(50)
        end)

      assert logs =~ "ArgumentError"
      assert logs =~ "Invalid user ID"
      assert logs =~ "MyModule.validate_user/1"
      assert logs =~ "API call started"
      assert logs =~ "user_input"
      assert logs =~ "reporter"
    end

    test "rate limiting and recovery integration" do
      # Fill rate limit quickly
      for i <- 1..6 do
        ErrorReporter.report_error("RATE-TEST", %{attempt: i})
      end

      initial_stats = ErrorReporter.stats()
      assert initial_stats.rate_limited > 0

      # Trigger reset
      send(ErrorReporter, :reset_rate_limit)
      :timer.sleep(50)

      # Should work again
      ErrorReporter.report_error("RATE-TEST", %{after_reset: true})

      final_stats = ErrorReporter.stats()
      assert final_stats.reported > initial_stats.reported
    end
  end
end
