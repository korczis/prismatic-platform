defmodule Prismatic.MCP.Client.WorkerTest do
  use ExUnit.Case, async: true
  alias Prismatic.MCP.Client.Worker

  setup_all do
    # Start Fuse application for circuit breaker
    {:ok, _} = Application.ensure_all_started(:fuse)
    :ok
  end

  describe "Worker initialization" do
    test "starts successfully" do
      assert {:ok, pid} = Worker.start_link([])
      assert Process.alive?(pid)
    end

    test "initializes with Req client" do
      {:ok, pid} = Worker.start_link([])
      state = :sys.get_state(pid)
      assert Map.has_key?(state, :client)
      assert Map.has_key?(state, :fuse)
    end
  end

  describe "HTTP requests (integration)" do
    setup do
      {:ok, worker} = Worker.start_link([])
      {:ok, worker: worker}
    end

    @tag :integration
    test "handles GET request successfully", %{worker: worker} do
      # Using httpbin.org for testing (requires internet)
      result = Worker.request(worker, :get, "https://httpbin.org/get", %{}, timeout: 10_000)

      assert {:ok, body} = result
      assert is_map(body)
    end

    @tag :integration
    test "handles POST request successfully", %{worker: worker} do
      # Using httpbin.org for testing (requires internet)
      body = %{test: "data", value: 123}
      result = Worker.request(worker, :post, "https://httpbin.org/post", body, timeout: 10_000)

      assert {:ok, response} = result
      assert is_map(response)
    end

    test "returns error for invalid URL", %{worker: worker} do
      result =
        Worker.request(worker, :get, "http://invalid-domain-that-does-not-exist-12345.com", %{})

      assert {:error, :connection_failed, _reason} = result
    end

    @tag :integration
    test "returns error for 404 status", %{worker: worker} do
      result =
        Worker.request(worker, :get, "https://httpbin.org/status/404", %{}, timeout: 10_000)

      assert {:error, :http_error, %{status: 404}} = result
    end

    @tag :integration
    test "returns error for 500 status", %{worker: worker} do
      result =
        Worker.request(worker, :post, "https://httpbin.org/status/500", %{}, timeout: 10_000)

      assert {:error, :http_error, %{status: 500}} = result
    end
  end

  describe "timeout handling" do
    setup do
      {:ok, worker} = Worker.start_link([])
      {:ok, worker: worker}
    end

    @tag :integration
    @tag timeout: 15_000
    test "respects custom timeout", %{worker: worker} do
      # httpbin.org/delay/:n delays response by n seconds
      # This should timeout with 1 second timeout
      result = Worker.request(worker, :get, "https://httpbin.org/delay/5", %{}, timeout: 1_000)

      # Should timeout or return connection error
      assert match?({:error, _, _}, result)
    end
  end

  describe "JSON encoding/decoding" do
    setup do
      {:ok, worker} = Worker.start_link([])
      {:ok, worker: worker}
    end

    @tag :integration
    test "properly encodes request body to JSON", %{worker: worker} do
      body = %{
        string: "test",
        number: 42,
        boolean: true,
        nested: %{key: "value"}
      }

      result = Worker.request(worker, :post, "https://httpbin.org/post", body, timeout: 10_000)

      assert {:ok, response} = result
      # httpbin echoes back the JSON data
      assert is_map(response)
    end
  end

  describe "circuit breaker functionality" do
    setup do
      {:ok, worker} = Worker.start_link([])
      state = :sys.get_state(worker)

      # Reset the circuit breaker to known state
      :fuse.reset(state.fuse)

      {:ok, worker: worker, fuse: state.fuse}
    end

    test "circuit breaker is installed on worker startup", %{fuse: fuse} do
      # Check that the fuse exists
      assert :fuse.ask(fuse, :sync) == :ok
    end

    test "successful request resets circuit breaker", %{worker: worker, fuse: fuse} do
      # Make a successful request
      Worker.request(worker, :get, "https://httpbin.org/get", %{}, timeout: 10_000)

      # Circuit should still be closed (ok state)
      assert :fuse.ask(fuse, :sync) == :ok
    end

    test "failed request melts the fuse", %{worker: worker, fuse: fuse} do
      # Initial state should be ok
      assert :fuse.ask(fuse, :sync) == :ok

      # Make a failing request
      Worker.request(worker, :get, "http://invalid-domain-12345.com", %{}, timeout: 1000)

      # Fuse should still be ok (takes 5 failures within 60s to blow)
      assert :fuse.ask(fuse, :sync) == :ok
    end

    test "circuit opens after threshold failures", %{worker: worker, fuse: fuse} do
      # Make 6 consecutive failing requests quickly (above threshold of 5)
      # Must happen fast enough to be within the 60s window
      for _ <- 1..6 do
        Worker.request(worker, :get, "http://invalid-domain-12345.com", %{}, timeout: 100)
      end

      # Give circuit breaker a moment to process
      Process.sleep(50)

      # Circuit should now be blown (open)
      assert :fuse.ask(fuse, :sync) == :blown
    end

    test "requests fail fast when circuit is open", %{worker: worker, fuse: fuse} do
      # Blow the fuse by making 6 failing requests rapidly
      for _ <- 1..6 do
        Worker.request(worker, :get, "http://invalid-domain-12345.com", %{}, timeout: 100)
      end

      # Give circuit breaker a moment to process
      Process.sleep(50)

      # Verify circuit is blown
      assert :fuse.ask(fuse, :sync) == :blown

      # Next request should fail immediately with circuit_open error
      start_time = System.monotonic_time(:millisecond)
      result = Worker.request(worker, :get, "http://any-url.com", %{})
      end_time = System.monotonic_time(:millisecond)

      # Should fail fast (< 200ms)
      assert end_time - start_time < 200
      assert {:error, :circuit_open, _} = result
    end

    test "circuit breaker emits telemetry on success", %{worker: worker} do
      # Attach telemetry handler
      test_pid = self()
      handler_id = "test-cb-success-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :worker, :circuit_breaker, :success],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_cb_success, metadata})
        end,
        nil
      )

      # Make successful request
      Worker.request(worker, :get, "https://httpbin.org/get", %{}, timeout: 10_000)

      # Should receive telemetry event
      assert_receive {:telemetry_cb_success, metadata}, 1000
      assert Map.has_key?(metadata, :fuse)

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "circuit breaker emits telemetry on failure", %{worker: worker} do
      # Attach telemetry handler
      test_pid = self()
      handler_id = "test-cb-failure-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :worker, :circuit_breaker, :failure],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_cb_failure, metadata})
        end,
        nil
      )

      # Make failing request
      Worker.request(worker, :get, "http://invalid-domain-12345.com", %{}, timeout: 500)

      # Should receive telemetry event
      assert_receive {:telemetry_cb_failure, metadata}, 1000
      assert Map.has_key?(metadata, :fuse)

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "circuit breaker emits telemetry when circuit opens", %{worker: worker} do
      # Attach telemetry handler
      test_pid = self()
      handler_id = "test-cb-open-#{:rand.uniform(10000)}"

      :telemetry.attach(
        handler_id,
        [:mcp, :worker, :circuit_breaker, :open],
        fn _name, _measurements, metadata, _config ->
          send(test_pid, {:telemetry_cb_open, metadata})
        end,
        nil
      )

      # Blow the fuse with rapid failures
      for _ <- 1..6 do
        Worker.request(worker, :get, "http://invalid-domain-12345.com", %{}, timeout: 100)
      end

      Process.sleep(50)

      # Make one more request to trigger the open telemetry event
      Worker.request(worker, :get, "http://any-url.com", %{})

      # Should receive telemetry event
      assert_receive {:telemetry_cb_open, metadata}, 1000
      assert Map.has_key?(metadata, :fuse)

      # Cleanup
      :telemetry.detach(handler_id)
    end

    test "circuit breaker state can be queried", %{fuse: fuse} do
      # Check that we can query the fuse state
      state = :fuse.ask(fuse, :sync)

      # Should return either :ok or :blown
      assert state in [:ok, :blown]
    end

    test "multiple workers have independent circuit breakers" do
      {:ok, worker1} = Worker.start_link([])
      {:ok, worker2} = Worker.start_link([])

      state1 = :sys.get_state(worker1)
      state2 = :sys.get_state(worker2)

      # Each worker should have its own fuse
      assert state1.fuse != state2.fuse

      # Blow worker1's circuit with rapid failures
      for _ <- 1..6 do
        Worker.request(worker1, :get, "http://invalid-domain-12345.com", %{}, timeout: 100)
      end

      Process.sleep(50)

      # Worker1 circuit should be blown
      assert :fuse.ask(state1.fuse, :sync) == :blown

      # Worker2 circuit should still be ok
      assert :fuse.ask(state2.fuse, :sync) == :ok
    end
  end
end
