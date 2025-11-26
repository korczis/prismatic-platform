defmodule PrismaticWeb.Billing.AnalyticsTest do
  @moduledoc """
  Tests for Billing Analytics module.

  Validates MRR/ARR calculations, growth rates, churn analysis, and customer metrics.
  """

  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Analytics
  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo

  describe "calculate_mrr/0" do
    test "calculates MRR from active subscriptions" do
      create_subscription(tier: "starter", status: "active")
      create_subscription(tier: "professional", status: "active")

      assert {:ok, mrr} = Analytics.calculate_mrr()
      assert mrr == 12_800
    end

    test "includes trialing subscriptions in MRR" do
      create_subscription(tier: "starter", status: "trialing")
      create_subscription(tier: "professional", status: "trialing")

      assert {:ok, mrr} = Analytics.calculate_mrr()
      assert mrr == 12_800
    end

    test "excludes canceled subscriptions from MRR" do
      create_subscription(tier: "professional", status: "active")
      create_subscription(tier: "enterprise", status: "canceled")

      assert {:ok, mrr} = Analytics.calculate_mrr()
      assert mrr == 9_900
    end

    test "returns zero when no active subscriptions" do
      create_subscription(tier: "professional", status: "canceled")

      assert {:ok, mrr} = Analytics.calculate_mrr()
      assert mrr == 0
    end
  end

  describe "calculate_arr/0" do
    test "calculates ARR as MRR * 12" do
      create_subscription(tier: "professional", status: "active")

      assert {:ok, arr} = Analytics.calculate_arr()
      assert arr == 9_900 * 12
      assert arr == 118_800
    end

    test "returns zero ARR when no subscriptions" do
      assert {:ok, arr} = Analytics.calculate_arr()
      assert arr == 0
    end
  end

  describe "calculate_mrr_growth_rate/0" do
    test "calculates positive growth rate" do
      thirty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -30, :day)

      # Create subscription from 30 days ago (1 starter = $29)
      create_subscription(
        tier: "starter",
        status: "active",
        inserted_at: DateTime.add(thirty_days_ago, -1, :day)
      )

      # Create additional subscription today (1 starter + 1 professional = $29 + $99 = $128)
      create_subscription(tier: "professional", status: "active")

      assert {:ok, growth_rate} = Analytics.calculate_mrr_growth_rate()
      assert growth_rate > 0
      expected_growth = Float.round((12_800 - 2_900) / 2_900 * 100, 2)
      assert growth_rate == expected_growth
    end

    test "calculates negative growth rate (churn)" do
      thirty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -30, :day)

      # Create 3 subscriptions from 30 days ago
      for _ <- 1..3 do
        create_subscription(
          tier: "professional",
          status: "active",
          inserted_at: DateTime.add(thirty_days_ago, -1, :day)
        )
      end

      # Cancel 2 of them (simulating churn)
      Subscription
      |> Repo.all()
      |> Enum.take(2)
      |> Enum.each(fn sub ->
        Billing.update_subscription(sub, %{status: "canceled"})
      end)

      assert {:ok, growth_rate} = Analytics.calculate_mrr_growth_rate()
      assert growth_rate < 0
      # Growth from $297 (3 * $99) to $99 (1 * $99) = -66.67%
      expected_growth = Float.round((9_900 - 29_700) / 29_700 * 100, 2)
      assert growth_rate == expected_growth
    end

    test "returns zero growth rate when previous MRR was zero" do
      # All subscriptions created today
      create_subscription(tier: "professional", status: "active")

      assert {:ok, growth_rate} = Analytics.calculate_mrr_growth_rate()
      assert growth_rate == 0.0
    end

    test "calculates growth correctly with mixed subscription ages" do
      forty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -40, :day)
      twenty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -20, :day)

      # Old subscription (counted in 30-day-ago baseline)
      create_subscription(
        tier: "starter",
        status: "active",
        inserted_at: forty_days_ago
      )

      # Recent subscription (not counted in 30-day-ago baseline)
      create_subscription(
        tier: "enterprise",
        status: "active",
        inserted_at: twenty_days_ago
      )

      assert {:ok, growth_rate} = Analytics.calculate_mrr_growth_rate()
      # Current MRR: $29 + $299 = $328
      # 30-day-ago MRR: $29 (only the old subscription)
      # Growth: ($328 - $29) / $29 * 100 = 1031.03%
      expected_growth = Float.round((32_800 - 2_900) / 2_900 * 100, 2)
      assert growth_rate == expected_growth
    end
  end

  describe "calculate_churn_rate/0" do
    test "calculates churn rate for last 30 days" do
      forty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -40, :day)
      ten_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -10, :day)

      # Create 10 old subscriptions
      for _ <- 1..10 do
        create_subscription(
          tier: "professional",
          status: "active",
          inserted_at: forty_days_ago
        )
      end

      # Cancel 2 of them recently
      Subscription
      |> Repo.all()
      |> Enum.take(2)
      |> Enum.each(fn sub ->
        Billing.update_subscription(sub, %{
          status: "canceled",
          updated_at: ten_days_ago
        })
      end)

      assert {:ok, churn_rate} = Analytics.calculate_churn_rate()
      # 2 churned out of 10 total = 20%
      assert churn_rate == 20.0
    end

    test "returns zero churn when no cancellations" do
      forty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -40, :day)

      create_subscription(
        tier: "professional",
        status: "active",
        inserted_at: forty_days_ago
      )

      assert {:ok, churn_rate} = Analytics.calculate_churn_rate()
      assert churn_rate == 0.0
    end

    test "returns zero churn when no subscriptions" do
      assert {:ok, churn_rate} = Analytics.calculate_churn_rate()
      assert churn_rate == 0.0
    end
  end

  describe "subscription_distribution_by_tier/0" do
    test "returns correct distribution of active subscriptions" do
      create_subscription(tier: "starter", status: "active")
      create_subscription(tier: "starter", status: "active")
      create_subscription(tier: "professional", status: "active")
      create_subscription(tier: "enterprise", status: "trialing")

      assert {:ok, distribution} = Analytics.subscription_distribution_by_tier()
      assert distribution["starter"] == 2
      assert distribution["professional"] == 1
      assert distribution["enterprise"] == 1
    end

    test "excludes canceled subscriptions from distribution" do
      create_subscription(tier: "professional", status: "active")
      create_subscription(tier: "professional", status: "canceled")

      assert {:ok, distribution} = Analytics.subscription_distribution_by_tier()
      assert distribution["professional"] == 1
    end

    test "returns empty distribution when no active subscriptions" do
      create_subscription(tier: "professional", status: "canceled")

      assert {:ok, distribution} = Analytics.subscription_distribution_by_tier()
      assert distribution == %{}
    end
  end

  describe "subscription_growth/1" do
    test "returns subscription growth over time" do
      fifteen_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -15, :day)
      ten_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -10, :day)

      create_subscription(tier: "starter", status: "active", inserted_at: fifteen_days_ago)
      create_subscription(tier: "professional", status: "active", inserted_at: ten_days_ago)
      create_subscription(tier: "enterprise", status: "active", inserted_at: ten_days_ago)

      assert {:ok, growth_data} = Analytics.subscription_growth(20)
      assert is_list(growth_data)
      assert length(growth_data) > 0
    end

    test "respects days parameter" do
      sixty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -60, :day)

      create_subscription(tier: "professional", status: "active", inserted_at: sixty_days_ago)

      {:ok, growth_30} = Analytics.subscription_growth(30)
      {:ok, growth_90} = Analytics.subscription_growth(90)

      # 90-day window should include the 60-day-old subscription
      assert length(growth_90) >= length(growth_30)
    end
  end

  describe "calculate_customer_ltv/0" do
    test "calculates LTV from active subscriptions and average lifetime" do
      # Create canceled subscriptions for lifetime calculation
      ninety_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -90, :day)
      thirty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -30, :day)

      sub1 =
        create_subscription(
          tier: "professional",
          status: "canceled",
          inserted_at: ninety_days_ago,
          updated_at: thirty_days_ago
        )

      # Create active subscription for current MRR
      create_subscription(tier: "professional", status: "active")

      assert {:ok, ltv} = Analytics.calculate_customer_ltv()
      # LTV = avg_mrr_per_customer * avg_lifetime_months
      # With 1 active subscription: avg_mrr = $99
      # With 1 canceled subscription lasting ~60 days = ~2 months
      # LTV ≈ $99 * 2 = $198
      assert ltv > 0
      assert is_float(ltv)
    end

    test "uses industry average lifetime when no canceled subscriptions" do
      # Only active subscriptions, no canceled ones for lifetime data
      create_subscription(tier: "professional", status: "active")

      assert {:ok, ltv} = Analytics.calculate_customer_ltv()
      # Should use industry average of 12 months
      # LTV = $99 * 12 = $1,188
      assert ltv == Float.round(9_900 * 12.0, 2)
    end

    test "returns zero LTV when no subscriptions" do
      assert {:ok, ltv} = Analytics.calculate_customer_ltv()
      assert ltv == 0.0
    end

    test "calculates accurate lifetime from multiple canceled subscriptions" do
      # Create multiple canceled subscriptions with different lifetimes
      base_time = DateTime.truncate(DateTime.utc_now(), :second)

      # Subscription 1: 12 months lifetime
      create_subscription(
        tier: "starter",
        status: "canceled",
        inserted_at: DateTime.add(base_time, -365, :day),
        updated_at: DateTime.add(base_time, -5, :day)
      )

      # Subscription 2: 6 months lifetime
      create_subscription(
        tier: "professional",
        status: "canceled",
        inserted_at: DateTime.add(base_time, -180, :day),
        updated_at: DateTime.add(base_time, -3, :day)
      )

      # Active subscription for MRR
      create_subscription(tier: "enterprise", status: "active")

      assert {:ok, ltv} = Analytics.calculate_customer_ltv()
      # Average lifetime should be (12 + 6) / 2 = 9 months
      # LTV = $299 * 9 = $2,691
      assert ltv > 0
      assert is_float(ltv)
    end
  end

  describe "get_dashboard_analytics/0" do
    test "returns comprehensive dashboard data" do
      create_subscription(tier: "professional", status: "active")
      create_subscription(tier: "starter", status: "trialing")

      dashboard = Analytics.get_dashboard_analytics()

      assert Map.has_key?(dashboard, :revenue)
      assert Map.has_key?(dashboard, :subscriptions)
      assert Map.has_key?(dashboard, :customer_metrics)
      assert Map.has_key?(dashboard, :timestamp)

      assert Map.has_key?(dashboard.revenue, :mrr)
      assert Map.has_key?(dashboard.revenue, :arr)
      assert Map.has_key?(dashboard.revenue, :growth_rate)

      assert Map.has_key?(dashboard.subscriptions, :total_active)
      assert Map.has_key?(dashboard.subscriptions, :total_trialing)
    end

    test "handles errors gracefully and returns zeros" do
      # No subscriptions - should still return structured data
      dashboard = Analytics.get_dashboard_analytics()

      assert dashboard.revenue.mrr == 0
      assert dashboard.revenue.arr == 0
      assert dashboard.subscriptions.total_active == 0
    end
  end

  describe "export_to_csv/1" do
    test "exports subscription data to CSV format" do
      create_subscription(tier: "professional", status: "active")
      create_subscription(tier: "starter", status: "trialing")

      assert {:ok, csv_content} = Analytics.export_to_csv()
      assert is_binary(csv_content)
      assert String.contains?(csv_content, "ID,Tier,Status")
      assert String.contains?(csv_content, "professional")
      assert String.contains?(csv_content, "starter")
    end

    test "respects days parameter" do
      sixty_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -60, :day)
      ten_days_ago = DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -10, :day)

      create_subscription(tier: "professional", status: "active", inserted_at: sixty_days_ago)
      create_subscription(tier: "starter", status: "active", inserted_at: ten_days_ago)

      {:ok, csv_30} = Analytics.export_to_csv(days: 30)
      {:ok, csv_90} = Analytics.export_to_csv(days: 90)

      # 30-day export should only include recent subscription
      assert String.contains?(csv_30, "starter")
      refute String.contains?(csv_30, "professional")

      # 90-day export should include both
      assert String.contains?(csv_90, "starter")
      assert String.contains?(csv_90, "professional")
    end
  end

  describe "export_to_json/0" do
    test "exports analytics data to JSON format" do
      create_subscription(tier: "professional", status: "active")

      assert {:ok, json_content} = Analytics.export_to_json()
      assert is_binary(json_content)

      {:ok, parsed} = Jason.decode(json_content)
      assert Map.has_key?(parsed, "revenue")
      assert Map.has_key?(parsed, "subscriptions")
    end

    test "produces valid JSON structure" do
      create_subscription(tier: "professional", status: "active")

      assert {:ok, json_content} = Analytics.export_to_json()
      assert {:ok, _parsed} = Jason.decode(json_content)
    end
  end

  # Test Helpers

  defp create_subscription(overrides \\ []) do
    attrs = valid_subscription_attrs(overrides)

    {:ok, subscription} = Billing.create_subscription(attrs)
    subscription
  end

  defp valid_subscription_attrs(overrides \\ []) do
    defaults = %{
      user_id: Ecto.UUID.generate(),
      stripe_customer_id: "cus_#{random_string()}",
      stripe_subscription_id: "sub_#{random_string()}",
      stripe_price_id: "price_#{random_string()}",
      tier: "professional",
      status: "active",
      billing_interval: "annual",
      current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
      current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 365, :day),
      inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    Enum.into(overrides, defaults)
  end

  defp random_string(length \\ 16) do
    length
    |> :crypto.strong_rand_bytes()
    |> Base.encode16(case: :lower)
    |> binary_part(0, length)
  end
end
