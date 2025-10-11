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
      result = Worker.request(worker, :get, "http://invalid-domain-that-does-not-exist-12345.com", %{})

      assert {:error, :connection_failed, _reason} = result
    end

    @tag :integration
    test "returns error for 404 status", %{worker: worker} do
      result = Worker.request(worker, :get, "https://httpbin.org/status/404", %{}, timeout: 10_000)

      assert {:error, :http_error, %{status: 404}} = result
    end

    @tag :integration
    test "returns error for 500 status", %{worker: worker} do
      result = Worker.request(worker, :post, "https://httpbin.org/status/500", %{}, timeout: 10_000)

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
end
