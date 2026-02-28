defmodule Sparkline.Auth.TechnicalRejectRateLimiterTest do
  @moduledoc """
  Comprehensive tests for TechnicalRejectRateLimiter GenServer.

  Tests cover:
  1. Rate limiting behavior
  2. Window-based expiration
  3. Per-workspace isolation
  4. Status reporting
  5. Reset functionality
  6. Edge cases
  """

  use ExUnit.Case, async: false

  alias Sparkline.Auth.TechnicalRejectRateLimiter

  setup do
    # Generate unique workspace ID for each test
    workspace_id = Ecto.UUID.generate()

    # Clean up any existing state
    TechnicalRejectRateLimiter.reset(workspace_id)
    Process.sleep(10)

    {:ok, workspace_id: workspace_id}
  end

  describe "check/1" do
    test "returns :ok for new workspace with no rejections", %{workspace_id: workspace_id} do
      assert TechnicalRejectRateLimiter.check(workspace_id) == :ok
    end

    test "returns :ok when under limit", %{workspace_id: workspace_id} do
      # Record 5 rejections (under limit of 10)
      for _ <- 1..5 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      assert TechnicalRejectRateLimiter.check(workspace_id) == :ok
    end

    test "returns :ok at limit minus one", %{workspace_id: workspace_id} do
      # Record 9 rejections (at limit - 1)
      for _ <- 1..9 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      assert TechnicalRejectRateLimiter.check(workspace_id) == :ok
    end

    test "returns {:error, :rate_limited} at exact limit", %{workspace_id: workspace_id} do
      # Record exactly 10 rejections
      for _ <- 1..10 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      assert TechnicalRejectRateLimiter.check(workspace_id) == {:error, :rate_limited}
    end

    test "returns {:error, :rate_limited} over limit", %{workspace_id: workspace_id} do
      # Record 15 rejections (over limit)
      for _ <- 1..15 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      assert TechnicalRejectRateLimiter.check(workspace_id) == {:error, :rate_limited}
    end
  end

  describe "record_rejection/1" do
    test "increments rejection count", %{workspace_id: workspace_id} do
      # Check initial count
      status = TechnicalRejectRateLimiter.get_status(workspace_id)
      assert status.count == 0

      # Record one rejection
      TechnicalRejectRateLimiter.record_rejection(workspace_id)
      Process.sleep(10)

      # Check count increased
      status = TechnicalRejectRateLimiter.get_status(workspace_id)
      assert status.count == 1
    end

    test "records multiple rejections correctly", %{workspace_id: workspace_id} do
      # Record 7 rejections
      for _ <- 1..7 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      status = TechnicalRejectRateLimiter.get_status(workspace_id)
      assert status.count == 7
    end
  end

  describe "get_status/1" do
    test "returns correct status for new workspace", %{workspace_id: workspace_id} do
      status = TechnicalRejectRateLimiter.get_status(workspace_id)

      assert status.count == 0
      assert status.limit == 10
      assert status.remaining == 10
      assert status.window_seconds == 300
      assert is_integer(status.resets_at)
    end

    test "returns correct remaining count after rejections", %{workspace_id: workspace_id} do
      # Record 3 rejections
      for _ <- 1..3 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      status = TechnicalRejectRateLimiter.get_status(workspace_id)

      assert status.count == 3
      assert status.remaining == 7
    end

    test "remaining never goes negative", %{workspace_id: workspace_id} do
      # Record 15 rejections (over limit)
      for _ <- 1..15 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      status = TechnicalRejectRateLimiter.get_status(workspace_id)

      assert status.remaining == 0
    end
  end

  describe "reset/1" do
    test "clears rejection count", %{workspace_id: workspace_id} do
      # Record 10 rejections (at limit)
      for _ <- 1..10 do
        TechnicalRejectRateLimiter.record_rejection(workspace_id)
      end

      Process.sleep(10)

      # Verify rate limited
      assert TechnicalRejectRateLimiter.check(workspace_id) == {:error, :rate_limited}

      # Reset
      TechnicalRejectRateLimiter.reset(workspace_id)
      Process.sleep(10)

      # Verify no longer rate limited
      assert TechnicalRejectRateLimiter.check(workspace_id) == :ok

      # Verify count reset
      status = TechnicalRejectRateLimiter.get_status(workspace_id)
      assert status.count == 0
    end
  end

  describe "get_retry_after/0" do
    test "returns 300 seconds (5 minutes)" do
      assert TechnicalRejectRateLimiter.get_retry_after() == 300
    end
  end

  describe "per-workspace isolation" do
    test "workspaces have independent limits" do
      workspace_1 = Ecto.UUID.generate()
      workspace_2 = Ecto.UUID.generate()

      # Clean up
      TechnicalRejectRateLimiter.reset(workspace_1)
      TechnicalRejectRateLimiter.reset(workspace_2)
      Process.sleep(10)

      # Rate limit workspace 1
      for _ <- 1..10 do
        TechnicalRejectRateLimiter.record_rejection(workspace_1)
      end

      Process.sleep(10)

      # Verify workspace 1 is limited
      assert TechnicalRejectRateLimiter.check(workspace_1) == {:error, :rate_limited}

      # Verify workspace 2 is NOT limited
      assert TechnicalRejectRateLimiter.check(workspace_2) == :ok
    end

    test "rejections don't affect other workspaces" do
      workspace_1 = Ecto.UUID.generate()
      workspace_2 = Ecto.UUID.generate()

      # Clean up
      TechnicalRejectRateLimiter.reset(workspace_1)
      TechnicalRejectRateLimiter.reset(workspace_2)
      Process.sleep(10)

      # Record rejections for workspace 1
      for _ <- 1..5 do
        TechnicalRejectRateLimiter.record_rejection(workspace_1)
      end

      Process.sleep(10)

      # Verify counts are independent
      status_1 = TechnicalRejectRateLimiter.get_status(workspace_1)
      status_2 = TechnicalRejectRateLimiter.get_status(workspace_2)

      assert status_1.count == 5
      assert status_2.count == 0
    end

    test "reset only affects specified workspace" do
      workspace_1 = Ecto.UUID.generate()
      workspace_2 = Ecto.UUID.generate()

      # Clean up
      TechnicalRejectRateLimiter.reset(workspace_1)
      TechnicalRejectRateLimiter.reset(workspace_2)
      Process.sleep(10)

      # Record rejections for both
      for _ <- 1..5 do
        TechnicalRejectRateLimiter.record_rejection(workspace_1)
        TechnicalRejectRateLimiter.record_rejection(workspace_2)
      end

      Process.sleep(10)

      # Reset only workspace 1
      TechnicalRejectRateLimiter.reset(workspace_1)
      Process.sleep(10)

      # Verify workspace 1 is reset
      status_1 = TechnicalRejectRateLimiter.get_status(workspace_1)
      assert status_1.count == 0

      # Verify workspace 2 is NOT reset
      status_2 = TechnicalRejectRateLimiter.get_status(workspace_2)
      assert status_2.count == 5
    end
  end

  describe "edge cases" do
    test "handles rapid concurrent rejections", %{workspace_id: workspace_id} do
      # Simulate rapid concurrent requests
      tasks =
        for _ <- 1..10 do
          Task.async(fn ->
            TechnicalRejectRateLimiter.record_rejection(workspace_id)
          end)
        end

      # Wait for all to complete
      Enum.each(tasks, &Task.await/1)
      Process.sleep(50)

      # Should be at limit
      assert TechnicalRejectRateLimiter.check(workspace_id) == {:error, :rate_limited}
    end

    test "handles check on non-existent workspace" do
      non_existent = Ecto.UUID.generate()
      assert TechnicalRejectRateLimiter.check(non_existent) == :ok
    end

    test "handles get_status on non-existent workspace" do
      non_existent = Ecto.UUID.generate()
      status = TechnicalRejectRateLimiter.get_status(non_existent)

      assert status.count == 0
      assert status.remaining == 10
    end

    test "handles reset on non-existent workspace without error" do
      non_existent = Ecto.UUID.generate()
      # Should not raise
      TechnicalRejectRateLimiter.reset(non_existent)
    end
  end
end
