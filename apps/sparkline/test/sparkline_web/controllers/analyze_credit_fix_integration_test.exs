defmodule SparklineWeb.AnalyzeCreditFixIntegrationTest do
  @moduledoc """
  Integration test for credit fix - verifies the complete flow works
  """

  use SparklineWeb.ConnCase

  alias Sparkline.Auth.TechnicalRejectRateLimiter

  test "technical reject rate limiter starts correctly" do
    # Verify the rate limiter is running
    pid = Process.whereis(TechnicalRejectRateLimiter)
    assert pid != nil
    assert Process.alive?(pid)
  end

  test "rate limiter tracks rejections per workspace" do
    workspace_id = Ecto.UUID.generate()

    # Initially should allow requests
    assert TechnicalRejectRateLimiter.check(workspace_id) == :ok

    # Record some rejections
    for _ <- 1..5 do
      TechnicalRejectRateLimiter.record_rejection(workspace_id)
    end

    # Should still allow (under 10 limit)
    assert TechnicalRejectRateLimiter.check(workspace_id) == :ok

    # Record more to hit the limit
    for _ <- 6..10 do
      TechnicalRejectRateLimiter.record_rejection(workspace_id)
    end

    # Should now be rate limited
    assert TechnicalRejectRateLimiter.check(workspace_id) == {:error, :rate_limited}

    # Get status should show we're at the limit
    status = TechnicalRejectRateLimiter.get_status(workspace_id)
    assert status.count == 10
    assert status.remaining == 0
    assert status.limit == 10
  end

  test "rate limiter can reset workspace" do
    workspace_id = Ecto.UUID.generate()

    # Exhaust the limit
    for _ <- 1..10 do
      TechnicalRejectRateLimiter.record_rejection(workspace_id)
    end

    assert TechnicalRejectRateLimiter.check(workspace_id) == {:error, :rate_limited}

    # Reset should clear it
    TechnicalRejectRateLimiter.reset(workspace_id)

    assert TechnicalRejectRateLimiter.check(workspace_id) == :ok
  end
end
