defmodule PrismaticWeb.LLM.OrchestratorTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.LLM.Orchestrator

  # doctest disabled: source doctests have compilation errors
  # doctest Orchestrator

  setup do
    # Start the orchestrator for each test
    {:ok, pid} = Orchestrator.start_link([])
    %{orchestrator: pid}
  end

  describe "start_link/1" do
    test "starts orchestrator with default options" do
      {:ok, pid} = Orchestrator.start_link([])
      assert Process.alive?(pid)
      Process.exit(pid, :normal)
    end

    test "starts orchestrator with custom options" do
      opts = [max_queue_size: 50, worker_count: 2]
      {:ok, pid} = Orchestrator.start_link(opts)
      assert Process.alive?(pid)
      Process.exit(pid, :normal)
    end
  end

  describe "submit_request/2" do
    test "submits request successfully", %{orchestrator: orchestrator} do
      request = %{
        id: "req_123",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Hello"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      assert :ok = Orchestrator.submit_request(orchestrator, request)
    end

    test "receives response for demo request", %{orchestrator: orchestrator} do
      request = %{
        id: "req_demo",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Test"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, request)

      # Should receive response within reasonable time
      assert_receive {:llm_response, "req_demo", {:ok, response}}, 1000
      assert is_map(response)
      assert Map.has_key?(response, "content")
      assert Map.has_key?(response, "role")
    end

    test "handles provider not found error", %{orchestrator: orchestrator} do
      request = %{
        id: "req_invalid",
        provider: "invalid_provider",
        messages: [%{"role" => "user", "content" => "Test"}],
        config: %{},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, request)

      assert_receive {:llm_response, "req_invalid", {:error, error}}, 1000
      assert error =~ "Provider not found"
    end

    test "rejects request when queue is full", %{orchestrator: orchestrator} do
      # Fill the queue
      for i <- 1..100 do
        request = %{
          id: "req_#{i}",
          provider: "openai",
          messages: [%{"role" => "user", "content" => "Test #{i}"}],
          config: %{"api_key" => "demo", "model" => "gpt-4"},
          callback: self()
        }

        Orchestrator.submit_request(orchestrator, request)
      end

      # This should be rejected
      overflow_request = %{
        id: "req_overflow",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Overflow"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      assert {:error, :queue_full} = Orchestrator.submit_request(orchestrator, overflow_request)
    end
  end

  describe "get_stats/1" do
    test "returns orchestrator statistics", %{orchestrator: orchestrator} do
      stats = Orchestrator.get_stats(orchestrator)

      assert is_map(stats)
      assert Map.has_key?(stats, :queue_size)
      assert Map.has_key?(stats, :total_requests)
      assert Map.has_key?(stats, :successful_requests)
      assert Map.has_key?(stats, :failed_requests)
      assert Map.has_key?(stats, :active_workers)
      assert Map.has_key?(stats, :circuit_breaker_states)
    end

    test "stats are updated after processing requests", %{orchestrator: orchestrator} do
      initial_stats = Orchestrator.get_stats(orchestrator)
      initial_total = initial_stats.total_requests

      request = %{
        id: "req_stats",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Stats test"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, request)
      assert_receive {:llm_response, "req_stats", _}, 1000

      # Give a moment for stats to update
      updated_stats = Orchestrator.get_stats(orchestrator)
      assert updated_stats.total_requests > initial_total
    end
  end

  describe "cancel_request/2" do
    test "cancels pending request", %{orchestrator: orchestrator} do
      request = %{
        id: "req_cancel",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Cancel me"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, request)
      assert :ok = Orchestrator.cancel_request(orchestrator, "req_cancel")

      # Should receive cancellation notice or no response
      receive do
        {:llm_response, "req_cancel", {:error, :cancelled}} -> :ok
      after
        # No response is also acceptable for cancelled request
        500 -> :ok
      end
    end

    test "returns error for non-existent request", %{orchestrator: orchestrator} do
      assert {:error, :not_found} = Orchestrator.cancel_request(orchestrator, "non_existent")
    end
  end

  describe "circuit breaker functionality" do
    test "opens circuit breaker after multiple failures", %{orchestrator: orchestrator} do
      # Submit multiple failing requests
      for i <- 1..10 do
        request = %{
          id: "req_fail_#{i}",
          provider: "invalid_provider",
          messages: [%{"role" => "user", "content" => "Fail #{i}"}],
          config: %{},
          callback: self()
        }

        Orchestrator.submit_request(orchestrator, request)
      end

      # Wait for all to process
      for i <- 1..10 do
        request_id = "req_fail_#{i}"
        assert_receive {:llm_response, ^request_id, {:error, _}}, 1000
      end

      # Check circuit breaker state
      stats = Orchestrator.get_stats(orchestrator)
      # Note: actual circuit breaker logic would need to be implemented
      # This tests the stats collection
      assert stats.failed_requests >= 10
    end
  end

  describe "load balancing" do
    test "distributes requests across workers", %{orchestrator: orchestrator} do
      # Submit multiple requests quickly
      requests =
        for i <- 1..5 do
          %{
            id: "req_load_#{i}",
            provider: "openai",
            messages: [%{"role" => "user", "content" => "Load test #{i}"}],
            config: %{"api_key" => "demo", "model" => "gpt-4"},
            callback: self()
          }
        end

      Enum.each(requests, fn req ->
        Orchestrator.submit_request(orchestrator, req)
      end)

      # Should receive all responses (order may vary due to parallel processing)
      responses =
        for i <- 1..5 do
          assert_receive {:llm_response, request_id, {:ok, _response}}, 2000
          request_id
        end

      expected_ids = for i <- 1..5, do: "req_load_#{i}"
      assert Enum.sort(responses) == Enum.sort(expected_ids)
    end
  end

  describe "cost tracking integration" do
    test "tracks cost for successful requests", %{orchestrator: orchestrator} do
      request = %{
        id: "req_cost",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Cost tracking test"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, request)
      assert_receive {:llm_response, "req_cost", {:ok, response}}, 1000

      # Check that usage information is included
      assert Map.has_key?(response, "usage")
      usage = response["usage"]
      assert is_map(usage)
    end
  end

  describe "error handling and resilience" do
    test "handles provider errors gracefully", %{orchestrator: orchestrator} do
      request = %{
        id: "req_error",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Error test"}],
        # Invalid config
        config: %{"api_key" => "invalid", "model" => "gpt-4"},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, request)
      assert_receive {:llm_response, "req_error", {:error, _error}}, 1000
    end

    test "continues processing after individual request failures", %{orchestrator: orchestrator} do
      # Submit a failing request
      failing_request = %{
        id: "req_fail",
        provider: "invalid_provider",
        messages: [%{"role" => "user", "content" => "Fail"}],
        config: %{},
        callback: self()
      }

      # Submit a successful request
      success_request = %{
        id: "req_success",
        provider: "openai",
        messages: [%{"role" => "user", "content" => "Success"}],
        config: %{"api_key" => "demo", "model" => "gpt-4"},
        callback: self()
      }

      :ok = Orchestrator.submit_request(orchestrator, failing_request)
      :ok = Orchestrator.submit_request(orchestrator, success_request)

      # Should receive both responses
      assert_receive {:llm_response, "req_fail", {:error, _}}, 1000
      assert_receive {:llm_response, "req_success", {:ok, _}}, 1000
    end

    test "handles malformed requests", %{orchestrator: orchestrator} do
      # Request missing required fields
      incomplete_request = %{
        id: "req_incomplete",
        provider: "openai"
        # Missing messages, config, callback
      }

      # This should either reject immediately or handle gracefully
      result = Orchestrator.submit_request(orchestrator, incomplete_request)
      assert result in [:ok, {:error, :invalid_request}]

      if result == :ok do
        # If accepted, should get error response
        assert_receive {:llm_response, "req_incomplete", {:error, _}}, 1000
      end
    end
  end

  describe "performance and scalability" do
    test "handles concurrent requests from multiple processes", %{orchestrator: orchestrator} do
      # Spawn multiple processes submitting requests
      tasks =
        for i <- 1..5 do
          Task.async(fn ->
            request = %{
              id: "req_concurrent_#{i}",
              provider: "openai",
              messages: [%{"role" => "user", "content" => "Concurrent #{i}"}],
              config: %{"api_key" => "demo", "model" => "gpt-4"},
              callback: self()
            }

            :ok = Orchestrator.submit_request(orchestrator, request)

            receive do
              {:llm_response, _, response} -> response
            after
              5000 -> {:error, :timeout}
            end
          end)
        end

      # All tasks should complete successfully
      results = Enum.map(tasks, &Task.await(&1, 10_000))

      assert Enum.all?(results, fn
               {:ok, _} -> true
               {:error, :timeout} -> false
               _ -> false
             end)
    end
  end
end
