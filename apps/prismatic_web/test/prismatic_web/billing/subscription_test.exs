defmodule PrismaticWeb.Billing.SubscriptionTest do
  @moduledoc """
  Tests for Subscription schema and business logic.

  Validates tier configurations, subscription lifecycle, and feature limits.
  """

  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Billing.Subscription

  describe "changeset/2" do
    test "valid subscription with all required fields" do
      attrs = %{
        user_id: Ecto.UUID.generate(),
        stripe_customer_id: "cus_test123",
        stripe_subscription_id: "sub_test123",
        stripe_price_id: "price_test123",
        tier: "professional",
        status: "active",
        billing_interval: "annual",
        current_period_start: DateTime.utc_now(),
        current_period_end: DateTime.add(DateTime.utc_now(), 365, :day)
      }

      changeset = Subscription.changeset(%Subscription{}, attrs)

      assert changeset.valid?
      assert changeset.changes.tier == "professional"
      assert changeset.changes.status == "active"
    end

    test "invalid without required fields" do
      changeset = Subscription.changeset(%Subscription{}, %{})

      refute changeset.valid?
      assert %{user_id: ["can't be blank"]} = errors_on(changeset)
      assert %{stripe_customer_id: ["can't be blank"]} = errors_on(changeset)
      assert %{stripe_subscription_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates tier is in allowed list" do
      attrs = valid_subscription_attrs()
      changeset = Subscription.changeset(%Subscription{}, Map.put(attrs, :tier, "invalid"))

      refute changeset.valid?
      assert %{tier: ["is invalid"]} = errors_on(changeset)
    end

    test "validates status is in allowed list" do
      attrs = valid_subscription_attrs()
      changeset = Subscription.changeset(%Subscription{}, Map.put(attrs, :status, "invalid"))

      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end

    test "validates billing_interval is in allowed list" do
      attrs = valid_subscription_attrs()
      changeset = Subscription.changeset(%Subscription{}, Map.put(attrs, :billing_interval, "invalid"))

      refute changeset.valid?
      assert %{billing_interval: ["is invalid"]} = errors_on(changeset)
    end

    test "validates investigations_limit is non-negative" do
      attrs = valid_subscription_attrs()
      changeset = Subscription.changeset(%Subscription{}, Map.put(attrs, :investigations_limit, -1))

      refute changeset.valid?
      assert %{investigations_limit: ["must be greater than or equal to 0"]} = errors_on(changeset)
    end

    test "validates users_limit is at least 1" do
      attrs = valid_subscription_attrs()
      changeset = Subscription.changeset(%Subscription{}, Map.put(attrs, :users_limit, 0))

      refute changeset.valid?
      assert %{users_limit: ["must be greater than or equal to 1"]} = errors_on(changeset)
    end
  end

  describe "apply_tier_limits/1" do
    test "applies starter tier limits correctly" do
      attrs = valid_subscription_attrs(tier: "starter")
      changeset = Subscription.changeset(%Subscription{}, attrs)

      assert changeset.changes.investigations_limit == 50
      assert changeset.changes.users_limit == 1
      assert changeset.changes.api_enabled == false
      assert changeset.changes.api_calls_per_day == 0
    end

    test "applies professional tier limits correctly" do
      attrs = valid_subscription_attrs(tier: "professional")
      changeset = Subscription.changeset(%Subscription{}, attrs)

      assert changeset.changes.investigations_limit == 500
      assert changeset.changes.users_limit == 5
      assert changeset.changes.api_enabled == true
      assert changeset.changes.api_calls_per_day == 1000
    end

    test "applies enterprise tier limits correctly (unlimited as -1)" do
      attrs = valid_subscription_attrs(tier: "enterprise")
      changeset = Subscription.changeset(%Subscription{}, attrs)

      assert changeset.changes.investigations_limit == -1
      assert changeset.changes.users_limit == -1
      assert changeset.changes.api_enabled == true
      assert changeset.changes.api_calls_per_day == -1
    end
  end

  describe "tier_config/1" do
    test "returns correct config for starter tier" do
      config = Subscription.tier_config("starter")

      assert config.name == "Starter"
      assert config.price_cents == 2900
      assert config.features.investigations == 50
      assert config.features.users == 1
      assert config.features.api_access == false
      assert config.display_price == "$29"
    end

    test "returns correct config for professional tier" do
      config = Subscription.tier_config("professional")

      assert config.name == "Professional"
      assert config.price_cents == 9900
      assert config.features.investigations == 500
      assert config.features.users == 5
      assert config.features.api_access == true
      assert config.display_price == "$99"
    end

    test "returns correct config for enterprise tier" do
      config = Subscription.tier_config("enterprise")

      assert config.name == "Enterprise"
      assert config.price_cents == 29_900
      assert config.features.investigations == :unlimited
      assert config.features.users == :unlimited
      assert config.features.api_access == true
      assert config.display_price == "$299"
    end

    test "defaults to starter tier for unknown tier" do
      config = Subscription.tier_config("unknown")

      assert config.name == "Starter"
    end
  end

  describe "active?/1" do
    test "returns true for trialing status" do
      subscription = %Subscription{status: "trialing"}
      assert Subscription.active?(subscription)
    end

    test "returns true for active status" do
      subscription = %Subscription{status: "active"}
      assert Subscription.active?(subscription)
    end

    test "returns false for canceled status" do
      subscription = %Subscription{status: "canceled"}
      refute Subscription.active?(subscription)
    end

    test "returns false for past_due status" do
      subscription = %Subscription{status: "past_due"}
      refute Subscription.active?(subscription)
    end
  end

  describe "in_trial?/1" do
    test "returns true for trialing status" do
      subscription = %Subscription{status: "trialing"}
      assert Subscription.in_trial?(subscription)
    end

    test "returns false for active status" do
      subscription = %Subscription{status: "active"}
      refute Subscription.in_trial?(subscription)
    end
  end

  describe "expired?/1" do
    test "returns true for canceled status" do
      subscription = %Subscription{status: "canceled"}
      assert Subscription.expired?(subscription)
    end

    test "returns true for unpaid status" do
      subscription = %Subscription{status: "unpaid"}
      assert Subscription.expired?(subscription)
    end

    test "returns false for active status" do
      subscription = %Subscription{status: "active"}
      refute Subscription.expired?(subscription)
    end
  end

  describe "needs_payment_attention?/1" do
    test "returns true for past_due status" do
      subscription = %Subscription{status: "past_due"}
      assert Subscription.needs_payment_attention?(subscription)
    end

    test "returns true for incomplete status" do
      subscription = %Subscription{status: "incomplete"}
      assert Subscription.needs_payment_attention?(subscription)
    end

    test "returns false for active status" do
      subscription = %Subscription{status: "active"}
      refute Subscription.needs_payment_attention?(subscription)
    end
  end

  describe "trial_days_remaining/1" do
    test "returns correct days remaining for active trial" do
      trial_end = DateTime.add(DateTime.utc_now(), 5, :day)
      subscription = %Subscription{status: "trialing", trial_end: trial_end}

      days_remaining = Subscription.trial_days_remaining(subscription)

      assert days_remaining in 4..5
    end

    test "returns 0 for expired trial" do
      trial_end = DateTime.add(DateTime.utc_now(), -5, :day)
      subscription = %Subscription{status: "trialing", trial_end: trial_end}

      assert Subscription.trial_days_remaining(subscription) == 0
    end

    test "returns 0 for non-trialing subscription" do
      subscription = %Subscription{status: "active", trial_end: nil}

      assert Subscription.trial_days_remaining(subscription) == 0
    end

    test "returns 0 when trial_end is nil" do
      subscription = %Subscription{status: "trialing", trial_end: nil}

      assert Subscription.trial_days_remaining(subscription) == 0
    end
  end

  # Test Helpers

  defp valid_subscription_attrs(overrides \\ []) do
    defaults = %{
      user_id: Ecto.UUID.generate(),
      stripe_customer_id: "cus_#{random_string()}",
      stripe_subscription_id: "sub_#{random_string()}",
      stripe_price_id: "price_#{random_string()}",
      tier: "professional",
      status: "active",
      billing_interval: "annual",
      current_period_start: DateTime.utc_now(),
      current_period_end: DateTime.add(DateTime.utc_now(), 365, :day)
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
