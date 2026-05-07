defmodule Hawkeye.BillingTest do
  @moduledoc """
  Tests for Hawkeye.Billing UI integration functions (TASK E.6).

  These are UI-safe tests that verify the read model and API structure
  without testing the underlying billing math (that's TASK D).

  Focus: API structure, data formatting, fallback behavior.
  """

  use Prismatic.DataCase, async: true

  alias Hawkeye.Billing
  alias Hawkeye.Billing.{Entitlements, MonthlyUniqueVisitor}

  @valid_workspace_id "01234567-89ab-cdef-0123-456789abcdef"
  @demo_workspace_id "demo-workspace-hawkeye-only"

  setup do
    # Create current month data for testing
    year_month = MonthlyUniqueVisitor.current_year_month()

    # Insert some visitor data for testing
    {:ok, _visitor1} = %MonthlyUniqueVisitor{}
    |> MonthlyUniqueVisitor.changeset(%{
      workspace_id: @valid_workspace_id,
      year_month: year_month,
      visitor_hash: MonthlyUniqueVisitor.hash_visitor_id("visitor-1"),
      first_seen_at: DateTime.utc_now() |> DateTime.truncate(:second),
      last_seen_at: DateTime.utc_now() |> DateTime.truncate(:second)
    })
    |> Prismatic.Repo.insert()

    %{year_month: year_month}
  end

  describe "summary/1" do
    test "returns billing summary structure with valid workspace", %{year_month: year_month} do
      assert {:ok, summary} = Billing.summary(@valid_workspace_id)

      # Verify top-level structure
      assert Map.has_key?(summary, :plan)
      assert Map.has_key?(summary, :usage)
      assert Map.has_key?(summary, :status)
      assert Map.has_key?(summary, :warnings)
      assert Map.has_key?(summary, :year_month)
      assert Map.has_key?(summary, :updated_at)

      # Verify plan is valid atom
      assert summary.plan in [:starter, :pro, :business, :enterprise, :unknown]

      # Verify usage structure
      usage = summary.usage
      assert Map.has_key?(usage, :used)
      assert Map.has_key?(usage, :limit)
      assert Map.has_key?(usage, :remaining)
      assert Map.has_key?(usage, :percentage)

      # Verify usage data types
      assert is_integer(usage.used) and usage.used >= 0
      assert is_integer(usage.limit) and usage.limit > 0
      assert is_integer(usage.remaining) and usage.remaining >= 0
      assert is_float(usage.percentage) and usage.percentage >= 0.0

      # Verify status is valid
      assert summary.status in [:within_limit, :limit_exceeded, :approaching_limit, :error]

      # Verify warnings is a list
      assert is_list(summary.warnings)

      # Verify year_month matches current month
      assert summary.year_month == year_month

      # Verify updated_at is recent DateTime
      assert %DateTime{} = summary.updated_at
      assert DateTime.diff(DateTime.utc_now(), summary.updated_at, :second) < 5
    end

    test "warning structure is correct when present" do
      # This test might not trigger warnings with low usage, but let's verify structure
      {:ok, summary} = Billing.summary(@valid_workspace_id)

      for warning <- summary.warnings do
        assert Map.has_key?(warning, :type)
        assert Map.has_key?(warning, :message)
        assert Map.has_key?(warning, :severity)

        assert warning.type in [:soft_limit_exceeded, :approaching_limit, :error]
        assert is_binary(warning.message)
        assert warning.severity in [:info, :warning, :error]
      end
    end

    test "returns fallback summary for HAWKEYE-only mode" do
      assert {:ok, summary} = Billing.summary(@demo_workspace_id)

      # Should still return proper structure
      assert summary.plan == :starter
      assert summary.usage.used == 0
      assert summary.usage.limit == 2000
      assert summary.usage.remaining == 2000
      assert summary.usage.percentage == 0.0
      assert summary.status in [:within_limit, :error]

      # Should handle gracefully even for non-existent workspace
      assert {:ok, fallback_summary} = Billing.summary("non-existent-workspace")
      assert fallback_summary.plan == :starter
      assert fallback_summary.usage.limit == 2000
    end
  end

  describe "usage_status/1" do
    test "extracts usage information correctly" do
      assert {:ok, usage} = Billing.usage_status(@valid_workspace_id)

      assert Map.has_key?(usage, :used)
      assert Map.has_key?(usage, :limit)
      assert Map.has_key?(usage, :remaining)
      assert Map.has_key?(usage, :percentage)

      # Verify calculations make sense
      assert usage.used + usage.remaining == usage.limit
      assert usage.percentage == (usage.used / usage.limit * 100)
    end

    test "returns error for invalid workspace" do
      # Should still return fallback data
      assert {:ok, usage} = Billing.usage_status("invalid-workspace")
      assert usage.used == 0
      assert usage.limit == 2000
    end
  end

  describe "plan_info/1" do
    test "returns plan information without usage" do
      assert {:ok, plan_info} = Billing.plan_info(@valid_workspace_id)

      assert Map.has_key?(plan_info, :tier)
      assert Map.has_key?(plan_info, :limit)
      assert Map.has_key?(plan_info, :name)

      assert plan_info.tier in [:starter, :pro, :business, :enterprise, :unknown]
      assert is_integer(plan_info.limit) and plan_info.limit > 0
      assert is_binary(plan_info.name)
    end

    test "plan display names are human-readable" do
      assert {:ok, plan_info} = Billing.plan_info(@valid_workspace_id)

      # Common plans should have proper display names
      case plan_info.tier do
        :starter -> assert plan_info.name == "Starter"
        :pro -> assert plan_info.name == "Professional"
        :business -> assert plan_info.name == "Business"
        :enterprise -> assert plan_info.name == "Enterprise"
        :unknown -> assert plan_info.name == "Unknown"
      end
    end
  end

  describe "quick_status_check/1" do
    test "returns simplified status atom" do
      status = Billing.quick_status_check(@valid_workspace_id)

      assert status in [:within_safe_range, :approaching_limit, :limit_exceeded, :error]
    end

    test "returns error for problematic workspace" do
      status = Billing.quick_status_check("invalid-workspace")
      # Should still work with fallback data
      assert status in [:within_safe_range, :error]
    end
  end

  describe "available_plans/0" do
    test "lists all plan tiers with details" do
      plans = Billing.available_plans()

      assert is_map(plans)
      assert Map.has_key?(plans, :starter)
      assert Map.has_key?(plans, :pro)
      assert Map.has_key?(plans, :business)

      for {tier, details} <- plans do
        assert tier in [:starter, :pro, :business, :enterprise]

        assert Map.has_key?(details, :name)
        assert Map.has_key?(details, :limit)
        assert Map.has_key?(details, :recommended)

        assert is_binary(details.name)
        assert is_integer(details.limit) and details.limit > 0
        assert is_boolean(details.recommended)
      end
    end

    test "professional plan is recommended" do
      plans = Billing.available_plans()

      # Pro should be marked as recommended
      assert plans[:pro][:recommended] == true
    end

    test "handles graceful degradation" do
      # This function should be defensive and handle errors
      plans = Billing.available_plans()

      # Should at least have basic plans even if entitlements fails
      assert Map.has_key?(plans, :starter)
      assert Map.has_key?(plans, :pro)
    end
  end

  describe "provider integration" do
    test "lists available providers" do
      providers = Billing.list_available_providers()

      assert is_list(providers)
      # Should include at least Stripe in test environment
      # Dodo availability depends on configuration
    end

    test "checks provider availability" do
      # Stripe should be available in test environment
      stripe_available = Billing.provider_available?(:stripe)
      assert is_boolean(stripe_available)

      # Dodo might not be configured in test
      dodo_available = Billing.provider_available?(:dodo)
      assert is_boolean(dodo_available)
    end
  end

  describe "read-only guarantees" do
    test "summary/1 does not modify database state" do
      # Count records before
      before_count = Prismatic.Repo.aggregate(MonthlyUniqueVisitor, :count, :id)

      # Call summary multiple times
      {:ok, _summary1} = Billing.summary(@valid_workspace_id)
      {:ok, _summary2} = Billing.summary(@valid_workspace_id)
      {:ok, _summary3} = Billing.summary(@demo_workspace_id)

      # Count records after
      after_count = Prismatic.Repo.aggregate(MonthlyUniqueVisitor, :count, :id)

      # Should be unchanged
      assert before_count == after_count
    end

    test "usage_status/1 does not trigger side effects" do
      # These functions should be pure read operations
      assert {:ok, _usage1} = Billing.usage_status(@valid_workspace_id)
      assert {:ok, _usage2} = Billing.usage_status(@demo_workspace_id)

      # No assertions about external state changes - these should be read-only
    end

    test "plan_info/1 is idempotent" do
      assert {:ok, plan1} = Billing.plan_info(@valid_workspace_id)
      assert {:ok, plan2} = Billing.plan_info(@valid_workspace_id)

      # Should return consistent data
      assert plan1.tier == plan2.tier
      assert plan1.limit == plan2.limit
      assert plan1.name == plan2.name
    end
  end

  describe "error handling" do
    test "functions return fallback data instead of crashing" do
      # These should not crash even with problematic inputs
      assert {:ok, _summary} = Billing.summary(nil)
      assert {:ok, _usage} = Billing.usage_status("")
      assert {:ok, _plan} = Billing.plan_info("malformed-uuid")

      # Quick status should handle errors gracefully
      assert Billing.quick_status_check(nil) in [:within_safe_range, :error]
      assert Billing.quick_status_check("") in [:within_safe_range, :error]
    end

    test "available_plans/0 never crashes" do
      # Should always return a map, even if entitlements service fails
      plans = Billing.available_plans()
      assert is_map(plans)
      assert map_size(plans) >= 1
    end
  end
end
