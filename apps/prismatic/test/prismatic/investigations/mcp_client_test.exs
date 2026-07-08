defmodule Prismatic.Investigations.MCPClientTest do
  use ExUnit.Case, async: true
  # doctest  Prismatic.Investigations.MCPClient
  # (broken: %{...} placeholder in @doc)

  alias Prismatic.Investigations.MCPClient
  alias Prismatic.Investigations.MCPClient.CircuitBreaker

  setup do
    # Reset circuit breaker before each test
    MCPClient.reset_circuit_breaker()

    :ok
  end

  describe "execute_agent/1" do
    test "validates required fields" do
      # Missing agent_id
      assert {:error, {:missing_required_fields, fields}} =
               MCPClient.execute_agent(%{
                 prompt: "test",
                 context: %{}
               })

      assert :agent_id in fields
    end

    test "respects circuit breaker open state" do
      # Force circuit breaker open
      for _ <- 1..5 do
        GenServer.cast(CircuitBreaker, {:failure, :timeout})
      end

      # Verify circuit is open
      assert %{status: :open} = MCPClient.circuit_status()

      # Request should be rejected
      assert {:error, :circuit_open} =
               MCPClient.execute_agent(%{
                 agent_id: "test-agent",
                 prompt: "test prompt",
                 context: %{run_id: "test-run"}
               })
    end
  end

  describe "circuit_status/0" do
    test "returns circuit breaker status" do
      status = MCPClient.circuit_status()

      assert is_map(status)
      assert status.status in [:closed, :open, :half_open]
      assert is_integer(status.failure_count)
      assert is_integer(status.total_requests)
    end
  end

  describe "reset_circuit_breaker/0" do
    test "resets circuit breaker to closed state" do
      # Force failures
      for _ <- 1..3 do
        GenServer.cast(CircuitBreaker, {:failure, :timeout})
      end

      # Reset
      assert :ok = MCPClient.reset_circuit_breaker()

      # Verify reset
      status = MCPClient.circuit_status()
      assert status.status == :closed
      assert status.failure_count == 0
    end
  end
end
