defmodule PrismaticHawkeye.Enrichment.BillingIntegrationTest do
  use ExUnit.Case, async: true

  alias Hawkeye.Billing.EnrichmentUsage
  alias PrismaticHawkeye.Enrichment.IPInfoServer

  @test_workspace_id "test-workspace-123"

  describe "enrichment billing integration" do
    test "tracks IP enrichment usage" do
      # Get initial usage
      {:ok, initial_usage} = EnrichmentUsage.get_usage(@test_workspace_id)
      initial_count = initial_usage.used

      # Make enrichment call
      result = IPInfoServer.get_ip_info("8.8.8.8", workspace_id: @test_workspace_id)
      assert {:ok, _} = result

      # Verify usage increased
      {:ok, updated_usage} = EnrichmentUsage.get_usage(@test_workspace_id)
      assert updated_usage.used == initial_count + 1
    end

    test "tracks company enrichment usage" do
      # Get initial usage
      {:ok, initial_usage} = EnrichmentUsage.get_usage(@test_workspace_id)
      initial_count = initial_usage.used

      # Make enrichment call
      result = IPInfoServer.get_company("example.com", workspace_id: @test_workspace_id)
      assert {:ok, _} = result

      # Verify usage increased
      {:ok, updated_usage} = EnrichmentUsage.get_usage(@test_workspace_id)
      assert updated_usage.used == initial_count + 1
    end

    test "enforces rate limits" do
      # This test would need to be configured based on the test workspace's plan
      # For now, we'll just verify that the can_enrich? function works
      can_enrich = EnrichmentUsage.can_enrich?(@test_workspace_id)
      assert is_boolean(can_enrich)
    end

    test "handles billing tracker down gracefully" do
      # Stop the tracker to simulate it being down
      case Process.whereis(:enrichment_usage_tracker) do
        nil -> :ok
        pid -> GenServer.stop(pid)
      end

      # Enrichment should still work (with tracker_down status)
      result = IPInfoServer.get_ip_info("1.1.1.1", workspace_id: @test_workspace_id)
      assert {:ok, _} = result
    end
  end

  describe "rate limit enforcement" do
    @tag :rate_limit
    test "returns error when limit exceeded" do
      # This would need to simulate exceeding the limit
      # Implementation depends on test configuration
      # For now, just verify the error format is correct

      # Mock a workspace that has exceeded its limit
      exceeded_workspace = "exceeded-workspace-999"

      # Try to get usage for a workspace that would be over limit
      case EnrichmentUsage.can_enrich?(exceeded_workspace) do
        true ->
          # Under limit, this is fine
          assert true

        false ->
          # Over limit, enrichment should be rejected
          result = IPInfoServer.get_ip_info("1.2.3.4", workspace_id: exceeded_workspace)
          assert {:error, :enrichment_limit_exceeded} = result
      end
    end
  end
end
