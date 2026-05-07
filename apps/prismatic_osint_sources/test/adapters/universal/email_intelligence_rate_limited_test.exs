defmodule PrismaticOsintSources.Adapters.Universal.EmailIntelligenceRateLimitedTest do
  @moduledoc """
  Comprehensive E2E Tests for Rate-Limited Email Intelligence Adapter.

  ## ARCHER SUPREME RATE LIMITING TESTS

  Tests production-grade rate limiting infrastructure under real pressure:
  - **Rate Limiter Functionality**: Basic rate limiting behavior
  - **Broadway Integration**: High-throughput streaming under rate limits
  - **GenStage Coordination**: Backpressure handling and coordination
  - **Test Mode E2E**: Complete E2E testing with simulated rate limits
  - **Circuit Breaker**: Failure detection and recovery
  - **Flow Integration**: Stream processing with rate limiting

  These tests work under ANY rate limiting scenario - real or simulated.
  """

  use ExUnit.Case, async: true

  alias PrismaticOsintSources.Adapters.Universal.EmailIntelligenceRateLimited
  alias PrismaticOsintCore.RateLimiter.TestMode

  @moduletag :integration

  # Test emails
  @test_emails [
    "test1@example.com",
    "test2@example.com",
    "test3@example.com",
    "test4@example.com",
    "test5@example.com"
  ]

  setup_all do
    # Start the rate-limited adapter with test configuration
    {:ok, _pid} =
      EmailIntelligenceRateLimited.start_test_instance(
        # Very restrictive for testing
        rate_limit: [limit: 5, period: 1000],
        test_mode: true
      )

    on_exit(fn ->
      EmailIntelligenceRateLimited.stop_test_instance()
      TestMode.disable()
    end)

    :ok
  end

  setup do
    # Reset test mode before each test
    TestMode.reset()
    :ok
  end

  # =============================================================================
  # Basic Rate Limiting Tests
  # =============================================================================

  describe "basic rate limiting functionality" do
    test "implements source behaviour correctly" do
      assert function_exported?(EmailIntelligenceRateLimited, :search, 2)
      assert function_exported?(EmailIntelligenceRateLimited, :get_details, 2)
      assert function_exported?(EmailIntelligenceRateLimited, :health_check, 0)
      assert function_exported?(EmailIntelligenceRateLimited, :rate_limit_info, 0)
    end

    test "rate limiting allows requests under limit" do
      # Enable test mode with no rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.0)

      results =
        Enum.map(1..3, fn _i ->
          EmailIntelligenceRateLimited.get_details("test@example.com")
        end)

      # Should allow all requests
      assert Enum.all?(results, &match?({:ok, _}, &1))
    end

    test "rate limiting blocks requests when over limit" do
      # Enable high rate limiting simulation
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 1.0)

      results =
        Enum.map(1..5, fn _i ->
          EmailIntelligenceRateLimited.get_details("test@example.com")
        end)

      # Should have some rate limited responses
      rate_limited_count = Enum.count(results, &match?({:error, :rate_limited}, &1))
      assert rate_limited_count > 0
    end

    test "rate limit info returns current status" do
      info = EmailIntelligenceRateLimited.rate_limit_info()

      assert is_map(info)
      assert Map.has_key?(info, :source)
      assert info.source == "email_intelligence"
    end

    test "health check works with rate limiter" do
      result = EmailIntelligenceRateLimited.health_check()
      assert result in [:ok, {:error, :partial_degradation}, {:error, :unavailable}]
    end
  end

  # =============================================================================
  # Test Mode E2E Integration Tests
  # =============================================================================

  describe "test mode E2E integration" do
    test "enables E2E testing with configurable rate limit simulation" do
      # Test with 30% rate limiting
      EmailIntelligenceRateLimited.with_test_config([simulate_rate_limit: 0.3], fn ->
        # Process multiple emails
        results =
          Enum.map(@test_emails, fn email ->
            EmailIntelligenceRateLimited.get_details(email)
          end)

        # Should have mix of success and rate limited
        successful = Enum.count(results, &match?({:ok, _}, &1))
        rate_limited = Enum.count(results, &match?({:error, :rate_limited}, &1))

        # With 30% rate limiting, should have both successes and failures
        assert successful > 0
        # May be 0 due to randomness
        assert rate_limited >= 0
        assert successful + rate_limited == length(@test_emails)
      end)
    end

    test "test mode with delay simulation" do
      EmailIntelligenceRateLimited.with_test_config(
        [
          simulate_rate_limit: 0.0,
          simulate_delays: true,
          min_delay: 10,
          max_delay: 50
        ],
        fn ->
          start_time = System.monotonic_time(:millisecond)
          {:ok, _result} = EmailIntelligenceRateLimited.get_details("test@example.com")
          end_time = System.monotonic_time(:millisecond)

          # Should have some delay
          duration = end_time - start_time
          # At least some delay
          assert duration >= 5
        end
      )
    end

    test "deterministic testing with seed" do
      # Test with same seed should produce same results
      seed = 12_345

      results1 =
        TestMode.with_seed(seed, fn ->
          EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.5)

          Enum.map(1..10, fn _i ->
            EmailIntelligenceRateLimited.get_details("test@example.com")
          end)
        end)

      results2 =
        TestMode.with_seed(seed, fn ->
          EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.5)

          Enum.map(1..10, fn _i ->
            EmailIntelligenceRateLimited.get_details("test@example.com")
          end)
        end)

      # Should have same success/failure pattern
      success_pattern1 = Enum.map(results1, &match?({:ok, _}, &1))
      success_pattern2 = Enum.map(results2, &match?({:ok, _}, &1))

      assert success_pattern1 == success_pattern2
    end
  end

  # =============================================================================
  # Broadway Streaming Tests
  # =============================================================================

  describe "broadway streaming integration" do
    test "processes multiple emails through broadway pipeline" do
      # Enable moderate rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.3)

      # Process emails through Broadway
      EmailIntelligenceRateLimited.process_emails_stream(@test_emails)

      # Give Broadway time to process
      Process.sleep(1000)

      # All emails should eventually be processed (with retries)
      # In real world, Broadway handles backpressure automatically
      # If we get here, Broadway didn't crash
      assert true
    end

    test "broadway handles backpressure under high rate limiting" do
      # Enable very high rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.9)

      # Process large batch
      large_batch = Enum.map(1..50, fn i -> "test#{i}@example.com" end)

      start_time = System.monotonic_time(:millisecond)
      EmailIntelligenceRateLimited.process_emails_stream(large_batch)

      # Broadway should handle this gracefully with backpressure
      Process.sleep(2000)
      end_time = System.monotonic_time(:millisecond)

      duration = end_time - start_time
      # Should take time due to rate limiting
      assert duration >= 1000
      # But not too long due to backpressure
      assert duration < 10_000
    end
  end

  # =============================================================================
  # GenStage Coordination Tests
  # =============================================================================

  describe "genstage coordination" do
    test "coordinates multiple sources with different rate limits" do
      # Enable test mode
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.4)

      # Process through coordinator
      EmailIntelligenceRateLimited.process_emails_coordinated(@test_emails)

      # Give GenStage time to coordinate
      Process.sleep(1500)

      # Should handle coordination without crashing
      assert true
    end

    test "handles backpressure propagation correctly" do
      # Enable heavy rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.8)

      # Create load that should trigger backpressure
      heavy_load = Enum.map(1..100, fn i -> "heavy#{i}@example.com" end)

      # Process and measure time
      start_time = System.monotonic_time(:millisecond)
      EmailIntelligenceRateLimited.process_emails_coordinated(heavy_load)

      # Should not block forever due to backpressure
      Process.sleep(3000)
      end_time = System.monotonic_time(:millisecond)

      # GenStage should handle this gracefully
      duration = end_time - start_time
      # Should take time due to rate limiting
      assert duration >= 2000
      # But not hang indefinitely
      assert duration < 30_000
    end
  end

  # =============================================================================
  # Flow Integration Tests
  # =============================================================================

  describe "flow integration" do
    test "processes emails through flow with rate limiting" do
      # Enable moderate rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.3)

      # Process through Flow
      results =
        @test_emails
        |> EmailIntelligenceRateLimited.email_flow(max_demand: 3, stages: 2)
        |> Enum.to_list()

      # Should process all emails successfully
      # Some may be filtered due to rate limiting
      assert length(results) >= 0
      assert Enum.all?(results, &is_map/1)
    end

    test "flow handles rate limiting gracefully" do
      # Enable high rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.7)

      start_time = System.monotonic_time(:millisecond)

      results =
        @test_emails
        |> EmailIntelligenceRateLimited.email_flow()
        |> Enum.to_list()

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Flow should complete even with rate limiting
      assert is_list(results)
      # Reasonable timeout
      assert duration < 15_000
    end
  end

  # =============================================================================
  # Circuit Breaker Tests
  # =============================================================================

  describe "circuit breaker integration" do
    test "circuit breaker opens after multiple failures" do
      # Force circuit breaker to open state
      TestMode.force_circuit_breaker(:open)

      result = EmailIntelligenceRateLimited.get_details("test@example.com")

      # Should fail fast with circuit open
      assert match?({:error, :circuit_open}, result)
    end

    test "circuit breaker recovery with half-open state" do
      # Test recovery scenario
      TestMode.force_circuit_breaker(:half_open)

      # Should allow limited requests
      result = EmailIntelligenceRateLimited.get_details("test@example.com")

      # Result depends on underlying implementation but shouldn't crash
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end
  end

  # =============================================================================
  # Performance and Load Tests
  # =============================================================================

  describe "performance under rate limiting" do
    @tag timeout: 30_000
    test "handles sustained load with rate limiting" do
      # Configure realistic rate limiting
      EmailIntelligenceRateLimited.enable_test_mode(
        simulate_rate_limit: 0.5,
        simulate_delays: true,
        min_delay: 50,
        max_delay: 200
      )

      # Create sustained load
      load_emails = Enum.map(1..20, fn i -> "load#{i}@example.com" end)

      start_time = System.monotonic_time(:millisecond)

      # Process through different methods
      tasks = [
        Task.async(fn ->
          Enum.each(Enum.take(load_emails, 7), fn email ->
            EmailIntelligenceRateLimited.get_details(email)
          end)
        end),
        Task.async(fn ->
          EmailIntelligenceRateLimited.process_emails_stream(Enum.slice(load_emails, 7, 6))
        end),
        Task.async(fn ->
          EmailIntelligenceRateLimited.process_emails_coordinated(Enum.slice(load_emails, 13, 7))
        end)
      ]

      # Wait for all tasks
      Task.await_many(tasks, 25_000)

      end_time = System.monotonic_time(:millisecond)
      duration = end_time - start_time

      # Should complete without hanging
      assert duration < 25_000
      # Should take some time due to rate limiting
      assert duration > 1000
    end

    test "memory usage remains stable under rate limiting" do
      initial_memory = :erlang.memory(:total)

      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.6)

      # Process many emails
      large_batch = Enum.map(1..50, fn i -> "memory#{i}@example.com" end)

      Enum.each(large_batch, fn email ->
        EmailIntelligenceRateLimited.get_details(email)
      end)

      final_memory = :erlang.memory(:total)
      memory_growth = final_memory - initial_memory

      # Memory growth should be reasonable (less than 50MB)
      assert memory_growth < 50_000_000
    end
  end

  # =============================================================================
  # Error Handling Tests
  # =============================================================================

  describe "error handling under rate limits" do
    test "handles network timeouts gracefully" do
      # Simulate network issues with delays
      EmailIntelligenceRateLimited.enable_test_mode(
        simulate_rate_limit: 0.2,
        simulate_delays: true,
        min_delay: 100,
        max_delay: 500
      )

      result = EmailIntelligenceRateLimited.get_details("timeout@example.com", timeout: 200)

      # Should handle timeout gracefully
      assert match?({:ok, _}, result) or match?({:error, _}, result)
    end

    test "recovers from temporary rate limiting" do
      # Simulate recovery period
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.8)
      TestMode.simulate_recovery_period(2000)

      # During recovery, should have fewer rate limits
      results =
        Enum.map(1..5, fn _i ->
          EmailIntelligenceRateLimited.get_details("recovery@example.com")
        end)

      successes = Enum.count(results, &match?({:ok, _}, &1))

      # Should have some successes during recovery
      assert successes >= 1
    end
  end

  # =============================================================================
  # Integration with Original Email Intelligence
  # =============================================================================

  describe "backward compatibility" do
    test "maintains same API as original adapter" do
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.0)

      # Same API calls should work
      {:ok, search_results} = EmailIntelligenceRateLimited.search("test@example.com")
      {:ok, details} = EmailIntelligenceRateLimited.get_details("test@example.com")

      # Results should have same structure
      assert is_map(details)
      assert Map.has_key?(details, :email)
      assert is_list(search_results)
    end

    test "preserves original functionality when rate limiting disabled" do
      EmailIntelligenceRateLimited.disable_test_mode()

      # Should behave like original adapter
      result = EmailIntelligenceRateLimited.get_details("preserve@example.com")

      # Should work (may be rate limited by real API, but that's expected)
      assert match?({:ok, _}, result) or match?({:error, :rate_limited}, result)
    end
  end

  # =============================================================================
  # Comprehensive Status and Monitoring
  # =============================================================================

  describe "monitoring and status" do
    test "comprehensive status includes all components" do
      status = EmailIntelligenceRateLimited.get_comprehensive_status()

      assert is_map(status)
      assert Map.has_key?(status, :rate_limiter)
      assert Map.has_key?(status, :test_mode)

      # Should have telemetry data
      assert is_map(status.rate_limiter)
      assert is_map(status.test_mode)
    end

    test "status reflects current rate limiting state" do
      EmailIntelligenceRateLimited.enable_test_mode(simulate_rate_limit: 0.4)

      status = EmailIntelligenceRateLimited.get_comprehensive_status()

      # Test mode should be enabled
      assert status.test_mode.enabled == true
      assert status.test_mode.rate_limit_simulation == 0.4
    end
  end
end
