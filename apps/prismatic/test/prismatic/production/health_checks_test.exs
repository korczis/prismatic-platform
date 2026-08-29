defmodule Prismatic.Production.HealthChecksTest do
  use Prismatic.DataCase, async: true

  doctest Prismatic.Production.HealthChecks

  alias Prismatic.Production.HealthChecks

  setup do
    # Start health checks system
    {:ok, pid} = start_supervised(HealthChecks)
    %{health_pid: pid}
  end

  describe "check/0" do
    test "performs comprehensive health check" do
      {:ok, result} = HealthChecks.check()

      assert result.status in [:healthy, :degraded, :unhealthy]
      assert %DateTime{} = result.timestamp
      assert is_binary(result.version)
      assert is_map(result.checks)
    end

    test "includes database check" do
      {:ok, result} = HealthChecks.check()

      assert Map.has_key?(result.checks, :database)
      assert result.checks.database in [:healthy, :degraded, :unhealthy]
    end

    test "includes cache check" do
      {:ok, result} = HealthChecks.check()

      assert Map.has_key?(result.checks, :cache)
    end

    test "includes pubsub check" do
      {:ok, result} = HealthChecks.check()

      assert Map.has_key?(result.checks, :pubsub)
    end
  end

  describe "check_database/0" do
    test "returns healthy for working database" do
      assert {:ok, :healthy} = HealthChecks.check_database()
    end

    test "executes simple query" do
      # Database should respond to SELECT 1
      assert {:ok, :healthy} = HealthChecks.check_database()
    end
  end

  describe "check_cache/0" do
    test "returns healthy when ETS tables exist" do
      assert {:ok, status} = HealthChecks.check_cache()
      assert status in [:healthy, :degraded]
    end
  end

  describe "check_pubsub/0" do
    test "returns healthy for working pubsub" do
      assert {:ok, :healthy} = HealthChecks.check_pubsub()
    end

    test "can publish and receive messages" do
      # The health check itself does this internally
      assert {:ok, :healthy} = HealthChecks.check_pubsub()
    end
  end

  describe "circuit breaker" do
    test "starts in closed state" do
      {:ok, state} = HealthChecks.get_circuit_state(:test_service)
      assert state == :closed
    end

    test "executes function when circuit is closed" do
      result =
        HealthChecks.with_circuit_breaker(:test_service, fn ->
          :test_result
        end)

      assert {:ok, :test_result} = result
    end

    test "records failure and opens circuit after threshold" do
      # Execute failing function multiple times
      for _ <- 1..6 do
        HealthChecks.with_circuit_breaker(:failing_service, fn ->
          raise "Test failure"
        end)
      end

      # Circuit should be open
      {:ok, state} = HealthChecks.get_circuit_state(:failing_service)
      assert state == :open
    end

    test "fails fast when circuit is open" do
      # Open the circuit manually
      HealthChecks.open_circuit(:test_circuit)

      result =
        HealthChecks.with_circuit_breaker(:test_circuit, fn ->
          :should_not_execute
        end)

      assert {:error, :circuit_open} = result
    end

    test "can manually close circuit" do
      HealthChecks.open_circuit(:manual_test)
      {:ok, :open} = HealthChecks.get_circuit_state(:manual_test)

      HealthChecks.close_circuit(:manual_test)
      {:ok, :closed} = HealthChecks.get_circuit_state(:manual_test)
    end
  end

  describe "check_external_service/1" do
    test "returns healthy for closed circuit" do
      assert {:ok, :healthy} = HealthChecks.check_external_service(:test_service)
    end

    test "returns degraded for open circuit" do
      HealthChecks.open_circuit(:degraded_service)
      assert {:ok, :degraded} = HealthChecks.check_external_service(:degraded_service)
    end
  end
end
