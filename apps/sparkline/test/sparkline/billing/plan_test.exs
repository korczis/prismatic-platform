defmodule Sparkline.Billing.PlanTest do
  use ExUnit.Case, async: true

  alias Sparkline.Billing.Plan

  describe "Plan struct" do
    test "creates a new plan with default values" do
      plan = Plan.new()

      assert plan.id == nil
      assert plan.name == nil
      assert plan.tier == :free
      assert plan.analysis_quota == 10
      assert plan.period == :monthly
      assert plan.price_cents == 0
      assert plan.currency == "USD"
      assert plan.features == %{}
      assert plan.status == :active
    end

    test "creates a new plan with provided attributes" do
      attrs = %{
        id: "plan_pro",
        name: "Professional",
        tier: :professional,
        analysis_quota: 500,
        price_cents: 4999
      }

      plan = Plan.new(attrs)

      assert plan.id == "plan_pro"
      assert plan.name == "Professional"
      assert plan.tier == :professional
      assert plan.analysis_quota == 500
      assert plan.price_cents == 4999
    end

    test "default_plans/0 returns all standard plans" do
      plans = Plan.default_plans()

      assert length(plans) == 4

      # Verify tiers
      tiers = Enum.map(plans, & &1.tier)
      assert :free in tiers
      assert :starter in tiers
      assert :professional in tiers
      assert :enterprise in tiers

      # Verify quotas follow 10/50 model
      free_plan = Enum.find(plans, &(&1.tier == :free))
      assert free_plan.analysis_quota == 10

      starter_plan = Enum.find(plans, &(&1.tier == :starter))
      assert starter_plan.analysis_quota == 50

      professional_plan = Enum.find(plans, &(&1.tier == :professional))
      assert professional_plan.analysis_quota == 500

      enterprise_plan = Enum.find(plans, &(&1.tier == :enterprise))
      assert enterprise_plan.analysis_quota == :unlimited
    end

    test "free?/1 identifies free plans" do
      free_plan = %Plan{tier: :free}
      assert Plan.free?(free_plan) == true

      paid_plan = %Plan{tier: :starter}
      assert Plan.free?(paid_plan) == false
    end

    test "unlimited?/1 identifies unlimited quota plans" do
      unlimited_plan = %Plan{analysis_quota: :unlimited}
      assert Plan.unlimited?(unlimited_plan) == true

      limited_plan = %Plan{analysis_quota: 100}
      assert Plan.unlimited?(limited_plan) == false
    end

    test "yearly_price/1 calculates annual pricing" do
      monthly_plan = %Plan{price_cents: 999, period: :monthly}
      assert Plan.yearly_price(monthly_plan) == 11_988

      yearly_plan = %Plan{price_cents: 9999, period: :yearly}
      assert Plan.yearly_price(yearly_plan) == 9999
    end

    test "has_feature?/2 checks feature availability" do
      plan = %Plan{
        features: %{
          "api_access" => true,
          "export" => false,
          "priority_support" => true
        }
      }

      assert Plan.has_feature?(plan, "api_access") == true
      assert Plan.has_feature?(plan, "export") == false
      assert Plan.has_feature?(plan, "priority_support") == true
      assert Plan.has_feature?(plan, "unknown_feature") == false
    end

    test "plan struct has no dependencies on other domains" do
      # Verify the struct can be created without any external dependencies
      plan = %Plan{
        id: "test_plan",
        name: "Test Plan",
        tier: :professional,
        analysis_quota: 1000,
        period: :monthly,
        price_cents: 9999,
        currency: "EUR",
        features: %{"advanced" => true},
        status: :active
      }

      assert is_struct(plan)
      assert plan.__struct__ == Plan
    end
  end

  describe "10/50 analysis tier model" do
    test "default plans follow 10/50 analysis progression" do
      plans = Plan.default_plans()

      free_quota = Enum.find(plans, &(&1.tier == :free)).analysis_quota
      starter_quota = Enum.find(plans, &(&1.tier == :starter)).analysis_quota

      # Core 10/50 model
      assert free_quota == 10
      assert starter_quota == 50
      assert starter_quota == free_quota * 5
    end

    test "pricing scales with analysis quotas" do
      plans = Plan.default_plans()

      free_price = Enum.find(plans, &(&1.tier == :free)).price_cents
      starter_price = Enum.find(plans, &(&1.tier == :starter)).price_cents
      pro_price = Enum.find(plans, &(&1.tier == :professional)).price_cents

      assert free_price == 0
      # $9.99
      assert starter_price == 999
      # $49.99
      assert pro_price == 4999
      assert pro_price > starter_price
    end
  end

  describe "feature tiers" do
    test "features increase with plan tier" do
      plans = Plan.default_plans()

      free_features = Enum.find(plans, &(&1.tier == :free)).features
      starter_features = Enum.find(plans, &(&1.tier == :starter)).features
      pro_features = Enum.find(plans, &(&1.tier == :professional)).features
      enterprise_features = Enum.find(plans, &(&1.tier == :enterprise)).features

      # Free has minimal features
      assert free_features["api_access"] == false
      assert free_features["export"] == false

      # Starter adds basic features
      assert starter_features["api_access"] == true
      assert starter_features["export"] == true

      # Professional adds priority support
      assert pro_features["priority_support"] == true
      assert pro_features["custom_models"] == true

      # Enterprise has everything
      assert enterprise_features["sla"] == true
      assert enterprise_features["dedicated_support"] == true
    end
  end
end
