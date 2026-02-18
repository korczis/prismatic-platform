defmodule Sparkline.Billing.Providers.Stripe do
  @moduledoc """
  Stripe payment provider stub implementation.

  This is a STUB implementation for the Stripe payment provider.
  It provides the complete interface but returns placeholder responses.

  ## Configuration

  Add to your config:

      config :sparkline, :stripe,
        api_key: System.get_env("STRIPE_API_KEY"),
        webhook_secret: System.get_env("STRIPE_WEBHOOK_SECRET"),
        publishable_key: System.get_env("STRIPE_PUBLISHABLE_KEY")

  ## Full Implementation Roadmap

  1. Add {:stripity_stripe, "~> 3.0"} to deps
  2. Replace local-only methods with actual Stripe API calls
  3. Implement proper webhook signature verification using Stripe.Webhook
  4. Add proper error handling for Stripe-specific errors
  5. Implement idempotency keys for safe retries
  """

  @behaviour Sparkline.Billing.Provider

  import Ecto.Query, warn: false

  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Billing.{Subscription, PaymentMethod, Invoice}

  require Logger

  # Subscription Management

  @impl true
  def create_subscription(%Workspace{} = workspace, plan_id, payment_method_id) do
    Logger.info("Stripe.create_subscription - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Subscription.create(%{
    #   customer: workspace.external_customer_id,
    #   items: [%{price: plan_id}],
    #   default_payment_method: payment_method_id
    # })

    attrs = %{
      workspace_id: workspace.id,
      external_id: "sub_stripe_#{generate_id()}",
      plan_id: plan_id,
      status: "active",
      current_period_start: DateTime.utc_now(),
      current_period_end: DateTime.utc_now() |> DateTime.add(30, :day),
      amount: get_stub_plan_amount(plan_id),
      currency: "USD",
      interval: "month",
      interval_count: 1,
      metadata: %{
        "provider" => "stripe",
        "payment_method_id" => payment_method_id
      }
    }

    %Subscription{}
    |> Subscription.changeset(attrs)
    |> Repo.insert()
  end

  @impl true
  def update_subscription(%Subscription{} = subscription, new_plan_id) do
    Logger.info("Stripe.update_subscription - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Subscription.update(subscription.external_id, %{
    #   items: [%{id: item_id, price: new_plan_id}]
    # })

    subscription
    |> Subscription.changeset(%{
      plan_id: new_plan_id,
      amount: get_stub_plan_amount(new_plan_id)
    })
    |> Repo.update()
  end

  @impl true
  def cancel_subscription(%Subscription{} = subscription, immediate) do
    Logger.info("Stripe.cancel_subscription - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # if immediate do
    #   Stripe.Subscription.delete(subscription.external_id)
    # else
    #   Stripe.Subscription.update(subscription.external_id, %{cancel_at_period_end: true})
    # end

    attrs =
      if immediate do
        %{status: "canceled", canceled_at: DateTime.utc_now()}
      else
        %{cancel_at_period_end: true, canceled_at: DateTime.utc_now()}
      end

    subscription
    |> Subscription.changeset(attrs)
    |> Repo.update()
  end

  @impl true
  def reactivate_subscription(%Subscription{} = subscription) do
    Logger.info("Stripe.reactivate_subscription - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Subscription.update(subscription.external_id, %{
    #   cancel_at_period_end: false
    # })

    subscription
    |> Subscription.changeset(%{
      status: "active",
      cancel_at_period_end: false,
      canceled_at: nil
    })
    |> Repo.update()
  end

  @impl true
  def pause_subscription(%Subscription{} = subscription) do
    Logger.info("Stripe.pause_subscription - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Subscription.update(subscription.external_id, %{
    #   pause_collection: %{behavior: "void"}
    # })

    subscription
    |> Subscription.changeset(%{status: "paused"})
    |> Repo.update()
  end

  @impl true
  def resume_subscription(%Subscription{} = subscription) do
    Logger.info("Stripe.resume_subscription - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Subscription.update(subscription.external_id, %{
    #   pause_collection: nil
    # })

    subscription
    |> Subscription.changeset(%{status: "active"})
    |> Repo.update()
  end

  # Payment Method Management

  @impl true
  def create_payment_method(%Workspace{} = workspace, payment_details) do
    Logger.info("Stripe.create_payment_method - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.PaymentMethod.attach(payment_details["stripe_payment_method_id"], %{
    #   customer: workspace.external_customer_id
    # })

    attrs = %{
      workspace_id: workspace.id,
      external_id: "pm_stripe_#{generate_id()}",
      type: payment_details["type"] || "card",
      status: "active",
      card_brand: payment_details["card_brand"],
      card_last4: payment_details["card_last4"],
      card_exp_month: payment_details["card_exp_month"],
      card_exp_year: payment_details["card_exp_year"],
      billing_name: payment_details["billing_name"],
      billing_email: payment_details["billing_email"],
      metadata: %{"provider" => "stripe"}
    }

    %PaymentMethod{}
    |> PaymentMethod.changeset(attrs)
    |> Repo.insert()
  end

  @impl true
  def delete_payment_method(%PaymentMethod{} = payment_method) do
    Logger.info("Stripe.delete_payment_method - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.PaymentMethod.detach(payment_method.external_id)

    payment_method
    |> PaymentMethod.changeset(%{status: "canceled"})
    |> Repo.update()
  end

  @impl true
  def set_default_payment_method(%Workspace{} = workspace, %PaymentMethod{} = payment_method) do
    Logger.info("Stripe.set_default_payment_method - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Customer.update(workspace.external_customer_id, %{
    #   invoice_settings: %{default_payment_method: payment_method.external_id}
    # })

    Repo.update_all(
      from(pm in PaymentMethod, where: pm.workspace_id == ^workspace.id),
      set: [is_default: false]
    )

    payment_method
    |> PaymentMethod.changeset(%{is_default: true})
    |> Repo.update()
  end

  @impl true
  def list_payment_methods(%Workspace{} = workspace) do
    Logger.info("Stripe.list_payment_methods - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.PaymentMethod.list(%{customer: workspace.external_customer_id})

    payment_methods =
      Repo.all(
        from pm in PaymentMethod,
          where: pm.workspace_id == ^workspace.id,
          where: pm.status == "active",
          order_by: [desc: pm.is_default, desc: pm.inserted_at]
      )

    {:ok, payment_methods}
  end

  # Invoice Management

  @impl true
  def create_invoice(%Workspace{} = workspace, line_items) do
    Logger.info("Stripe.create_invoice - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # invoice = Stripe.Invoice.create(%{customer: workspace.external_customer_id})
    # Enum.each(line_items, fn item ->
    #   Stripe.InvoiceItem.create(Map.put(item, :invoice, invoice.id))
    # end)

    {:ok,
     %{
       id: "inv_stripe_#{generate_id()}",
       workspace_id: workspace.id,
       line_items: line_items,
       status: "draft",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def retrieve_invoice(invoice_id) do
    Logger.info("Stripe.retrieve_invoice - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Invoice.retrieve(invoice_id)

    case Repo.get(Invoice, invoice_id) do
      nil -> {:error, :not_found}
      invoice -> {:ok, Map.from_struct(invoice)}
    end
  end

  @impl true
  def list_invoices(%Workspace{} = workspace, start_date, end_date) do
    Logger.info("Stripe.list_invoices - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Invoice.list(%{
    #   customer: workspace.external_customer_id,
    #   created: %{gte: DateTime.to_unix(start_date), lte: DateTime.to_unix(end_date)}
    # })

    invoices =
      Repo.all(
        from i in Invoice,
          where: i.workspace_id == ^workspace.id,
          where: i.inserted_at >= ^start_date,
          where: i.inserted_at <= ^end_date,
          order_by: [desc: i.inserted_at]
      )

    {:ok, invoices}
  end

  @impl true
  def void_invoice(invoice_id) do
    Logger.info("Stripe.void_invoice - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Invoice.void_invoice(invoice_id)

    case Repo.get(Invoice, invoice_id) do
      nil ->
        {:error, :not_found}

      invoice ->
        {:ok, updated} =
          invoice
          |> Invoice.changeset(%{status: "void", voided_at: DateTime.utc_now()})
          |> Repo.update()

        {:ok, Map.from_struct(updated)}
    end
  end

  # Payment Processing

  @impl true
  def charge_payment_method(%PaymentMethod{} = payment_method, amount, currency, description) do
    Logger.info("Stripe.charge_payment_method - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.PaymentIntent.create(%{
    #   amount: Money.to_cents(amount),
    #   currency: currency,
    #   payment_method: payment_method.external_id,
    #   description: description,
    #   confirm: true
    # })

    {:ok,
     %{
       id: "ch_stripe_#{generate_id()}",
       payment_method_id: payment_method.id,
       amount: amount,
       currency: currency,
       description: description,
       status: "succeeded",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def refund_charge(charge_id, amount, reason) do
    Logger.info("Stripe.refund_charge - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Refund.create(%{
    #   charge: charge_id,
    #   amount: amount && Money.to_cents(amount),
    #   reason: reason
    # })

    {:ok,
     %{
       id: "re_stripe_#{generate_id()}",
       charge_id: charge_id,
       amount: amount,
       reason: reason,
       status: "succeeded",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def list_payments(%Workspace{} = _workspace, _start_date, _end_date) do
    Logger.info("Stripe.list_payments - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Charge.list(%{customer: workspace.external_customer_id})

    {:ok, []}
  end

  # Webhook Processing

  @impl true
  def process_webhook(payload, signature) do
    Logger.info("Stripe.process_webhook - STUB implementation")

    with :ok <- verify_webhook_signature(Jason.encode!(payload), signature) do
      # Process based on Stripe event types
      {:ok, %{processed: true, event_type: payload["type"]}}
    end
  end

  @impl true
  def verify_webhook_signature(_payload, _signature) do
    Logger.info("Stripe.verify_webhook_signature - STUB implementation")

    # Stripe API integration: use Stripe.Webhook.construct_event when SDK is available
    # Stripe.Webhook.construct_event(payload, signature, webhook_secret)

    # Stub - always valid
    :ok
  end

  # Customer Management

  @impl true
  def create_customer(%Workspace{} = workspace) do
    Logger.info("Stripe.create_customer - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Customer.create(%{
    #   email: workspace.metadata["contact_email"],
    #   metadata: %{workspace_id: workspace.id}
    # })

    {:ok,
     %{
       id: "cus_stripe_#{generate_id()}",
       workspace_id: workspace.id,
       email: workspace.metadata["contact_email"],
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def update_customer(customer_id, updates) do
    Logger.info("Stripe.update_customer - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Customer.update(customer_id, updates)

    {:ok, Map.merge(%{id: customer_id}, updates)}
  end

  @impl true
  def delete_customer(customer_id) do
    Logger.info("Stripe.delete_customer - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Customer.delete(customer_id)

    {:ok, %{id: customer_id, deleted: true}}
  end

  # Usage Reporting

  @impl true
  def report_usage(%Subscription{} = subscription, usage_data) do
    Logger.info("Stripe.report_usage - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.SubscriptionItem.create_usage_record(item_id, %{
    #   quantity: usage_data["quantity"],
    #   timestamp: DateTime.to_unix(DateTime.utc_now())
    # })

    {:ok,
     %{
       subscription_id: subscription.id,
       usage_data: usage_data,
       reported_at: DateTime.utc_now()
     }}
  end

  @impl true
  def get_usage_records(%Subscription{} = _subscription, _start_date, _end_date) do
    Logger.info("Stripe.get_usage_records - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.SubscriptionItem.list_usage_record_summaries(item_id)

    {:ok, []}
  end

  # Plan Management

  @impl true
  def list_plans do
    Logger.info("Stripe.list_plans - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Price.list(%{active: true})

    {:ok,
     [
       %{
         id: "price_free",
         name: "Free Plan",
         amount: Decimal.new("0"),
         currency: "USD",
         interval: "month"
       },
       %{
         id: "price_starter",
         name: "Starter Plan",
         amount: Decimal.new("29"),
         currency: "USD",
         interval: "month"
       },
       %{
         id: "price_professional",
         name: "Professional Plan",
         amount: Decimal.new("99"),
         currency: "USD",
         interval: "month"
       },
       %{
         id: "price_enterprise",
         name: "Enterprise Plan",
         amount: Decimal.new("299"),
         currency: "USD",
         interval: "month"
       }
     ]}
  end

  @impl true
  def get_plan(plan_id) do
    Logger.info("Stripe.get_plan - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Price.retrieve(plan_id)

    {:ok, plans} = list_plans()

    case Enum.find(plans, &(&1.id == plan_id)) do
      nil -> {:error, :not_found}
      plan -> {:ok, plan}
    end
  end

  # Checkout Sessions

  @impl true
  def create_checkout_session(%Workspace{} = workspace, plan_id, success_url, cancel_url) do
    Logger.info("Stripe.create_checkout_session - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Session.create(%{
    #   mode: "subscription",
    #   line_items: [%{price: plan_id, quantity: 1}],
    #   customer: workspace.external_customer_id,
    #   success_url: success_url,
    #   cancel_url: cancel_url
    # })

    {:ok,
     %{
       id: "cs_stripe_#{generate_id()}",
       workspace_id: workspace.id,
       plan_id: plan_id,
       success_url: success_url,
       cancel_url: cancel_url,
       url: "https://checkout.stripe.com/c/pay/#{generate_id()}",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def retrieve_checkout_session(session_id) do
    Logger.info("Stripe.retrieve_checkout_session - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.Session.retrieve(session_id)

    {:ok,
     %{
       id: session_id,
       status: "complete"
     }}
  end

  # Portal Sessions

  @impl true
  def create_portal_session(%Workspace{} = workspace, return_url) do
    Logger.info("Stripe.create_portal_session - STUB implementation")

    # Stripe API integration: replace with actual Stripe SDK call when stripity_stripe is added
    # Stripe.BillingPortal.Session.create(%{
    #   customer: workspace.external_customer_id,
    #   return_url: return_url
    # })

    {:ok,
     %{
       id: "bps_stripe_#{generate_id()}",
       workspace_id: workspace.id,
       return_url: return_url,
       url: "https://billing.stripe.com/p/session/#{generate_id()}",
       created_at: DateTime.utc_now()
     }}
  end

  # Helper Functions

  defp generate_id do
    :crypto.strong_rand_bytes(12)
    |> Base.encode16(case: :lower)
  end

  defp get_stub_plan_amount(plan_id) do
    # Use database-backed product mapping instead of hardcoded values
    alias Sparkline.Billing.ProviderProductMapping

    provider = "stripe"
    environment = get_environment()

    # Map external plan_id to internal package_id
    internal_package_id =
      case plan_id do
        id when id in ["basic", "price_basic"] -> "starter"
        id when id in ["standard", "price_standard"] -> "pro"
        _ -> nil
      end

    if internal_package_id do
      case ProviderProductMapping.get_by_package_id(internal_package_id, provider, environment) do
        {:ok, mapping} ->
          Decimal.div(Decimal.new(mapping.price_cents), 100)

        {:error, _} ->
          # FAIL FAST - No hardcoded fallbacks allowed
          raise "Product mapping not found for Stripe plan_id: #{plan_id}, package: #{internal_package_id}, environment: #{environment}"
      end
    else
      # FAIL FAST - Unknown plan_id
      raise "Unknown Stripe plan_id: #{plan_id} - no mapping to internal package"
    end
  end

  defp get_environment do
    # Match the environment detection used in other providers
    config = Application.get_env(:sparkline, :stripe, [])

    case config[:environment] do
      :production -> "production"
      :sandbox -> "sandbox"
      _ -> "test"
    end
  end
end
