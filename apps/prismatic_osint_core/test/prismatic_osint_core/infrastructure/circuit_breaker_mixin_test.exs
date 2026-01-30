defmodule PrismaticOsintCore.Infrastructure.CircuitBreakerMixinTest do
  use ExUnit.Case, async: false

  alias PrismaticOsintCore.Infrastructure.CircuitBreakerMixin

  # Test adapter using the mixin
  defmodule TestAdapter do
    use CircuitBreakerMixin,
      failure_threshold: 3,
      recovery_timeout: 1_000,
      success_threshold: 2

    def fetch_data do
      with_circuit_breaker(fn ->
        {:ok, "data"}
      end)
    end

    def fetch_with_fallback do
      with_circuit_breaker(
        fn -> {:error, :api_error} end,
        fallback: fn -> {:ok, "cached_data"} end
      )
    end

    def failing_call do
      with_circuit_breaker(fn ->
        raise "API error"
      end)
    end

    def slow_call do
      with_circuit_breaker(
        fn ->
          Process.sleep(2_000)
          {:ok, "result"}
        end,
        timeout: 100
      )
    end
  end

  setup do
    # The registry and supervisor are started by the application.
    # We just need to ensure they are running - if not, skip the test.
    case Process.whereis(PrismaticOsintCore.CircuitBreakerSupervisor) do
      nil ->
        # Infrastructure not running - try to start it for isolated test runs
        {:ok, _} =
          start_supervised!(
            {Registry, keys: :unique, name: PrismaticOsintCore.CircuitBreakerRegistry}
          )

        {:ok, _} = start_supervised!(PrismaticOsintCore.CircuitBreakerSupervisor)

      _pid ->
        # Already running from application - use existing infrastructure
        :ok
    end

    # Reset circuit breakers to ensure test isolation
    # Each test should start with a clean slate
    for {service_name, _pid} <-
          PrismaticOsintCore.CircuitBreakerSupervisor.list_circuit_breakers() do
      PrismaticOsintCore.Infrastructure.CircuitBreaker.reset(service_name)
    end

    :ok
  end

  describe "basic integration" do
    test "successful calls work through circuit breaker" do
      assert {:ok, "data"} = TestAdapter.fetch_data()
    end

    test "circuit breaker status is accessible" do
      assert {:ok, status} = TestAdapter.circuit_breaker_status()
      assert status in [:closed, :open, :half_open]
    end

    test "circuit breaker stats are accessible" do
      assert {:ok, stats} = TestAdapter.circuit_breaker_stats()
      assert is_map(stats)
      assert Map.has_key?(stats, :status)
      assert Map.has_key?(stats, :failure_count)
    end

    test "service name derived from module name" do
      service_name = TestAdapter.circuit_breaker_service_name()
      assert service_name == :test_adapter
    end
  end

  describe "failure handling" do
    test "errors increment failure count" do
      # Get initial stats
      {:ok, initial_stats} = TestAdapter.circuit_breaker_stats()
      initial_count = initial_stats.failure_count

      # Trigger failure
      TestAdapter.failing_call()

      # Check failure count increased
      {:ok, final_stats} = TestAdapter.circuit_breaker_stats()
      assert final_stats.failure_count == initial_count + 1
    end

    test "circuit opens after threshold failures" do
      # Trigger 3 failures (threshold)
      TestAdapter.failing_call()
      TestAdapter.failing_call()
      TestAdapter.failing_call()

      # Circuit should be open
      {:ok, status} = TestAdapter.circuit_breaker_status()
      assert status == :open
    end

    test "open circuit uses fallback" do
      # Open circuit (need 3 failures with threshold=3)
      TestAdapter.failing_call()
      TestAdapter.failing_call()
      TestAdapter.failing_call()

      # Small delay to ensure async cast completes and ETS cache is updated
      Process.sleep(10)

      # Verify circuit is open
      {:ok, status} = TestAdapter.circuit_breaker_status()
      assert status == :open

      # Should use fallback
      assert {:ok, "cached_data"} = TestAdapter.fetch_with_fallback()
    end
  end

  describe "timeout handling" do
    test "timeout triggers circuit breaker" do
      # Get initial stats
      {:ok, initial_stats} = TestAdapter.circuit_breaker_stats()

      # Trigger timeout
      result = TestAdapter.slow_call()

      # Should return timeout error
      assert {:error, :timeout} = result

      # Failure count should increase
      {:ok, final_stats} = TestAdapter.circuit_breaker_stats()
      assert final_stats.failure_count > initial_stats.failure_count
    end
  end

  describe "manual control" do
    test "reset circuit breaker works" do
      # Open circuit
      TestAdapter.failing_call()
      TestAdapter.failing_call()
      TestAdapter.failing_call()

      {:ok, status_before} = TestAdapter.circuit_breaker_status()
      assert status_before == :open

      # Reset
      :ok = TestAdapter.reset_circuit_breaker()

      # Should be closed now
      {:ok, status_after} = TestAdapter.circuit_breaker_status()
      assert status_after == :closed
    end
  end

  describe "configuration" do
    defmodule CustomConfigAdapter do
      use CircuitBreakerMixin,
        failure_threshold: 10,
        recovery_timeout: 60_000,
        success_threshold: 5

      def call_api do
        with_circuit_breaker(fn -> {:ok, "result"} end)
      end
    end

    test "custom configuration is applied" do
      # Ensure circuit breaker is started
      CustomConfigAdapter.call_api()

      {:ok, stats} = CustomConfigAdapter.circuit_breaker_stats()

      # Check custom thresholds
      assert stats.thresholds.failure == 10
      assert stats.thresholds.recovery_timeout_ms == 60_000
      assert stats.thresholds.success == 5
    end
  end

  describe "auto-start behavior" do
    defmodule LazyAdapter do
      use CircuitBreakerMixin

      def first_call do
        with_circuit_breaker(fn -> {:ok, "first"} end)
      end
    end

    test "circuit breaker starts automatically on first use" do
      # Circuit breaker should not be running yet
      service_name = LazyAdapter.circuit_breaker_service_name()

      case Registry.lookup(PrismaticOsintCore.CircuitBreakerRegistry, service_name) do
        [] ->
          # Expected - not started
          :ok

        _ ->
          # Clean up if somehow started
          PrismaticOsintCore.CircuitBreakerSupervisor.stop_circuit_breaker(service_name)
      end

      # First call should start circuit breaker
      assert {:ok, "first"} = LazyAdapter.first_call()

      # Circuit breaker should now be registered
      assert [{_pid, _}] =
               Registry.lookup(PrismaticOsintCore.CircuitBreakerRegistry, service_name)
    end
  end

  describe "concurrent access" do
    defmodule ConcurrentAdapter do
      use CircuitBreakerMixin

      def concurrent_call(id) do
        with_circuit_breaker(fn ->
          Process.sleep(:rand.uniform(10))
          {:ok, id}
        end)
      end
    end

    test "handles concurrent calls correctly" do
      tasks =
        for i <- 1..20 do
          Task.async(fn -> ConcurrentAdapter.concurrent_call(i) end)
        end

      results = Task.await_many(tasks, 5_000)

      # All calls should succeed
      assert length(results) == 20
      assert Enum.all?(results, fn {:ok, _id} -> true end)
    end
  end

  describe "recovery behavior" do
    defmodule RecoveryAdapter do
      use CircuitBreakerMixin,
        failure_threshold: 2,
        recovery_timeout: 500,
        success_threshold: 1

      def failing_call do
        with_circuit_breaker(fn -> {:error, :api_error} end)
      end

      def success_call do
        with_circuit_breaker(fn -> {:ok, "success"} end)
      end
    end

    test "circuit recovers after timeout" do
      # Open circuit (2 failures)
      RecoveryAdapter.failing_call()
      RecoveryAdapter.failing_call()

      {:ok, status_open} = RecoveryAdapter.circuit_breaker_status()
      assert status_open == :open

      # Wait for recovery timeout (500ms)
      Process.sleep(600)

      # Successful call should close circuit
      assert {:ok, "success"} = RecoveryAdapter.success_call()

      {:ok, status_closed} = RecoveryAdapter.circuit_breaker_status()
      assert status_closed in [:half_open, :closed]
    end
  end
end
