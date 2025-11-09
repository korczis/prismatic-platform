defmodule PrismaticWeb.BillingTest do
  @moduledoc """
  Tests for Billing context module.

  Validates subscription CRUD operations, feature access checks, and limits.
  """

  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Billing
  alias PrismaticWeb.Billing.Schemas.Invoice
  alias PrismaticWeb.Billing.Schemas.PaymentMethod
  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Repo

  describe "create_subscription/1" do
    test "creates subscription with valid attributes" do
      attrs = valid_subscription_attrs()

      assert {:ok, %Subscription{} = subscription} = Billing.create_subscription(attrs)
      assert subscription.tier == attrs.tier
      assert subscription.status == attrs.status
      assert subscription.stripe_customer_id == attrs.stripe_customer_id
    end

    test "returns error with invalid attributes" do
      assert {:error, %Ecto.Changeset{}} = Billing.create_subscription(%{})
    end

    test "enforces unique stripe_customer_id constraint" do
      attrs = valid_subscription_attrs()

      assert {:ok, _subscription1} = Billing.create_subscription(attrs)
      assert {:error, changeset} = Billing.create_subscription(attrs)

      assert %{stripe_customer_id: ["has already been taken"]} = errors_on(changeset)
    end

    test "enforces unique stripe_subscription_id constraint" do
      attrs1 = valid_subscription_attrs()
      attrs2 = valid_subscription_attrs(stripe_customer_id: "cus_different")

      assert {:ok, _subscription1} = Billing.create_subscription(attrs1)
      assert {:error, changeset} = Billing.create_subscription(attrs2)

      assert %{stripe_subscription_id: ["has already been taken"]} = errors_on(changeset)
    end
  end

  describe "get_subscription_by_user/1" do
    test "returns subscription when user has one" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id)

      assert {:ok, created_subscription} = Billing.create_subscription(attrs)
      assert {:ok, fetched_subscription} = Billing.get_subscription_by_user(user_id)

      assert fetched_subscription.id == created_subscription.id
    end

    test "returns error when user has no subscription" do
      user_id = Ecto.UUID.generate()

      assert {:error, :not_found} = Billing.get_subscription_by_user(user_id)
    end
  end

  describe "get_subscription_by_stripe_id/1" do
    test "returns subscription by Stripe subscription ID" do
      attrs = valid_subscription_attrs()

      assert {:ok, created_subscription} = Billing.create_subscription(attrs)
      assert {:ok, fetched_subscription} = Billing.get_subscription_by_stripe_id(attrs.stripe_subscription_id)

      assert fetched_subscription.id == created_subscription.id
    end

    test "returns error when subscription not found" do
      assert {:error, :not_found} = Billing.get_subscription_by_stripe_id("sub_nonexistent")
    end
  end

  describe "get_subscription_by_customer_id/1" do
    test "returns subscription by Stripe customer ID" do
      attrs = valid_subscription_attrs()

      assert {:ok, created_subscription} = Billing.create_subscription(attrs)
      assert {:ok, fetched_subscription} = Billing.get_subscription_by_customer_id(attrs.stripe_customer_id)

      assert fetched_subscription.id == created_subscription.id
    end

    test "returns error when customer not found" do
      assert {:error, :not_found} = Billing.get_subscription_by_customer_id("cus_nonexistent")
    end
  end

  describe "update_subscription/2" do
    test "updates subscription with valid attributes" do
      {:ok, subscription} = Billing.create_subscription(valid_subscription_attrs())

      update_attrs = %{status: "past_due"}
      assert {:ok, updated_subscription} = Billing.update_subscription(subscription, update_attrs)

      assert updated_subscription.status == "past_due"
    end

    test "returns error with invalid attributes" do
      {:ok, subscription} = Billing.create_subscription(valid_subscription_attrs())

      update_attrs = %{tier: "invalid_tier"}
      assert {:error, %Ecto.Changeset{}} = Billing.update_subscription(subscription, update_attrs)
    end
  end

  describe "delete_subscription/1" do
    test "deletes subscription" do
      {:ok, subscription} = Billing.create_subscription(valid_subscription_attrs())

      assert {:ok, %Subscription{}} = Billing.delete_subscription(subscription)
      assert {:error, :not_found} = Billing.get_subscription_by_stripe_id(subscription.stripe_subscription_id)
    end
  end

  describe "has_active_subscription?/1" do
    test "returns true for active subscription" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert Billing.has_active_subscription?(user_id)
    end

    test "returns true for trialing subscription" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, status: "trialing")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert Billing.has_active_subscription?(user_id)
    end

    test "returns false for canceled subscription" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, status: "canceled")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      refute Billing.has_active_subscription?(user_id)
    end

    test "returns false when user has no subscription" do
      user_id = Ecto.UUID.generate()

      refute Billing.has_active_subscription?(user_id)
    end
  end

  describe "can_access_feature?/2" do
    test "returns true for API access with professional tier" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "professional", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert Billing.can_access_feature?(user_id, :api)
    end

    test "returns false for API access with starter tier" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "starter", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      refute Billing.can_access_feature?(user_id, :api)
    end

    test "returns true for investigations with any tier" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "starter", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert Billing.can_access_feature?(user_id, :investigations)
    end

    test "returns true for advanced reports with professional tier" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "professional", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert Billing.can_access_feature?(user_id, :advanced_reports)
    end

    test "returns false for advanced reports with starter tier" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "starter", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      refute Billing.can_access_feature?(user_id, :advanced_reports)
    end

    test "returns false when subscription is not active" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "professional", status: "canceled")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      refute Billing.can_access_feature?(user_id, :api)
    end
  end

  describe "check_investigation_limit/2" do
    test "returns :unlimited for enterprise tier" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "enterprise", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert {:ok, :unlimited} = Billing.check_investigation_limit(user_id, 1000)
    end

    test "returns :within_limit when under limit" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "professional", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert {:ok, :within_limit, remaining} = Billing.check_investigation_limit(user_id, 100)
      assert remaining == 400
    end

    test "returns :limit_reached when at limit" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "professional", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert {:error, :limit_reached, limit} = Billing.check_investigation_limit(user_id, 500)
      assert limit == 500
    end

    test "returns :limit_reached when over limit" do
      user_id = Ecto.UUID.generate()
      attrs = valid_subscription_attrs(user_id: user_id, tier: "starter", status: "active")

      assert {:ok, _subscription} = Billing.create_subscription(attrs)
      assert {:error, :limit_reached, limit} = Billing.check_investigation_limit(user_id, 100)
      assert limit == 50
    end

    test "returns :no_subscription when user has no subscription" do
      user_id = Ecto.UUID.generate()

      assert {:error, :no_subscription} = Billing.check_investigation_limit(user_id, 10)
    end
  end

  describe "list_active_subscriptions/0" do
    test "returns only active and trialing subscriptions" do
      {:ok, active_sub} = Billing.create_subscription(valid_subscription_attrs(status: "active"))
      {:ok, trialing_sub} = Billing.create_subscription(valid_subscription_attrs(status: "trialing"))
      {:ok, _canceled_sub} = Billing.create_subscription(valid_subscription_attrs(status: "canceled"))

      active_subscriptions = Billing.list_active_subscriptions()
      subscription_ids = Enum.map(active_subscriptions, & &1.id)

      assert active_sub.id in subscription_ids
      assert trialing_sub.id in subscription_ids
      assert length(active_subscriptions) == 2
    end

    test "returns empty list when no active subscriptions" do
      {:ok, _canceled_sub} = Billing.create_subscription(valid_subscription_attrs(status: "canceled"))

      assert Billing.list_active_subscriptions() == []
    end
  end

  describe "list_expiring_trials/1" do
    test "returns trials expiring within specified days" do
      trial_end_soon = DateTime.add(DateTime.utc_now(), 2, :day)
      trial_end_later = DateTime.add(DateTime.utc_now(), 5, :day)

      attrs_soon = valid_subscription_attrs(status: "trialing", trial_end: trial_end_soon)
      attrs_later = valid_subscription_attrs(status: "trialing", trial_end: trial_end_later)

      {:ok, expiring_sub} = Billing.create_subscription(attrs_soon)
      {:ok, _not_expiring_sub} = Billing.create_subscription(attrs_later)

      expiring_trials = Billing.list_expiring_trials(3)
      subscription_ids = Enum.map(expiring_trials, & &1.id)

      assert expiring_sub.id in subscription_ids
      assert length(expiring_trials) == 1
    end

    test "does not return expired trials" do
      trial_end_past = DateTime.add(DateTime.utc_now(), -1, :day)
      attrs = valid_subscription_attrs(status: "trialing", trial_end: trial_end_past)

      {:ok, _expired_sub} = Billing.create_subscription(attrs)

      assert Billing.list_expiring_trials(3) == []
    end
  end

  describe "list_invoices_by_tenant/2" do
    test "returns invoices for specific tenant" do
      tenant_id = Ecto.UUID.generate()
      other_tenant_id = Ecto.UUID.generate()

      # Create invoices for target tenant
      invoice1 = create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -5, :day))
      invoice2 = create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -2, :day))

      # Create invoice for different tenant (should not be returned)
      _other_invoice = create_invoice(tenant_id: other_tenant_id)

      invoices = Billing.list_invoices_by_tenant(tenant_id)
      invoice_ids = Enum.map(invoices, & &1.id)

      assert invoice1.id in invoice_ids
      assert invoice2.id in invoice_ids
      assert length(invoices) == 2
    end

    test "orders invoices by invoice_date descending (newest first)" do
      tenant_id = Ecto.UUID.generate()

      oldest = create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -10, :day))
      middle = create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -5, :day))
      newest = create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -1, :day))

      invoices = Billing.list_invoices_by_tenant(tenant_id)

      assert Enum.at(invoices, 0).id == newest.id
      assert Enum.at(invoices, 1).id == middle.id
      assert Enum.at(invoices, 2).id == oldest.id
    end

    test "respects limit parameter" do
      tenant_id = Ecto.UUID.generate()

      # Create 10 invoices
      for i <- 1..10 do
        create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -i, :day))
      end

      invoices_with_limit = Billing.list_invoices_by_tenant(tenant_id, limit: 5)
      assert length(invoices_with_limit) == 5

      invoices_default_limit = Billing.list_invoices_by_tenant(tenant_id)
      assert length(invoices_default_limit) == 10
    end

    test "uses default limit of 50 when not specified" do
      tenant_id = Ecto.UUID.generate()

      # Create 60 invoices
      for i <- 1..60 do
        create_invoice(tenant_id: tenant_id, invoice_date: DateTime.add(DateTime.utc_now(), -i, :day))
      end

      invoices = Billing.list_invoices_by_tenant(tenant_id)
      assert length(invoices) == 50
    end

    test "returns empty list when tenant has no invoices" do
      tenant_id = Ecto.UUID.generate()

      assert Billing.list_invoices_by_tenant(tenant_id) == []
    end

    test "filters correctly by tenant_id - no cross-tenant data leakage" do
      tenant_a = Ecto.UUID.generate()
      tenant_b = Ecto.UUID.generate()

      invoice_a = create_invoice(tenant_id: tenant_a)
      invoice_b = create_invoice(tenant_id: tenant_b)

      invoices_a = Billing.list_invoices_by_tenant(tenant_a)
      invoices_b = Billing.list_invoices_by_tenant(tenant_b)

      assert length(invoices_a) == 1
      assert length(invoices_b) == 1
      assert hd(invoices_a).id == invoice_a.id
      assert hd(invoices_b).id == invoice_b.id
    end
  end

  describe "list_payment_methods/1" do
    test "returns payment methods for specific tenant" do
      tenant_id = Ecto.UUID.generate()
      other_tenant_id = Ecto.UUID.generate()

      pm1 = create_payment_method(tenant_id: tenant_id, active: true)
      pm2 = create_payment_method(tenant_id: tenant_id, active: true)
      _other_pm = create_payment_method(tenant_id: other_tenant_id, active: true)

      payment_methods = Billing.list_payment_methods(tenant_id)
      pm_ids = Enum.map(payment_methods, & &1.id)

      assert pm1.id in pm_ids
      assert pm2.id in pm_ids
      assert length(payment_methods) == 2
    end

    test "returns only active payment methods" do
      tenant_id = Ecto.UUID.generate()

      active_pm = create_payment_method(tenant_id: tenant_id, active: true)
      _inactive_pm = create_payment_method(tenant_id: tenant_id, active: false)

      payment_methods = Billing.list_payment_methods(tenant_id)
      pm_ids = Enum.map(payment_methods, & &1.id)

      assert active_pm.id in pm_ids
      assert length(payment_methods) == 1
    end

    test "orders by is_default first, then by inserted_at descending" do
      tenant_id = Ecto.UUID.generate()

      # Create non-default payment method first (oldest)
      pm1 = create_payment_method(tenant_id: tenant_id, active: true, is_default: false)
      :timer.sleep(10)

      # Create default payment method
      pm2 = create_payment_method(tenant_id: tenant_id, active: true, is_default: true)
      :timer.sleep(10)

      # Create another non-default payment method (newest)
      pm3 = create_payment_method(tenant_id: tenant_id, active: true, is_default: false)

      payment_methods = Billing.list_payment_methods(tenant_id)

      # Default should be first
      assert Enum.at(payment_methods, 0).id == pm2.id
      # Then non-defaults ordered by inserted_at desc (newest first)
      assert Enum.at(payment_methods, 1).id == pm3.id
      assert Enum.at(payment_methods, 2).id == pm1.id
    end

    test "returns empty list when tenant has no payment methods" do
      tenant_id = Ecto.UUID.generate()

      assert Billing.list_payment_methods(tenant_id) == []
    end

    test "filters correctly by tenant_id - no cross-tenant data leakage" do
      tenant_a = Ecto.UUID.generate()
      tenant_b = Ecto.UUID.generate()

      pm_a = create_payment_method(tenant_id: tenant_a, active: true)
      pm_b = create_payment_method(tenant_id: tenant_b, active: true)

      pms_a = Billing.list_payment_methods(tenant_a)
      pms_b = Billing.list_payment_methods(tenant_b)

      assert length(pms_a) == 1
      assert length(pms_b) == 1
      assert hd(pms_a).id == pm_a.id
      assert hd(pms_b).id == pm_b.id
    end

    test "excludes inactive payment methods even if is_default" do
      tenant_id = Ecto.UUID.generate()

      _inactive_default = create_payment_method(tenant_id: tenant_id, active: false, is_default: true)
      active_non_default = create_payment_method(tenant_id: tenant_id, active: true, is_default: false)

      payment_methods = Billing.list_payment_methods(tenant_id)

      assert length(payment_methods) == 1
      assert hd(payment_methods).id == active_non_default.id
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

  defp create_invoice(overrides \\ []) do
    attrs = valid_invoice_attrs(overrides)

    %Invoice{}
    |> Invoice.changeset(attrs)
    |> Repo.insert!()
  end

  defp valid_invoice_attrs(overrides \\ []) do
    defaults = %{
      tenant_id: Ecto.UUID.generate(),
      stripe_invoice_id: "in_#{random_string()}",
      stripe_customer_id: "cus_#{random_string()}",
      status: :paid,
      invoice_date: DateTime.utc_now(),
      total_cents: 9900,
      subtotal_cents: 9900,
      amount_due_cents: 0,
      amount_remaining_cents: 0
    }

    Enum.into(overrides, defaults)
  end

  defp create_payment_method(overrides \\ []) do
    attrs = valid_payment_method_attrs(overrides)

    %PaymentMethod{}
    |> PaymentMethod.changeset(attrs)
    |> Repo.insert!()
  end

  defp valid_payment_method_attrs(overrides \\ []) do
    defaults = %{
      tenant_id: Ecto.UUID.generate(),
      stripe_payment_method_id: "pm_#{random_string()}",
      type: :card,
      active: true,
      is_default: false,
      card_brand: :visa,
      card_last4: "4242",
      card_exp_month: 12,
      card_exp_year: DateTime.utc_now().year + 2
    }

    Enum.into(overrides, defaults)
  end
end
