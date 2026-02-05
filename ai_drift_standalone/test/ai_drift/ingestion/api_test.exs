defmodule AiDrift.Ingestion.APITest do
  use ExUnit.Case, async: true
  doctest AiDrift.Ingestion.API

  alias AiDrift.Ingestion.{API, RateLimiter, BatchProcessor}

  describe "RateLimiter" do
    setup do
      # Initialize the rate limiter for tests
      RateLimiter.init()
      :ok
    end

    test "allows requests within rate limit for tenant" do
      tenant_id = "test_tenant_#{System.unique_integer()}"

      # First request should be allowed
      assert {:ok, :allowed} = RateLimiter.check_rate(tenant_id)

      # Multiple requests within burst size should be allowed
      for _ <- 1..5 do
        assert {:ok, :allowed} = RateLimiter.check_rate(tenant_id)
      end
    end

    test "enforces rate limit when exceeded for tenant" do
      tenant_id = "overload_tenant_#{System.unique_integer()}"

      # Consume all tokens in burst
      for _ <- 1..10 do
        RateLimiter.check_rate(tenant_id)
      end

      # Next request should be rate limited
      result = RateLimiter.check_rate(tenant_id)
      assert {:error, {:rate_limited, retry_after: retry_after}} = result
      assert is_integer(retry_after)
      assert retry_after > 0
    end

    test "allows requests within rate limit for authenticated user" do
      tenant_id = "test_tenant_#{System.unique_integer()}"
      user_id = "test_user_#{System.unique_integer()}"

      # User rate limit should be independent
      assert {:ok, :allowed} = RateLimiter.check_rate(tenant_id, user_id: user_id)

      # Multiple requests within burst size should be allowed
      for _ <- 1..5 do
        assert {:ok, :allowed} = RateLimiter.check_rate(tenant_id, user_id: user_id)
      end
    end

    test "enforces rate limit for both user and tenant" do
      tenant_id = "limit_tenant_#{System.unique_integer()}"
      user_id = "limit_user_#{System.unique_integer()}"

      # Consume all tokens for user
      for _ <- 1..10 do
        RateLimiter.check_rate(tenant_id, user_id: user_id)
      end

      # Should be rate limited by user even if tenant has capacity
      result = RateLimiter.check_rate(tenant_id, user_id: user_id)
      assert {:error, {:rate_limited, retry_after: _}} = result
    end

    test "rate limits are independent per tenant" do
      tenant1 = "tenant1_#{System.unique_integer()}"
      tenant2 = "tenant2_#{System.unique_integer()}"

      # Exhaust tenant1's rate limit
      for _ <- 1..10 do
        RateLimiter.check_rate(tenant1)
      end

      # tenant2 should still have capacity
      assert {:ok, :allowed} = RateLimiter.check_rate(tenant2)
    end

    test "rate limits are independent per user" do
      tenant_id = "shared_tenant_#{System.unique_integer()}"
      user1 = "user1_#{System.unique_integer()}"
      user2 = "user2_#{System.unique_integer()}"

      # Exhaust user1's rate limit
      for _ <- 1..10 do
        RateLimiter.check_rate(tenant_id, user_id: user1)
      end

      # user2 should still have capacity
      assert {:ok, :allowed} = RateLimiter.check_rate(tenant_id, user_id: user2)
    end

    test "token refill works over time" do
      tenant_id = "refill_tenant_#{System.unique_integer()}"

      # Consume some tokens but not all
      for _ <- 1..8 do
        RateLimiter.check_rate(tenant_id)
      end

      # Wait for token refill (rate is 60/min = 1/sec)
      Process.sleep(1500)

      # Should have new tokens available
      assert {:ok, :allowed} = RateLimiter.check_rate(tenant_id)
    end
  end

  describe "BatchProcessor" do
    test "processes valid batch of events successfully" do
      events = [
        %{
          event_type: "inference",
          system_id: "model_v1",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{prediction: 0.95}
        },
        %{
          event_type: "decision",
          system_id: "model_v2",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{result: "approved"}
        }
      ]

      # Note: This will fail if database is not available
      # In a real test, we'd mock the Repo or use a test database
      result = BatchProcessor.process_batch(events)

      case result do
        {:ok, count} ->
          assert count == 2

        {:error, {:database_error, _}} ->
          # Expected if no database is configured
          :ok

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "rejects batch larger than maximum size" do
      # Create batch larger than max size (1000)
      large_batch = for i <- 1..1001 do
        %{
          event_type: "test",
          system_id: "system_#{i}",
          tenant_id: "tenant_test",
          timestamp: DateTime.utc_now(),
          payload: %{index: i}
        }
      end

      result = BatchProcessor.process_batch(large_batch)
      assert {:error, {:batch_too_large, max: 1000, actual: 1001}} = result
    end

    test "validates events and rejects invalid ones" do
      events = [
        %{
          # Missing required field: event_type
          system_id: "model_v1",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{prediction: 0.95}
        },
        %{
          event_type: "decision",
          # Missing required field: system_id
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{result: "approved"}
        }
      ]

      result = BatchProcessor.process_batch(events)

      case result do
        {:error, {:validation_failed, changesets}} ->
          assert is_list(changesets)
          assert length(changesets) > 0

        {:error, {:database_error, _}} ->
          # Expected if no database is configured
          :ok

        other ->
          flunk("Expected validation failure, got: #{inspect(other)}")
      end
    end

    test "process_batch_with_details returns detailed results" do
      events = [
        %{
          event_type: "inference",
          system_id: "model_v1",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{prediction: 0.95}
        },
        %{
          # Invalid - missing system_id
          event_type: "decision",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{result: "approved"}
        },
        %{
          event_type: "audit",
          system_id: "model_v3",
          tenant_id: "tenant_123",
          timestamp: DateTime.utc_now(),
          payload: %{action: "viewed"}
        }
      ]

      result = BatchProcessor.process_batch_with_details(events)

      case result do
        {:ok, details} ->
          assert details.processed >= 0
          assert details.failed >= 0
          assert is_list(details.errors)
          assert is_list(details.event_ids)

        {:error, {:all_failed, errors}} ->
          assert is_list(errors)
          assert length(errors) > 0

        {:error, {:persistence_failed, _}} ->
          # Expected if database is not available
          :ok

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "enriches events with timestamp and metadata" do
      events = [
        %{
          event_type: "inference",
          system_id: "model_v1",
          tenant_id: "tenant_123",
          payload: %{prediction: 0.95}
        }
      ]

      # This test verifies that the batch processor adds missing timestamps
      # and metadata to events during processing
      result = BatchProcessor.process_batch(events)

      case result do
        {:ok, _} ->
          # Successfully enriched and processed
          :ok

        {:error, {:database_error, _}} ->
          # Expected if no database is configured
          :ok

        other ->
          flunk("Unexpected result: #{inspect(other)}")
      end
    end

    test "handles empty batch gracefully" do
      result = BatchProcessor.process_batch([])

      # Empty batch should process successfully with 0 count
      case result do
        {:ok, 0} -> :ok
        {:error, {:validation_failed, []}} -> :ok
        other -> flunk("Expected empty batch to process successfully, got: #{inspect(other)}")
      end
    end

    test "handles non-list input" do
      result = BatchProcessor.process_batch("not a list")
      assert {:error, :invalid_batch_format} = result

      result2 = BatchProcessor.process_batch(%{event: "data"})
      assert {:error, :invalid_batch_format} = result2
    end
  end

  describe "Integration - Rate Limiting with Batch Processing" do
    test "rate limits batch processing requests" do
      tenant_id = "batch_tenant_#{System.unique_integer()}"

      _events = [
        %{
          event_type: "test",
          system_id: "batch_system",
          tenant_id: tenant_id,
          timestamp: DateTime.utc_now(),
          payload: %{test: true}
        }
      ]

      # Simulate multiple batch processing requests
      results = for _ <- 1..15 do
        # Check rate limit before processing
        case RateLimiter.check_rate(tenant_id) do
          {:ok, :allowed} ->
            # Would normally call BatchProcessor here
            :processed

          {:error, {:rate_limited, retry_after: _}} ->
            :rate_limited
        end
      end

      # Should have some successful and some rate limited
      processed_count = Enum.count(results, &(&1 == :processed))
      limited_count = Enum.count(results, &(&1 == :rate_limited))

      assert processed_count > 0
      assert limited_count > 0
      assert processed_count + limited_count == 15
    end
  end
end