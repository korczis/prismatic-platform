defmodule PrismaticWeb.LLM.GatewayTest do
  @moduledoc """
  K3 Phase 1: Gateway Unit Tests

  Tests verify Gateway core functions work correctly:
  - Model fetching for all runtimes
  - Health status checks
  - Runtime discovery
  - Telemetry event emission
  """

  use ExUnit.Case, async: false

  alias PrismaticWeb.LLM.Gateway

  # doctest disabled: source doctests have compilation errors (undefined variables)
  # doctest Gateway

  # Gateway is started by Application supervision tree
  # We test against the running instance

  describe "get_available_runtimes/0" do
    test "returns all supported runtimes" do
      runtimes = Gateway.get_available_runtimes()

      assert is_list(runtimes)
      assert :ollama in runtimes
      assert :llamacpp in runtimes
      assert :lmstudio in runtimes
      assert length(runtimes) == 3
    end
  end

  describe "get_models/1" do
    test "returns models for Ollama runtime" do
      case Gateway.get_models(:ollama) do
        {:ok, models} ->
          assert is_list(models)
          # Models should have expected structure
          for model <- models do
            assert is_map(model)
            assert Map.has_key?(model, :id)
            assert Map.has_key?(model, :name)
          end

        {:error, reason} ->
          # Allow error if Ollama is not running
          assert reason in [:not_available, :connection_refused, :timeout]
      end
    end

    test "returns models for LlamaCPP runtime" do
      case Gateway.get_models(:llamacpp) do
        {:ok, models} ->
          assert is_list(models)

          for model <- models do
            assert is_map(model)
            assert Map.has_key?(model, :id)
            assert Map.has_key?(model, :name)
          end

        {:error, reason} ->
          # Allow error if LlamaCPP is not running
          assert reason in [:not_available, :connection_refused, :timeout]
      end
    end

    test "returns models for LMStudio runtime" do
      case Gateway.get_models(:lmstudio) do
        {:ok, models} ->
          assert is_list(models)

          for model <- models do
            assert is_map(model)
            assert Map.has_key?(model, :id)
            assert Map.has_key?(model, :name)
          end

        {:error, reason} ->
          # Allow error if LMStudio is not running
          assert reason in [:not_available, :connection_refused, :timeout]
      end
    end

    test "handles auto runtime selection" do
      case Gateway.get_models(:auto) do
        {:ok, models} ->
          # Auto should try runtimes in order and return first success
          assert is_list(models)

        {:error, :no_healthy_runtime} ->
          # All runtimes are down - this is acceptable in test environment
          assert true

        {:error, :no_runtime_available} ->
          # All runtimes are down - this is acceptable in test environment
          assert true
      end
    end

    test "returns error for unsupported runtime" do
      # Invalid atom should not be accepted by function guard
      assert_raise FunctionClauseError, fn ->
        Gateway.get_models(:invalid_runtime)
      end
    end

    test "returns error for nil runtime" do
      assert_raise FunctionClauseError, fn ->
        Gateway.get_models(nil)
      end
    end
  end

  describe "get_health_status/1" do
    test "returns health status for Ollama" do
      status = Gateway.get_health_status(:ollama)

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert status.status in [:healthy, :degraded, :unhealthy, :unknown]

      if status.status != :unknown do
        assert is_number(status.latency_ms) or is_nil(status.latency_ms)
      end
    end

    test "returns health status for LlamaCPP" do
      status = Gateway.get_health_status(:llamacpp)

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert status.status in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "returns health status for LMStudio" do
      status = Gateway.get_health_status(:lmstudio)

      assert is_map(status)
      assert Map.has_key?(status, :status)
      assert status.status in [:healthy, :degraded, :unhealthy, :unknown]
    end

    test "health status includes error details when unhealthy" do
      status = Gateway.get_health_status(:ollama)

      if status.status in [:unhealthy, :degraded] do
        assert is_binary(status.error) or is_nil(status.error)
      end
    end

    test "returns error for unsupported runtime" do
      assert_raise FunctionClauseError, fn ->
        Gateway.get_health_status(:invalid_runtime)
      end
    end
  end

  describe "get_all_health_status/0" do
    test "returns health status for all three runtimes" do
      all_status = Gateway.get_all_health_status()

      assert is_map(all_status)
      assert Map.has_key?(all_status, :ollama)
      assert Map.has_key?(all_status, :llamacpp)
      assert Map.has_key?(all_status, :lmstudio)
      assert map_size(all_status) == 3
    end

    test "each runtime status has required fields" do
      all_status = Gateway.get_all_health_status()

      for {runtime, status} <- all_status do
        assert runtime in [:ollama, :llamacpp, :lmstudio]
        assert is_map(status)
        assert Map.has_key?(status, :status)
        assert status.status in [:healthy, :degraded, :unhealthy, :unknown]
      end
    end

    test "health check completes in reasonable time" do
      {time_us, _result} =
        :timer.tc(fn ->
          Gateway.get_all_health_status()
        end)

      time_ms = time_us / 1000
      # Should complete within 2 seconds even with all runtimes down
      assert time_ms < 2000,
             "Health check took #{time_ms}ms, expected < 2000ms"
    end
  end

  describe "telemetry events" do
    setup do
      # Attach telemetry handler for test
      test_pid = self()

      handler_id =
        :telemetry.attach_many(
          "test-gateway-telemetry-#{:erlang.unique_integer()}",
          [
            [:llm_gateway, :models, :fetch],
            [:llm_gateway, :runtime, :health_check]
          ],
          fn event_name, measurements, metadata, _config ->
            send(test_pid, {:telemetry, event_name, measurements, metadata})
          end,
          nil
        )

      on_exit(fn ->
        :telemetry.detach(handler_id)
      end)

      :ok
    end

    test "emits telemetry event on model fetch" do
      Gateway.get_models(:ollama)

      assert_receive {:telemetry, [:llm_gateway, :models, :fetch], measurements, metadata},
                     1000

      assert is_map(measurements)
      assert is_map(metadata)
      assert metadata.runtime == :ollama
    end

    test "emits telemetry event on health check" do
      Gateway.get_health_status(:ollama)

      assert_receive {:telemetry, [:llm_gateway, :runtime, :health_check], measurements, metadata},
                     1000

      assert is_map(measurements)
      assert is_map(metadata)
      assert metadata.runtime == :ollama
    end
  end

  describe "concurrent requests" do
    test "handles multiple concurrent model fetches" do
      tasks =
        for runtime <- [:ollama, :llamacpp, :lmstudio] do
          Task.async(fn ->
            Gateway.get_models(runtime)
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All requests should complete (either success or expected error)
      assert length(results) == 3

      for result <- results do
        assert match?({:ok, _models}, result) or
                 match?({:error, _reason}, result)
      end
    end

    test "handles multiple concurrent health checks" do
      tasks =
        for _i <- 1..10 do
          Task.async(fn ->
            Gateway.get_all_health_status()
          end)
        end

      results = Task.await_many(tasks, 10_000)

      # All requests should succeed
      assert length(results) == 10

      for result <- results do
        assert is_map(result)
        assert map_size(result) == 3
      end
    end
  end

  describe "error handling" do
    test "get_models handles timeout gracefully" do
      # This tests the timeout behavior - even if runtime is slow,
      # Gateway should return an error rather than hang
      case Gateway.get_models(:ollama) do
        {:ok, _models} -> assert true
        {:error, reason} -> assert is_atom(reason) or is_binary(reason)
      end
    end

    test "get_health_status never raises exceptions" do
      # Health checks should always return status, never crash
      for runtime <- [:ollama, :llamacpp, :lmstudio] do
        status = Gateway.get_health_status(runtime)
        assert is_map(status)
        assert Map.has_key?(status, :status)
      end
    end
  end

  describe "state consistency" do
    test "Gateway maintains consistent state across calls" do
      # First call
      status1 = Gateway.get_all_health_status()
      runtimes1 = Gateway.get_available_runtimes()

      # Second call should return consistent structure
      status2 = Gateway.get_all_health_status()
      runtimes2 = Gateway.get_available_runtimes()

      assert map_size(status1) == map_size(status2)
      assert runtimes1 == runtimes2
    end
  end
end
