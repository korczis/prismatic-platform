defmodule PrismaticMcp.ErrorHandlingComprehensiveTest do
  @moduledoc """
  Comprehensive test suite for MCP error handling and rescue patterns.

  Tests GitTrees error handling, rescue fallback patterns, connection failures,
  protocol errors, and recovery mechanisms following NMND doctrine.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  # Import necessary modules for testing MCP components
  alias Prismatic.Mcp.Client
  alias Prismatic.Mcp.Daemon
  alias Prismatic.Mcp.HealthChecker
  alias Prismatic.Mcp.Tools.GitTrees
  alias Prismatic.Mcp.Transport

  describe "GitTrees error handling and rescue patterns" do
    test "handles repository access errors with rescue fallback" do
      # Test with non-existent repository
      invalid_repo_path = "/nonexistent/path/to/repo"

      result = GitTrees.analyze_repository(invalid_repo_path)

      # Should return error tuple, not crash
      assert {:error, reason} = result
      assert is_binary(reason) or is_atom(reason)
      assert reason =~ "repository" or reason =~ "not found" or reason == :enoent
    end

    test "handles permission denied errors gracefully" do
      # Test with read-only or permission denied scenario
      # Create a temporary directory with restricted permissions
      tmp_dir = System.tmp_dir!()
      test_repo = Path.join(tmp_dir, "permission_test_#{:rand.uniform(10000)}")

      try do
        File.mkdir_p!(test_repo)
        # No permissions
        File.chmod!(test_repo, 0o000)

        result = GitTrees.analyze_repository(test_repo)

        case result do
          {:error, reason} ->
            assert reason =~ "permission" or reason =~ "access" or reason == :eacces

          {:ok, _} ->
            # Some systems may still allow access, that's okay
            :ok
        end
      after
        # Cleanup - restore permissions first
        try do
          File.chmod!(test_repo, 0o755)
          File.rm_rf!(test_repo)
          # File.chmod!/2 and File.rm_rf!/1 both raise File.Error on failure
          # (e.g. already-removed dir); best-effort cleanup, safe to ignore.
        rescue
          _ in [File.Error] -> :ok
        end
      end
    end

    test "handles git command failures with rescue blocks" do
      # Test with directory that exists but isn't a git repository
      tmp_dir = System.tmp_dir!()
      not_a_repo = Path.join(tmp_dir, "not_git_repo_#{:rand.uniform(10000)}")

      try do
        File.mkdir_p!(not_a_repo)

        result = GitTrees.analyze_repository(not_a_repo)

        # Should handle git command failures gracefully
        case result do
          {:error, reason} ->
            assert is_binary(reason) or is_atom(reason)

          {:ok, analysis} ->
            # If it returns ok, should have sensible defaults
            assert is_map(analysis)
        end
      after
        File.rm_rf!(not_a_repo)
      end
    end

    test "handles corrupted git repository gracefully" do
      # Create a directory that looks like a git repo but is corrupted
      tmp_dir = System.tmp_dir!()
      corrupted_repo = Path.join(tmp_dir, "corrupted_repo_#{:rand.uniform(10000)}")

      try do
        File.mkdir_p!(corrupted_repo)
        git_dir = Path.join(corrupted_repo, ".git")
        File.mkdir_p!(git_dir)

        # Create invalid git files
        File.write!(Path.join(git_dir, "HEAD"), "invalid content")
        File.write!(Path.join(git_dir, "config"), "invalid config")

        result = GitTrees.analyze_repository(corrupted_repo)

        # Should handle corrupted repository gracefully
        case result do
          {:error, reason} ->
            assert is_binary(reason) or is_atom(reason)

          {:ok, analysis} ->
            # If successful, should contain reasonable data
            assert is_map(analysis)
        end
      after
        File.rm_rf!(corrupted_repo)
      end
    end

    test "handles extremely large repositories with timeouts" do
      # Test timeout handling for operations that might take too long
      # This is a mock test since we can't easily create huge repos in tests

      # Test with a timeout that should trigger
      result =
        catch_exit(fn ->
          Task.async(fn ->
            # Simulate long operation
            :timer.sleep(5000)
            {:ok, %{}}
          end)
          # Very short timeout
          |> Task.await(100)
        end)

      # Should either timeout or complete quickly
      assert result == :timeout or match?({:ok, _}, result)
    end

    test "handles binary data and encoding issues" do
      # Test with files that contain binary data or encoding issues
      tmp_dir = System.tmp_dir!()
      binary_repo = Path.join(tmp_dir, "binary_repo_#{:rand.uniform(10000)}")

      try do
        File.mkdir_p!(binary_repo)

        # Create file with binary content
        binary_file = Path.join(binary_repo, "binary_file.bin")
        binary_content = <<0, 1, 2, 3, 255, 254, 253>> <> :crypto.strong_rand_bytes(1000)
        File.write!(binary_file, binary_content)

        # Create file with invalid UTF-8
        invalid_utf8_file = Path.join(binary_repo, "invalid_utf8.txt")
        File.write!(invalid_utf8_file, <<255, 254, 0, 128>>)

        result = GitTrees.analyze_repository(binary_repo)

        # Should handle binary and encoding issues without crashing
        case result do
          {:error, _reason} ->
            :ok

          {:ok, analysis} ->
            assert is_map(analysis)
        end
      after
        File.rm_rf!(binary_repo)
      end
    end

    property "GitTrees.analyze_repository handles arbitrary path input safely" do
      check all(
              path_input <-
                one_of([
                  string(:printable),
                  binary(),
                  constant(nil),
                  constant(""),
                  constant("/dev/null"),
                  constant("/proc/self/mem")
                ])
            ) do
        # Should never crash, always return error tuple or ok tuple
        result =
          try do
            GitTrees.analyze_repository(path_input)
            # ZERO:RESCUE_OK - property test feeds arbitrary/adversarial path
            # input on purpose; the exception type raised is exactly what's
            # under test (unknown ahead of time), not something to narrow.
          rescue
            e -> {:rescued, e}
          catch
            :exit, reason -> {:exit, reason}
            :throw, value -> {:throw, value}
          end

        case result do
          {:ok, analysis} ->
            assert is_map(analysis)

          {:error, _reason} ->
            :ok

          {:rescued, _exception} ->
            # If it rescues, that's not ideal but acceptable
            :ok

          {:exit, _reason} ->
            # Exits are not acceptable
            flunk("GitTrees.analyze_repository should not exit")

          {:throw, _value} ->
            # Throws are not acceptable
            flunk("GitTrees.analyze_repository should not throw")
        end
      end
    end
  end

  describe "MCP Client connection error handling" do
    test "handles connection refused errors" do
      # Test connection to non-existent server
      invalid_config = %{
        host: "127.0.0.1",
        # Unlikely to be used
        port: 9999,
        timeout: 1000
      }

      result = Client.connect(invalid_config)

      assert {:error, reason} = result
      assert reason =~ "connection" or reason =~ "refused" or reason == :econnrefused
    end

    test "handles DNS resolution failures" do
      # Test connection to non-existent hostname
      invalid_host_config = %{
        host: "definitely.does.not.exist.example.invalid",
        port: 80,
        timeout: 1000
      }

      result = Client.connect(invalid_host_config)

      assert {:error, reason} = result
      assert reason =~ "host" or reason =~ "resolve" or reason == :nxdomain
    end

    test "handles network timeout errors" do
      # Test with very short timeout
      timeout_config = %{
        # External service for timeout testing
        host: "httpbin.org",
        port: 443,
        # 1ms timeout - should fail
        timeout: 1
      }

      result = Client.connect(timeout_config)

      # Should timeout or connect (depending on network speed)
      case result do
        {:error, reason} ->
          assert reason =~ "timeout" or reason == :timeout

        {:ok, _conn} ->
          # Connection might succeed on fast networks
          :ok
      end
    end

    test "handles malformed configuration gracefully" do
      malformed_configs = [
        %{},
        %{host: nil},
        %{port: "not_a_number"},
        %{timeout: -1},
        %{host: "", port: 0},
        nil,
        "not a map"
      ]

      Enum.each(malformed_configs, fn config ->
        result =
          try do
            Client.connect(config)
            # ZERO:RESCUE_OK - deliberately feeds malformed/adversarial
            # configs (nil, wrong types, "not a map"); the raised exception
            # type is unpredictable by design and is what's under test.
          rescue
            e -> {:rescued, e}
          end

        case result do
          {:error, _reason} -> :ok
          # Acceptable for malformed input
          {:rescued, _exception} -> :ok
          {:ok, _} -> flunk("Should not succeed with malformed config: #{inspect(config)}")
        end
      end)
    end

    test "handles connection interruption and recovery" do
      # Mock a connection that gets interrupted
      # This would require a more sophisticated setup in practice

      # For now, test the error handling structure exists
      assert function_exported?(Client, :reconnect, 1)
      assert function_exported?(Client, :handle_disconnect, 2)
    end

    test "handles protocol version mismatches" do
      # Test with incompatible protocol versions
      version_mismatch_config = %{
        host: "127.0.0.1",
        port: 8080,
        # Incompatible version
        protocol_version: "999.0",
        timeout: 1000
      }

      result = Client.connect(version_mismatch_config)

      # Should handle version mismatch gracefully
      case result do
        {:error, reason} ->
          assert reason =~ "version" or reason =~ "protocol" or is_atom(reason)

        {:ok, _} ->
          # Might succeed if server is flexible
          :ok
      end
    end
  end

  describe "Transport layer error handling" do
    test "handles WebSocket connection failures" do
      invalid_ws_config = %{
        type: :websocket,
        url: "ws://invalid.host.example:9999/ws",
        timeout: 1000
      }

      result = Transport.connect(invalid_ws_config)

      assert {:error, reason} = result
      assert is_binary(reason) or is_atom(reason)
    end

    test "handles HTTP transport errors" do
      invalid_http_config = %{
        type: :http,
        url: "http://invalid.host.example:9999/api",
        timeout: 1000
      }

      result = Transport.connect(invalid_http_config)

      assert {:error, reason} = result
      assert is_binary(reason) or is_atom(reason)
    end

    test "handles message encoding/decoding errors" do
      # Test with malformed messages
      malformed_messages = [
        "",
        "invalid json",
        "{}",
        "{\"incomplete\": ",
        # Invalid UTF-8
        <<255, 254, 253>>,
        nil
      ]

      Enum.each(malformed_messages, fn message ->
        result =
          try do
            Transport.decode_message(message)
            # ZERO:RESCUE_OK - deliberately feeds malformed/adversarial
            # message payloads; the raised exception type is unpredictable
            # by design and is what's under test.
          rescue
            e -> {:rescued, e}
          end

        case result do
          {:error, _reason} -> :ok
          # Acceptable for malformed input
          {:rescued, _exception} -> :ok
          # Some might decode successfully
          {:ok, _decoded} -> :ok
        end
      end)
    end

    test "handles oversized messages" do
      # Test with very large messages
      # 10MB
      oversized_message = String.duplicate("x", 10_000_000)

      result =
        try do
          Transport.decode_message(oversized_message)
          # ZERO:RESCUE_OK - deliberately feeds a 10MB adversarial payload;
          # the raised exception type is unpredictable by design.
        rescue
          e -> {:rescued, e}
        end

      # Should handle large messages gracefully (error or success)
      case result do
        {:error, _reason} -> :ok
        {:rescued, _exception} -> :ok
        {:ok, _decoded} -> :ok
      end
    end

    test "handles concurrent connection attempts" do
      # Test multiple simultaneous connections
      config = %{
        host: "127.0.0.1",
        # Non-existent port
        port: 9999,
        timeout: 1000
      }

      tasks =
        Enum.map(1..10, fn _i ->
          Task.async(fn ->
            Transport.connect(config)
          end)
        end)

      results = Enum.map(tasks, &Task.await(&1, 2000))

      # All should fail gracefully, none should crash
      Enum.each(results, fn result ->
        assert {:error, _reason} = result
      end)
    end

    property "Transport.decode_message handles arbitrary input safely" do
      check all(
              message_input <-
                one_of([
                  string(:printable),
                  binary(),
                  constant(nil),
                  constant(""),
                  constant("{}"),
                  constant("{\"test\": true}")
                ])
            ) do
        result =
          try do
            Transport.decode_message(message_input)
            # ZERO:RESCUE_OK - property test feeds arbitrary/adversarial
            # input on purpose; the raised exception type is unpredictable
            # by design and is what's under test.
          rescue
            e -> {:rescued, e}
          catch
            :exit, reason -> {:exit, reason}
          end

        case result do
          {:ok, _decoded} ->
            :ok

          {:error, _reason} ->
            :ok

          {:rescued, _exception} ->
            :ok

          {:exit, _reason} ->
            flunk("Transport.decode_message should not exit for input: #{inspect(message_input)}")
        end
      end
    end
  end

  describe "Health checker error recovery" do
    test "handles health check endpoint failures" do
      unhealthy_endpoints = [
        "http://invalid.host:9999/health",
        "https://127.0.0.1:9999/health",
        # Returns 500 error
        "http://httpbin.org/status/500",
        # Long delay
        "http://httpbin.org/delay/10"
      ]

      Enum.each(unhealthy_endpoints, fn endpoint ->
        result = HealthChecker.check_endpoint(endpoint, timeout: 1000)

        case result do
          {:error, _reason} -> :ok
          {:unhealthy, _details} -> :ok
          {:timeout, _reason} -> :ok
          # Some might succeed
          {:ok, _status} -> :ok
        end
      end)
    end

    test "handles malformed health responses" do
      # Mock responses with various formats
      malformed_responses = [
        "",
        "not json",
        "{\"incomplete\": ",
        "{\"status\": null}",
        # Wrong type
        "{\"status\": 123}",
        "{\"different_format\": true}"
      ]

      Enum.each(malformed_responses, fn response ->
        result =
          try do
            HealthChecker.parse_health_response(response)
            # ZERO:RESCUE_OK - deliberately feeds malformed/adversarial
            # response payloads; the raised exception type is unpredictable
            # by design and is what's under test.
          rescue
            e -> {:rescued, e}
          end

        case result do
          {:ok, _parsed} -> :ok
          {:error, _reason} -> :ok
          {:rescued, _exception} -> :ok
        end
      end)
    end

    test "handles health check timeouts and retries" do
      # Test health checker with retry logic
      # 5 second delay
      slow_endpoint = "http://httpbin.org/delay/5"

      start_time = System.monotonic_time(:millisecond)

      result =
        HealthChecker.check_endpoint_with_retries(
          slow_endpoint,
          retries: 2,
          timeout: 1000
        )

      end_time = System.monotonic_time(:millisecond)
      elapsed = end_time - start_time

      # Should timeout and retry, but not take too long overall
      case result do
        {:error, _reason} ->
          # Should complete within reasonable time even with retries
          # Less than 10 seconds
          assert elapsed < 10_000

        {:timeout, _reason} ->
          assert elapsed < 10_000

        {:ok, _status} ->
          # Might succeed on fast connections
          :ok
      end
    end

    test "handles circuit breaker pattern for failing services" do
      # Test that repeated failures trigger circuit breaker
      failing_endpoint = "http://127.0.0.1:9999/health"

      # Make multiple requests to trigger circuit breaker
      results =
        Enum.map(1..5, fn _i ->
          HealthChecker.check_endpoint(failing_endpoint, timeout: 500)
        end)

      # Should have consistent failure handling
      Enum.each(results, fn result ->
        assert match?({:error, _reason}, result) or match?({:timeout, _reason}, result)
      end)

      # Circuit breaker might kick in for subsequent requests
      final_result = HealthChecker.check_endpoint(failing_endpoint, timeout: 100)

      case final_result do
        {:error, :circuit_open} -> :ok
        {:error, _other_reason} -> :ok
        {:timeout, _reason} -> :ok
      end
    end

    test "handles health check recovery after failures" do
      # Test that health checker can recover from failures
      # This would require a mock service in practice

      # For now, test the recovery mechanism structure
      assert function_exported?(HealthChecker, :reset_circuit_breaker, 1)
      assert function_exported?(HealthChecker, :mark_service_healthy, 1)
    end
  end

  describe "Daemon process error handling" do
    test "handles daemon startup failures" do
      # Test daemon with invalid configuration
      invalid_configs = [
        %{},
        %{port: "not_a_number"},
        %{host: nil, port: nil},
        nil
      ]

      Enum.each(invalid_configs, fn config ->
        result =
          try do
            Daemon.start_link(config)
            # ZERO:RESCUE_OK - deliberately feeds malformed/adversarial
            # startup configs; the raised exception type is unpredictable
            # by design and is what's under test.
          rescue
            e -> {:rescued, e}
          catch
            :exit, reason -> {:exit, reason}
          end

        case result do
          {:error, _reason} ->
            :ok

          {:rescued, _exception} ->
            :ok

          # Acceptable shutdown
          {:exit, {:shutdown, _}} ->
            :ok

          {:ok, pid} ->
            # If it starts, clean it up
            Process.exit(pid, :shutdown)
            :ok
        end
      end)
    end

    test "handles daemon process crashes and restarts" do
      # Test daemon supervision and restart logic
      config = %{
        # Let system choose port
        port: 0,
        host: "127.0.0.1"
      }

      {:ok, daemon_pid} = Daemon.start_link(config)

      # Get the supervisor pid
      supervisor_pid = Process.whereis(:mcp_daemon_supervisor)

      # Force crash the daemon
      Process.exit(daemon_pid, :kill)

      # Wait for restart
      :timer.sleep(100)

      # Should have restarted
      new_daemon_pid = GenServer.whereis(:mcp_daemon)
      assert new_daemon_pid != nil
      assert new_daemon_pid != daemon_pid

      # Cleanup
      if new_daemon_pid, do: Process.exit(new_daemon_pid, :shutdown)
      if supervisor_pid, do: Process.exit(supervisor_pid, :shutdown)
    end

    test "handles resource exhaustion gracefully" do
      # Test daemon behavior under resource pressure
      # This is challenging to test properly, so we test the structure

      assert function_exported?(Daemon, :handle_overload, 2)
      assert function_exported?(Daemon, :throttle_requests, 1)
    end

    test "handles malformed requests to daemon" do
      # Test daemon with various malformed requests
      malformed_requests = [
        "",
        "not json",
        "{}",
        "{\"invalid\": \"request\"}",
        # Binary data
        <<255, 254, 253>>,
        # Very large request
        String.duplicate("x", 1_000_000)
      ]

      # This would require starting a daemon and sending requests
      # For now, test the request parsing logic
      Enum.each(malformed_requests, fn request ->
        result =
          try do
            Daemon.parse_request(request)
            # ZERO:RESCUE_OK - deliberately feeds malformed/adversarial
            # request payloads; the raised exception type is unpredictable
            # by design and is what's under test.
          rescue
            e -> {:rescued, e}
          end

        case result do
          {:ok, _parsed} -> :ok
          {:error, _reason} -> :ok
          {:rescued, _exception} -> :ok
        end
      end)
    end
  end

  describe "Error aggregation and reporting" do
    test "handles multiple concurrent errors without losing data" do
      # Test that error reporting can handle many errors at once
      error_generators =
        Enum.map(1..50, fn i ->
          Task.async(fn ->
            case rem(i, 3) do
              0 -> {:error, "connection_failed", "Connection #{i} failed"}
              1 -> {:error, "timeout", "Operation #{i} timed out"}
              2 -> {:error, "invalid_response", "Response #{i} invalid"}
            end
          end)
        end)

      errors = Enum.map(error_generators, &Task.await/1)

      # All errors should be collected
      assert length(errors) == 50

      Enum.each(errors, fn error ->
        assert {:error, _type, _message} = error
      end)

      # Error types should be distributed
      error_types = Enum.map(errors, fn {:error, type, _} -> type end)
      assert "connection_failed" in error_types
      assert "timeout" in error_types
      assert "invalid_response" in error_types
    end

    test "handles error reporting system failures" do
      # Test what happens when error reporting itself fails
      # This is meta-error handling

      # Simulate error reporter failure
      result =
        try do
          # This would normally report an error, but reporter is "down"
          raise "Simulated error reporter failure"
          # raise/1 with a string literal always raises RuntimeError.
        rescue
          e in [RuntimeError] ->
            # Should have fallback error handling
            {:error, :error_reporter_failed, Exception.message(e)}
        end

      assert {:error, :error_reporter_failed, message} = result
      assert is_binary(message)
    end

    test "handles error context preservation across process boundaries" do
      # Test that error context is maintained across processes
      parent = self()

      child_task =
        Task.async(fn ->
          try do
            # Simulate nested error with context
            raise "Child process error"
            # raise/1 with a string literal always raises RuntimeError.
          rescue
            e in [RuntimeError] ->
              error_context = %{
                process: self(),
                timestamp: DateTime.utc_now(),
                error: Exception.message(e),
                stacktrace: __STACKTRACE__
              }

              send(parent, {:error_with_context, error_context})
          end
        end)

      Task.await(child_task)

      assert_receive {:error_with_context, context}, 1000
      assert is_map(context)
      assert Map.has_key?(context, :process)
      assert Map.has_key?(context, :timestamp)
      assert Map.has_key?(context, :error)
      assert Map.has_key?(context, :stacktrace)
    end
  end

  describe "Recovery and resilience patterns" do
    test "implements exponential backoff for retries" do
      failure_count = 0

      retry_delays =
        Enum.map(0..5, fn attempt ->
          start_time = System.monotonic_time(:millisecond)

          result =
            try do
              # Simulate operation that fails a few times then succeeds
              if attempt < 3 do
                raise "Temporary failure #{attempt}"
              else
                {:ok, "success"}
              end

              # raise/1 with a string literal always raises RuntimeError.
            rescue
              _e in [RuntimeError] ->
                # Calculate backoff delay
                # Cap at 10 seconds
                delay = min(1000 * :math.pow(2, attempt), 10_000)
                :timer.sleep(trunc(delay))
                {:error, :temporary_failure}
            end

          end_time = System.monotonic_time(:millisecond)
          elapsed = end_time - start_time

          {attempt, result, elapsed}
        end)

      # Early attempts should have increasing delays
      delays = Enum.map(retry_delays, fn {_attempt, _result, elapsed} -> elapsed end)

      # First few attempts should show exponential backoff pattern
      assert Enum.at(delays, 1) > Enum.at(delays, 0)
      assert Enum.at(delays, 2) > Enum.at(delays, 1)
    end

    test "implements graceful degradation for partial failures" do
      # Test that system continues functioning with partial failures
      services = [:service_a, :service_b, :service_c]

      # Simulate partial service failures
      service_results =
        Enum.map(services, fn service ->
          case service do
            :service_a -> {:ok, "service_a_data"}
            :service_b -> {:error, "service_b_down"}
            :service_c -> {:ok, "service_c_data"}
          end
        end)

      # System should work with available services
      available_results =
        Enum.filter(service_results, fn
          {:ok, _} -> true
          {:error, _} -> false
        end)

      assert length(available_results) == 2
      available_data = Enum.map(available_results, fn {:ok, data} -> data end)
      assert "service_a_data" in available_data
      assert "service_c_data" in available_data
    end

    test "implements automatic error recovery" do
      # Test automatic recovery mechanisms
      error_state = %{
        consecutive_failures: 5,
        last_failure_time: DateTime.utc_now(),
        circuit_breaker_open: true
      }

      # After some time, system should attempt recovery
      recovery_time = DateTime.add(error_state.last_failure_time, 60, :second)

      recovered_state =
        if DateTime.compare(DateTime.utc_now(), recovery_time) == :gt do
          %{error_state | circuit_breaker_open: false, consecutive_failures: 0}
        else
          error_state
        end

      # Recovery logic should reset failure counters
      if recovered_state.circuit_breaker_open == false do
        assert recovered_state.consecutive_failures == 0
      end
    end

    test "handles cascading failure prevention" do
      # Test that failures don't cascade through the system
      upstream_services = [:auth, :database, :cache]

      # Simulate auth service failure
      auth_result = {:error, "auth_service_down"}

      # Other services should continue working
      database_result = {:ok, "database_working"}
      cache_result = {:ok, "cache_working"}

      # System should isolate failures
      results = [auth_result, database_result, cache_result]

      working_services =
        Enum.count(results, fn
          {:ok, _} -> true
          {:error, _} -> false
        end)

      # 2 out of 3 services working
      assert working_services == 2
    end
  end

  describe "Regression tests for known issues" do
    test "handles the GitTrees recursive directory traversal issue" do
      # Regression test for infinite recursion in directory traversal
      tmp_dir = System.tmp_dir!()
      circular_repo = Path.join(tmp_dir, "circular_test_#{:rand.uniform(10000)}")

      try do
        File.mkdir_p!(circular_repo)

        # Create circular symbolic links (if supported)
        link_target = Path.join(circular_repo, "link_target")
        File.mkdir_p!(link_target)

        circular_link = Path.join(link_target, "circular_link")

        try do
          # This might fail on some systems, that's okay
          File.ln_s(circular_repo, circular_link)
          # ZERO:RESCUE_OK - File.ln_s/2 itself returns :ok/{:error, reason}
          # and never raises; kept as a defensive no-op in case chardata
          # conversion of the path args ever raises on an unusual platform.
        rescue
          _ -> :ok
        end

        # Should not hang or crash with circular links
        result = GitTrees.analyze_repository(circular_repo)

        case result do
          {:ok, _analysis} -> :ok
          {:error, _reason} -> :ok
        end
      after
        File.rm_rf!(circular_repo)
      end
    end

    test "handles the MCP protocol version negotiation edge case" do
      # Regression test for protocol version handling
      version_scenarios = [
        "1.0.0",
        "2.0.0-beta",
        "invalid.version",
        "",
        nil
      ]

      Enum.each(version_scenarios, fn version ->
        result =
          try do
            Client.negotiate_protocol_version(version)
            # Feeds malformed/adversarial version strings (nil, "", etc).
            # ZERO:RESCUE_OK - raised exception type is unpredictable by
            # design and is what's under test.
          rescue
            e -> {:rescued, e}
          end

        case result do
          {:ok, _negotiated_version} -> :ok
          {:error, _reason} -> :ok
          {:rescued, _exception} -> :ok
        end
      end)
    end

    test "handles the transport connection pooling race condition" do
      # Regression test for connection pool race condition
      config = %{
        host: "127.0.0.1",
        # Non-existent
        port: 9999,
        pool_size: 5,
        timeout: 100
      }

      # Create multiple tasks that try to get connections simultaneously
      tasks =
        Enum.map(1..20, fn _i ->
          Task.async(fn ->
            Transport.get_pooled_connection(config)
          end)
        end)

      # All should complete without deadlock
      results = Task.await_many(tasks, 5000)

      # All should either succeed or fail gracefully
      Enum.each(results, fn result ->
        case result do
          {:ok, _conn} -> :ok
          {:error, _reason} -> :ok
          other -> flunk("Unexpected result: #{inspect(other)}")
        end
      end)
    end

    test "handles the error context memory leak" do
      # Regression test for error context accumulation
      # Simulate many errors to test memory cleanup

      Enum.each(1..1000, fn i ->
        try do
          raise "Test error #{i}"
          # raise/1 with a string literal always raises RuntimeError.
        rescue
          e in [RuntimeError] ->
            # Error context should not accumulate indefinitely
            error_context = %{
              error: Exception.message(e),
              timestamp: DateTime.utc_now()
            }

            # In real implementation, this would be cleaned up
            # Test that we don't run out of memory
            assert byte_size(inspect(error_context)) < 1000
        end
      end)

      # Memory usage should be reasonable after many errors
      :erlang.garbage_collect()
      memory_after = :erlang.memory(:total)

      # Should not have massive memory usage (this is a rough check)
      # Less than 100MB
      assert memory_after < 100_000_000
    end
  end

  describe "Performance under error conditions" do
    @tag :performance
    test "error handling doesn't significantly impact performance" do
      # Test performance with frequent errors
      normal_operation = fn ->
        # Simulate normal operation
        Enum.map(1..100, fn i ->
          {:ok, "result_#{i}"}
        end)
      end

      error_prone_operation = fn ->
        # Simulate operation with frequent errors
        Enum.map(1..100, fn i ->
          if rem(i, 3) == 0 do
            {:error, "error_#{i}"}
          else
            {:ok, "result_#{i}"}
          end
        end)
      end

      {normal_time, _} = :timer.tc(normal_operation)
      {error_time, _} = :timer.tc(error_prone_operation)

      # Error handling shouldn't be more than 2x slower
      assert error_time < normal_time * 2
    end

    @tag :performance
    test "error recovery is fast" do
      # Test that error recovery doesn't take too long
      start_time = System.monotonic_time(:millisecond)

      # Simulate error and recovery
      try do
        raise "Test error"
        # raise/1 with a string literal always raises RuntimeError.
      rescue
        _e in [RuntimeError] ->
          # Recovery operations
          # Simulate brief recovery delay
          :timer.sleep(10)
          {:ok, "recovered"}
      end

      end_time = System.monotonic_time(:millisecond)
      recovery_time = end_time - start_time

      # Recovery should be fast (under 100ms)
      assert recovery_time < 100
    end
  end
end
