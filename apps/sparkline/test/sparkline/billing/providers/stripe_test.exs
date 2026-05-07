defmodule Sparkline.Billing.Providers.StripeTest do
  use Sparkline.DataCase, async: true
  import Sparkline.Factory

  alias Sparkline.Billing.Providers.Stripe
  alias Sparkline.Billing.{PaymentMethod, Subscription}
  alias Sparkline.Workspace.Workspace

  setup do
    workspace =
      insert(:workspace, %{
        external_customer_id: "cus_stripe_test",
        metadata: %{
          "contact_email" => "test@example.com",
          "billing_provider" => "stripe"
        }
      })

    {:ok, workspace: workspace}
  end

  describe "create_subscription/3" do
    test "creates subscription with Stripe stub", %{workspace: workspace} do
      assert {:ok, subscription} =
               Stripe.create_subscription(workspace, "price_starter", "pm_test")

      assert subscription.workspace_id == workspace.id
      assert subscription.plan_id == "price_starter"
      assert subscription.status == "active"
      assert subscription.external_id =~ "sub_stripe_"
      assert subscription.amount == Decimal.new("29")
      assert subscription.metadata["provider"] == "stripe"
    end

    test "handles different plan tiers", %{workspace: workspace} do
      assert {:ok, sub_free} = Stripe.create_subscription(workspace, "price_free", nil)
      assert sub_free.amount == Decimal.new("0")

      assert {:ok, sub_pro} = Stripe.create_subscription(workspace, "price_professional", nil)
      assert sub_pro.amount == Decimal.new("99")

      assert {:ok, sub_ent} = Stripe.create_subscription(workspace, "price_enterprise", nil)
      assert sub_ent.amount == Decimal.new("299")
    end
  end

  describe "update_subscription/2" do
    test "updates subscription plan", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)

      assert {:ok, updated} = Stripe.update_subscription(subscription, "price_professional")
      assert updated.plan_id == "price_professional"
      assert updated.amount == Decimal.new("99")
    end
  end

  describe "cancel_subscription/2" do
    test "cancels subscription immediately", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)

      assert {:ok, canceled} = Stripe.cancel_subscription(subscription, true)
      assert canceled.status == "canceled"
      assert canceled.canceled_at
    end

    test "cancels subscription at period end", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)

      assert {:ok, canceled} = Stripe.cancel_subscription(subscription, false)
      assert canceled.cancel_at_period_end == true
      assert canceled.canceled_at
    end
  end

  describe "reactivate_subscription/1" do
    test "reactivates canceled subscription", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)
      {:ok, canceled} = Stripe.cancel_subscription(subscription, false)

      assert {:ok, reactivated} = Stripe.reactivate_subscription(canceled)
      assert reactivated.status == "active"
      assert reactivated.cancel_at_period_end == false
      assert is_nil(reactivated.canceled_at)
    end
  end

  describe "pause_subscription/1 and resume_subscription/1" do
    test "pauses and resumes subscription", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)

      assert {:ok, paused} = Stripe.pause_subscription(subscription)
      assert paused.status == "paused"

      assert {:ok, resumed} = Stripe.resume_subscription(paused)
      assert resumed.status == "active"
    end
  end

  describe "payment method management" do
    test "creates payment method", %{workspace: workspace} do
      payment_details = %{
        "type" => "card",
        "card_brand" => "visa",
        "card_last4" => "4242",
        "card_exp_month" => 12,
        "card_exp_year" => 2025,
        "billing_name" => "John Doe",
        "billing_email" => "john@example.com"
      }

      assert {:ok, payment_method} = Stripe.create_payment_method(workspace, payment_details)

      assert payment_method.workspace_id == workspace.id
      assert payment_method.type == "card"
      assert payment_method.card_brand == "visa"
      assert payment_method.card_last4 == "4242"
      assert payment_method.external_id =~ "pm_stripe_"
    end

    test "deletes payment method", %{workspace: workspace} do
      {:ok, payment_method} = Stripe.create_payment_method(workspace, %{"type" => "card"})

      assert {:ok, deleted} = Stripe.delete_payment_method(payment_method)
      assert deleted.status == "canceled"
    end

    test "sets default payment method", %{workspace: workspace} do
      {:ok, pm1} = Stripe.create_payment_method(workspace, %{"type" => "card"})
      {:ok, pm2} = Stripe.create_payment_method(workspace, %{"type" => "card"})

      assert {:ok, updated} = Stripe.set_default_payment_method(workspace, pm2)
      assert updated.is_default == true
    end

    test "lists payment methods", %{workspace: workspace} do
      {:ok, _pm1} = Stripe.create_payment_method(workspace, %{"type" => "card"})
      {:ok, _pm2} = Stripe.create_payment_method(workspace, %{"type" => "bank_account"})

      assert {:ok, methods} = Stripe.list_payment_methods(workspace)
      assert length(methods) >= 2
    end
  end

  describe "checkout and portal sessions" do
    test "creates checkout session", %{workspace: workspace} do
      assert {:ok, session} =
               Stripe.create_checkout_session(
                 workspace,
                 "price_professional",
                 "https://example.com/success",
                 "https://example.com/cancel"
               )

      assert session.id =~ "cs_stripe_"
      assert session.plan_id == "price_professional"
      assert session.url =~ "https://checkout.stripe.com/"
    end

    test "creates portal session", %{workspace: workspace} do
      assert {:ok, session} =
               Stripe.create_portal_session(
                 workspace,
                 "https://example.com/return"
               )

      assert session.id =~ "bps_stripe_"
      assert session.url =~ "https://billing.stripe.com/"
    end
  end

  describe "webhook processing" do
    test "processes valid webhook" do
      payload = %{"type" => "invoice.paid", "data" => %{}}

      assert {:ok, result} = Stripe.process_webhook(payload, "valid_signature")
      assert result.processed == true
      assert result.event_type == "invoice.paid"
    end

    test "verifies webhook signature" do
      # Stub implementation always returns ok
      assert :ok = Stripe.verify_webhook_signature("payload", "signature")
    end
  end

  describe "customer management" do
    test "creates customer", %{workspace: workspace} do
      assert {:ok, customer} = Stripe.create_customer(workspace)

      assert customer.id =~ "cus_stripe_"
      assert customer.workspace_id == workspace.id
      assert customer.email == workspace.metadata["contact_email"]
    end

    test "updates customer" do
      updates = %{"email" => "updated@example.com", "name" => "Updated Name"}

      assert {:ok, updated} = Stripe.update_customer("cus_test", updates)
      assert updated.id == "cus_test"
      assert updated["email"] == "updated@example.com"
    end

    test "deletes customer" do
      assert {:ok, result} = Stripe.delete_customer("cus_test")
      assert result.id == "cus_test"
      assert result.deleted == true
    end
  end

  describe "usage reporting" do
    test "reports usage", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)
      usage_data = %{"quantity" => 100, "metric" => "api_calls"}

      assert {:ok, result} = Stripe.report_usage(subscription, usage_data)
      assert result.subscription_id == subscription.id
      assert result.usage_data == usage_data
    end

    test "gets usage records", %{workspace: workspace} do
      {:ok, subscription} = Stripe.create_subscription(workspace, "price_starter", nil)
      start_date = DateTime.utc_now() |> DateTime.add(-30, :day)
      end_date = DateTime.utc_now()

      assert {:ok, records} = Stripe.get_usage_records(subscription, start_date, end_date)
      assert is_list(records)
    end
  end

  describe "plan management" do
    test "lists plans" do
      assert {:ok, plans} = Stripe.list_plans()

      assert length(plans) == 4
      assert Enum.find(plans, &(&1.id == "price_free"))
      assert Enum.find(plans, &(&1.id == "price_starter"))
      assert Enum.find(plans, &(&1.id == "price_professional"))
      assert Enum.find(plans, &(&1.id == "price_enterprise"))
    end

    test "gets specific plan" do
      assert {:ok, plan} = Stripe.get_plan("price_starter")
      assert plan.id == "price_starter"
      assert plan.amount == Decimal.new("29")

      assert {:error, :not_found} = Stripe.get_plan("nonexistent")
    end
  end

  describe "payment processing" do
    test "charges payment method", %{workspace: workspace} do
      {:ok, payment_method} = Stripe.create_payment_method(workspace, %{"type" => "card"})

      assert {:ok, charge} =
               Stripe.charge_payment_method(
                 payment_method,
                 Decimal.new("50.00"),
                 "USD",
                 "Test charge"
               )

      assert charge.id =~ "ch_stripe_"
      assert charge.amount == Decimal.new("50.00")
      assert charge.status == "succeeded"
    end

    test "refunds charge" do
      assert {:ok, refund} =
               Stripe.refund_charge("ch_test", Decimal.new("25.00"), "Customer request")

      assert refund.id =~ "re_stripe_"
      assert refund.charge_id == "ch_test"
      assert refund.amount == Decimal.new("25.00")
      assert refund.status == "succeeded"
    end

    test "lists payments", %{workspace: workspace} do
      start_date = DateTime.utc_now() |> DateTime.add(-30, :day)
      end_date = DateTime.utc_now()

      assert {:ok, payments} = Stripe.list_payments(workspace, start_date, end_date)
      assert is_list(payments)
    end
  end
end
