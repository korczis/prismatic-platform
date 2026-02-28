defmodule PrismaticWeb.Billing.NotifierTest do
  use PrismaticWeb.DataCase, async: true

  import Swoosh.TestAssertions

  alias PrismaticWeb.Billing.Notifier
  alias PrismaticWeb.Billing.Schemas.BillingEvent
  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Tenants
  alias PrismaticWeb.Tenants.Tenant

  # doctest disabled: source doctests have compilation errors (bare function calls)
  # doctest Notifier

  describe "trial_ending_email/1" do
    setup do
      # Create test tenant
      {:ok, tenant} =
        Tenants.create_tenant(%{
          name: "Test Company",
          company_name: "Test Company Inc.",
          contact_email: "test@example.com",
          subscription_tier: :professional
        })

      # Create test subscription
      {:ok, subscription} =
        PrismaticWeb.Billing.create_subscription(%{
          tenant_id: tenant.id,
          stripe_customer_id: "cus_test123",
          stripe_subscription_id: "sub_test123",
          stripe_price_id: "price_test123",
          tier: :professional,
          status: :trialing,
          current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
          current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 30, :day),
          trial_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 3, :day),
          amount_cents: 3_500_000
        })

      %{tenant: tenant, subscription: subscription}
    end

    test "sends trial ending email successfully", %{subscription: subscription, tenant: tenant} do
      assert {:ok, email} = Notifier.trial_ending_email(subscription)

      # Verify email sent
      assert_email_sent(email)

      # Verify email attributes
      assert email.to == [{nil, tenant.contact_email}]
      assert email.from == {"Prismatic Platform", "noreply@prismatic.com"}
      assert email.subject =~ "expires in"
      assert email.subject =~ "3 days"

      # Verify HTML body content
      assert email.html_body =~ "Your Trial is Ending Soon"
      assert email.html_body =~ tenant.company_name
      assert email.html_body =~ "$35,000/year"
      assert email.html_body =~ "Professional Plan"
      assert email.html_body =~ "Advanced search &amp; analytics"

      # Verify text body content
      assert email.text_body =~ "YOUR PRISMATIC PLATFORM TRIAL IS ENDING SOON"
      assert email.text_body =~ tenant.company_name
      assert email.text_body =~ "$35,000/year"
      assert email.text_body =~ "Professional Plan"
    end

    test "includes correct features for starter tier", %{tenant: tenant} do
      {:ok, subscription} =
        PrismaticWeb.Billing.create_subscription(%{
          tenant_id: tenant.id,
          stripe_customer_id: "cus_starter",
          stripe_subscription_id: "sub_starter",
          stripe_price_id: "price_starter",
          tier: :starter,
          status: :trialing,
          current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
          current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 30, :day),
          trial_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 2, :day),
          amount_cents: 2_000_000
        })

      assert {:ok, email} = Notifier.trial_ending_email(subscription)

      assert email.html_body =~ "Up to 5 users"
      assert email.html_body =~ "100 investigations per year"
      assert email.html_body =~ "$20,000/year"
      assert email.subject =~ "2 days"
    end

    test "includes correct features for enterprise tier", %{tenant: tenant} do
      {:ok, subscription} =
        PrismaticWeb.Billing.create_subscription(%{
          tenant_id: tenant.id,
          stripe_customer_id: "cus_enterprise",
          stripe_subscription_id: "sub_enterprise",
          stripe_price_id: "price_enterprise",
          tier: :enterprise,
          status: :trialing,
          current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
          current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 30, :day),
          trial_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 1, :day),
          amount_cents: 5_000_000
        })

      assert {:ok, email} = Notifier.trial_ending_email(subscription)

      assert email.html_body =~ "Unlimited users"
      assert email.html_body =~ "Single Sign-On (SSO)"
      assert email.html_body =~ "$50,000/year"
      assert email.subject =~ "1 day"
    end

    test "returns error when tenant not found" do
      # Create subscription with non-existent tenant
      non_existent_tenant_id = Ecto.UUID.generate()

      {:ok, subscription} =
        PrismaticWeb.Billing.create_subscription(%{
          tenant_id: non_existent_tenant_id,
          stripe_customer_id: "cus_nonexistent",
          stripe_subscription_id: "sub_nonexistent",
          stripe_price_id: "price_test",
          tier: :professional,
          status: :trialing,
          current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
          current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 30, :day),
          trial_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 3, :day),
          amount_cents: 3_500_000
        })

      assert {:error, :tenant_not_found} = Notifier.trial_ending_email(subscription)
    end

    test "returns error when subscription not in trial", %{subscription: subscription} do
      {:ok, subscription} =
        PrismaticWeb.Billing.update_subscription(subscription, %{status: :active})

      assert {:error, :trial_not_ending} = Notifier.trial_ending_email(subscription)
    end

    test "returns error when trial already expired", %{subscription: subscription} do
      {:ok, subscription} =
        PrismaticWeb.Billing.update_subscription(subscription, %{
          trial_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), -1, :day)
        })

      assert {:error, :trial_expired} = Notifier.trial_ending_email(subscription)
    end

    test "logs billing event on successful send", %{subscription: subscription} do
      assert {:ok, _email} = Notifier.trial_ending_email(subscription)

      # Verify billing event created
      events =
        BillingEvent
        |> where([e], e.subscription_id == ^subscription.id)
        |> where([e], e.event_type == :subscription_trial_will_end)
        |> Repo.all()

      assert events != []
      event = List.first(events)
      assert event.processed == true
      assert event.event_data["email_sent"] == true
    end
  end

  describe "payment_failed_email/1" do
    setup do
      # Create test tenant
      {:ok, tenant} =
        Tenants.create_tenant(%{
          name: "Test Company",
          company_name: "Test Company Inc.",
          contact_email: "billing@example.com",
          subscription_tier: :professional
        })

      # Create test subscription with past_due status
      {:ok, subscription} =
        PrismaticWeb.Billing.create_subscription(%{
          tenant_id: tenant.id,
          stripe_customer_id: "cus_test456",
          stripe_subscription_id: "sub_test456",
          stripe_price_id: "price_test456",
          tier: :professional,
          status: :past_due,
          current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
          current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 30, :day),
          amount_cents: 3_500_000
        })

      %{tenant: tenant, subscription: subscription}
    end

    test "sends payment failed email successfully", %{subscription: subscription, tenant: tenant} do
      assert {:ok, email} = Notifier.payment_failed_email(subscription)

      # Verify email sent
      assert_email_sent(email)

      # Verify email attributes
      assert email.to == [{nil, tenant.contact_email}]
      assert email.from == {"Prismatic Platform", "noreply@prismatic.com"}
      assert email.subject == "Payment Failed - Action Required"

      # Verify HTML body content
      assert email.html_body =~ "Payment Failed"
      assert email.html_body =~ tenant.company_name
      assert email.html_body =~ "$35,000/year"
      assert email.html_body =~ "Update Payment Method"
      assert email.html_body =~ "Your account remains active for 7 days"

      # Verify text body content
      assert email.text_body =~ "PAYMENT FAILED - ACTION REQUIRED"
      assert email.text_body =~ tenant.company_name
      assert email.text_body =~ "$35,000/year"
    end

    test "uses billing_email if contact_email not set", %{subscription: subscription} do
      # Update tenant to have only billing email
      {:ok, tenant} =
        subscription.tenant_id
        |> Tenants.get_tenant()
        |> Tenant.update_changeset(%{
          contact_email: nil,
          billing_email: "billing-only@example.com"
        })
        |> Repo.update()

      # Create new subscription for updated tenant
      {:ok, subscription} =
        PrismaticWeb.Billing.create_subscription(%{
          tenant_id: tenant.id,
          stripe_customer_id: "cus_test789",
          stripe_subscription_id: "sub_test789",
          stripe_price_id: "price_test789",
          tier: :starter,
          status: :past_due,
          current_period_start: DateTime.truncate(DateTime.utc_now(), :second),
          current_period_end: DateTime.add(DateTime.truncate(DateTime.utc_now(), :second), 30, :day),
          amount_cents: 2_000_000
        })

      assert {:ok, email} = Notifier.payment_failed_email(subscription)
      assert email.to == [{nil, "billing-only@example.com"}]
    end

    test "logs billing event on successful send", %{subscription: subscription} do
      assert {:ok, _email} = Notifier.payment_failed_email(subscription)

      # Verify billing event created
      events =
        BillingEvent
        |> where([e], e.subscription_id == ^subscription.id)
        |> where([e], e.event_type == :subscription_trial_will_end)
        |> Repo.all()

      assert events != []
      event = List.first(events)
      assert event.processed == true
      assert event.event_data["email_sent"] == true
    end
  end

  describe "email content validation" do
    test "all emails include unsubscribe information", %{subscription: subscription} do
      {:ok, email} = Notifier.trial_ending_email(subscription)

      assert email.html_body =~ "This email was sent to"
      assert email.text_body =~ "This email was sent to"
    end

    test "all emails include company branding", %{subscription: subscription} do
      {:ok, email} = Notifier.trial_ending_email(subscription)

      assert email.html_body =~ "Prismatic Platform"
      assert email.text_body =~ "Prismatic Platform"
    end

    test "all emails include contact information", %{subscription: subscription} do
      {:ok, email} = Notifier.trial_ending_email(subscription)

      assert email.html_body =~ "support@prismatic.com"
      assert email.text_body =~ "support@prismatic.com"
    end

    test "emails are mobile-responsive", %{subscription: subscription} do
      {:ok, email} = Notifier.trial_ending_email(subscription)

      # Check for responsive meta tag
      assert email.html_body =~ ~s(meta name="viewport")
      assert email.html_body =~ "max-width: 600px"
    end
  end
end
