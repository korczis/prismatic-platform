defmodule PrismaticSupervisor.PlatformCoordinatorTest do
  @moduledoc """
  Tests for PlatformCoordinator functionality.

  Tests the orchestration of health checks across all tiers and
  the calculation of platform health scores.
  """

  use ExUnit.Case, async: false
  alias PrismaticSupervisor.PlatformCoordinator

  setup do
    # Start the coordinator for testing
    case GenServer.whereis(PlatformCoordinator) do
      nil ->
        {:ok, pid} = PlatformCoordinator.start_link()
        on_exit(fn -> if Process.alive?(pid), do: GenServer.stop(pid) end)

      _pid ->
        :ok
    end

    # Allow time for initialization
    Process.sleep(100)
    :ok
  end

  describe "platform_health_score/0" do
    test "returns comprehensive platform health score" do
      score = PlatformCoordinator.platform_health_score()

      assert is_map(score)
      assert Map.has_key?(score, :overall_score)
      assert Map.has_key?(score, :tier_scores)
      assert Map.has_key?(score, :tier_counts)
      assert Map.has_key?(score, :last_updated)

      # Overall score should be between 0 and 1
      assert is_float(score.overall_score)
      assert score.overall_score >= 0.0
      assert score.overall_score <= 1.0

      # Tier scores should be maps
      assert is_map(score.tier_scores)
      assert is_map(score.tier_counts)

      # Should have DateTime
      assert %DateTime{} = score.last_updated
    end

    test "calculates weighted tier scores correctly" do
      score = PlatformCoordinator.platform_health_score()

      # Tier scores should be floats between 0 and 1
      for {tier, tier_score} <- score.tier_scores do
        assert tier in [:tier1, :tier2, :tier3]
        assert is_float(tier_score)
        assert tier_score >= 0.0
        assert tier_score <= 1.0
      end

      # Tier counts should have healthy/total structure
      for {tier, counts} <- score.tier_counts do
        assert tier in [:tier1, :tier2, :tier3]
        assert Map.has_key?(counts, :healthy)
        assert Map.has_key?(counts, :total)
        assert is_integer(counts.healthy)
        assert is_integer(counts.total)
        assert counts.healthy <= counts.total
      end
    end
  end

  describe "tier_breakdown/0" do
    test "returns applications grouped by tier" do
      breakdown = PlatformCoordinator.tier_breakdown()

      assert is_map(breakdown)

      # Should have tier1 and tier2 at minimum
      assert Map.has_key?(breakdown, :tier1)
      assert Map.has_key?(breakdown, :tier2)

      # Tier 1 should include core apps
      tier1_apps = breakdown[:tier1]
      assert is_list(tier1_apps)
      assert :prismatic in tier1_apps
      assert :prismatic_core in tier1_apps
      assert :prismatic_web in tier1_apps

      # Tier 2 should include critical services
      tier2_apps = breakdown[:tier2]
      assert is_list(tier2_apps)
      assert :prismatic_osint_core in tier2_apps
      assert :prismatic_perimeter in tier2_apps
      assert :prismatic_agents in tier2_apps

      # All apps should be atoms
      for apps <- Map.values(breakdown) do
        assert is_list(apps)
        assert Enum.all?(apps, &is_atom/1)
      end
    end

    test "tier assignments are consistent" do
      breakdown = PlatformCoordinator.tier_breakdown()

      # No app should appear in multiple tiers
      all_apps =
        breakdown
        |> Map.values()
        |> List.flatten()

      unique_apps = Enum.uniq(all_apps)
      assert length(all_apps) == length(unique_apps)
    end
  end

  describe "refresh_health/0" do
    test "forces health data refresh" do
      # Get initial score
      initial_score = PlatformCoordinator.platform_health_score()

      # Small delay to ensure timestamp difference
      Process.sleep(10)

      # Refresh health
      assert :ok = PlatformCoordinator.refresh_health()

      # Get updated score
      updated_score = PlatformCoordinator.platform_health_score()

      # Timestamp should be updated (at least same or newer)
      assert DateTime.compare(updated_score.last_updated, initial_score.last_updated) != :lt
    end
  end

  describe "detailed_health/0" do
    test "returns detailed health information" do
      health_data = PlatformCoordinator.detailed_health()

      assert is_map(health_data)

      # Should contain health information for registered apps
      for {app, health} <- health_data do
        assert is_atom(app)
        assert is_map(health)
        assert Map.has_key?(health, :status)
        assert health.status in [:healthy, :unhealthy, :degraded, :unknown]
        assert Map.has_key?(health, :app)
        assert health.app == app
      end
    end
  end

  describe "register_tier/1" do
    test "registers specific tier health checks" do
      # Test tier1 registration
      assert :ok = PlatformCoordinator.register_tier(:tier1)

      # Test tier2 registration
      assert :ok = PlatformCoordinator.register_tier(:tier2)

      # Test unimplemented tier3
      assert {:error, :not_implemented} = PlatformCoordinator.register_tier(:tier3)
    end
  end

  describe "health score calculation" do
    test "weighted average calculation" do
      score = PlatformCoordinator.platform_health_score()

      # The overall score should be a weighted average:
      # Tier 1 (50%), Tier 2 (35%), Tier 3 (15%)
      tier1_score = Map.get(score.tier_scores, :tier1, 0.0)
      tier2_score = Map.get(score.tier_scores, :tier2, 0.0)
      tier3_score = Map.get(score.tier_scores, :tier3, 1.0)

      expected_score = 0.5 * tier1_score + 0.35 * tier2_score + 0.15 * tier3_score
      expected_rounded = Float.round(expected_score, 3)

      assert score.overall_score == expected_rounded
    end

    test "handles empty tiers gracefully" do
      score = PlatformCoordinator.platform_health_score()

      # Should not crash even if some tiers are empty
      assert is_float(score.overall_score)
      assert score.overall_score >= 0.0
      assert score.overall_score <= 1.0
    end
  end

  describe "tier1 health checks" do
    test "tier1 apps have proper health checks" do
      # Register tier1 health checks
      assert :ok = PlatformCoordinator.register_tier(:tier1)

      # Get health data
      health_data = PlatformCoordinator.detailed_health()

      # Check that core tier1 apps are monitored
      tier1_apps = [:prismatic, :prismatic_core, :prismatic_web, :prismatic_api]

      for app <- tier1_apps do
        case Map.get(health_data, app) do
          nil ->
            # App might not be started, which is OK in test environment
            :ok

          health ->
            assert health.status in [:healthy, :unhealthy, :degraded, :unknown]
            assert health.app == app
        end
      end
    end
  end

  describe "initialization" do
    test "coordinator initializes health checks automatically" do
      # The coordinator should auto-initialize health checks
      score = PlatformCoordinator.platform_health_score()

      # Should have some tier data
      assert is_map(score.tier_scores)
      assert is_map(score.tier_counts)

      # Overall score should be calculable
      assert is_float(score.overall_score)
    end
  end

  describe "periodic health monitoring" do
    test "health data gets updated over time" do
      # Get initial score
      initial_score = PlatformCoordinator.platform_health_score()

      # Wait for periodic refresh (mocked by manual refresh)
      Process.sleep(50)
      PlatformCoordinator.refresh_health()

      # Get updated score
      updated_score = PlatformCoordinator.platform_health_score()

      # Should have fresh timestamp
      assert DateTime.diff(updated_score.last_updated, initial_score.last_updated) >= 0
    end
  end

  describe "error handling" do
    test "handles health monitor errors gracefully" do
      # This tests robustness when health checks fail
      score = PlatformCoordinator.platform_health_score()

      # Should never crash, even with failed health checks
      assert is_map(score)
      assert is_float(score.overall_score)
    end

    test "missing apps don't break tier calculations" do
      breakdown = PlatformCoordinator.tier_breakdown()
      score = PlatformCoordinator.platform_health_score()

      # Should handle cases where apps in tier breakdown aren't running
      assert is_map(breakdown)
      assert is_float(score.overall_score)
    end
  end
end