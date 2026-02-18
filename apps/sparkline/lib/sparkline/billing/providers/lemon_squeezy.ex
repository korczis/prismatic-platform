defmodule Sparkline.Billing.Providers.LemonSqueezy do
  @moduledoc """
  Lemon Squeezy payment provider stub implementation.

  This is a STUB implementation for the Lemon Squeezy payment provider.
  It provides the complete interface but returns placeholder responses.

  ## Configuration

  Add to your config:

      config :sparkline, :lemon_squeezy,
        api_key: System.get_env("LEMONSQUEEZY_API_KEY"),
        store_id: System.get_env("LEMONSQUEEZY_STORE_ID"),
        webhook_secret: System.get_env("LEMONSQUEEZY_WEBHOOK_SECRET")

  ## Full Implementation Roadmap

  1. Implement HTTP client for Lemon Squeezy API v1
  2. Replace local-only methods with actual Lemon Squeezy API calls
  3. Implement proper webhook signature verification
  4. Add proper error handling for Lemon Squeezy-specific errors
  5. Handle Lemon Squeezy's merchant of record model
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
    Logger.info("LemonSqueezy.create_subscription - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # POST https://api.lemonsqueezy.com/v1/subscriptions
    # {
    #   "data": {
    #     "type": "subscriptions",
    #     "attributes": {
    #       "product_id": plan_id,
    #       "customer_email": workspace.email
    #     }
    #   }
    # }

    attrs = %{
      workspace_id: workspace.id,
      external_id: "sub_ls_#{generate_id()}",
      plan_id: plan_id,
      status: "active",
      current_period_start: DateTime.utc_now(),
      current_period_end: DateTime.utc_now() |> DateTime.add(30, :day),
      amount: get_stub_plan_amount(plan_id),
      currency: "USD",
      interval: "month",
      interval_count: 1,
      metadata: %{
        "provider" => "lemon_squeezy",
        "payment_method_id" => payment_method_id,
        "store_id" => "stub_store_id"
      }
    }

    %Subscription{}
    |> Subscription.changeset(attrs)
    |> Repo.insert()
  end

  @impl true
  def update_subscription(%Subscription{} = subscription, new_plan_id) do
    Logger.info("LemonSqueezy.update_subscription - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # PATCH https://api.lemonsqueezy.com/v1/subscriptions/{id}
    # {
    #   "data": {
    #     "type": "subscriptions",
    #     "id": subscription.external_id,
    #     "attributes": {
    #       "product_id": new_plan_id
    #     }
    #   }
    # }

    subscription
    |> Subscription.changeset(%{
      plan_id: new_plan_id,
      amount: get_stub_plan_amount(new_plan_id),
      metadata: Map.put(subscription.metadata, "last_updated", DateTime.utc_now())
    })
    |> Repo.update()
  end

  @impl true
  def cancel_subscription(%Subscription{} = subscription, immediate) do
    Logger.info("LemonSqueezy.cancel_subscription - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # DELETE https://api.lemonsqueezy.com/v1/subscriptions/{id}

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
    Logger.info("LemonSqueezy.reactivate_subscription - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # PATCH https://api.lemonsqueezy.com/v1/subscriptions/{id}
    # {
    #   "data": {
    #     "type": "subscriptions",
    #     "id": subscription.external_id,
    #     "attributes": {
    #       "cancelled": false
    #     }
    #   }
    # }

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
    Logger.info("LemonSqueezy.pause_subscription - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # PATCH https://api.lemonsqueezy.com/v1/subscriptions/{id}
    # {
    #   "data": {
    #     "type": "subscriptions",
    #     "id": subscription.external_id,
    #     "attributes": {
    #       "pause": {
    #         "mode": "void"
    #       }
    #     }
    #   }
    # }

    subscription
    |> Subscription.changeset(%{status: "paused"})
    |> Repo.update()
  end

  @impl true
  def resume_subscription(%Subscription{} = subscription) do
    Logger.info("LemonSqueezy.resume_subscription - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # PATCH https://api.lemonsqueezy.com/v1/subscriptions/{id}
    # {
    #   "data": {
    #     "type": "subscriptions",
    #     "id": subscription.external_id,
    #     "attributes": {
    #       "pause": null
    #     }
    #   }
    # }

    subscription
    |> Subscription.changeset(%{status: "active"})
    |> Repo.update()
  end

  # Payment Method Management
  # Note: Lemon Squeezy handles payment methods internally

  @impl true
  def create_payment_method(%Workspace{} = workspace, payment_details) do
    Logger.info("LemonSqueezy.create_payment_method - STUB implementation")

    # Lemon Squeezy manages payment methods internally
    # This is a stub for interface compatibility

    attrs = %{
      workspace_id: workspace.id,
      external_id: "pm_ls_#{generate_id()}",
      type: payment_details["type"] || "card",
      status: "active",
      card_brand: payment_details["card_brand"],
      card_last4: payment_details["card_last4"],
      card_exp_month: payment_details["card_exp_month"],
      card_exp_year: payment_details["card_exp_year"],
      billing_name: payment_details["billing_name"],
      billing_email: payment_details["billing_email"],
      metadata: %{"provider" => "lemon_squeezy"}
    }

    %PaymentMethod{}
    |> PaymentMethod.changeset(attrs)
    |> Repo.insert()
  end

  @impl true
  def delete_payment_method(%PaymentMethod{} = payment_method) do
    Logger.info("LemonSqueezy.delete_payment_method - STUB implementation")

    # Lemon Squeezy manages payment methods internally
    payment_method
    |> PaymentMethod.changeset(%{status: "canceled"})
    |> Repo.update()
  end

  @impl true
  def set_default_payment_method(%Workspace{} = workspace, %PaymentMethod{} = payment_method) do
    Logger.info("LemonSqueezy.set_default_payment_method - STUB implementation")

    # Lemon Squeezy manages payment methods internally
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
    Logger.info("LemonSqueezy.list_payment_methods - STUB implementation")

    # Lemon Squeezy manages payment methods internally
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
    Logger.info("LemonSqueezy.create_invoice - STUB implementation")

    # Lemon Squeezy handles invoices differently as merchant of record
    # May need to use Orders API instead

    {:ok,
     %{
       id: "inv_ls_#{generate_id()}",
       workspace_id: workspace.id,
       line_items: line_items,
       status: "draft",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def retrieve_invoice(invoice_id) do
    Logger.info("LemonSqueezy.retrieve_invoice - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/invoices/{id}

    case Repo.get(Invoice, invoice_id) do
      nil -> {:error, :not_found}
      invoice -> {:ok, Map.from_struct(invoice)}
    end
  end

  @impl true
  def list_invoices(%Workspace{} = workspace, start_date, end_date) do
    Logger.info("LemonSqueezy.list_invoices - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/invoices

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
    Logger.info("LemonSqueezy.void_invoice - STUB implementation")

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
    Logger.info("LemonSqueezy.charge_payment_method - STUB implementation")

    # Lemon Squeezy handles payment processing as merchant of record
    # One-time charges may use Orders API

    {:ok,
     %{
       id: "ch_ls_#{generate_id()}",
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
    Logger.info("LemonSqueezy.refund_charge - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # POST https://api.lemonsqueezy.com/v1/orders/{order_id}/refund

    {:ok,
     %{
       id: "re_ls_#{generate_id()}",
       charge_id: charge_id,
       amount: amount,
       reason: reason,
       status: "succeeded",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def list_payments(%Workspace{} = _workspace, _start_date, _end_date) do
    Logger.info("LemonSqueezy.list_payments - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/orders

    {:ok, []}
  end

  # Webhook Processing

  @impl true
  def process_webhook(payload, signature) do
    Logger.info("LemonSqueezy.process_webhook - STUB implementation")

    with :ok <- verify_webhook_signature(Jason.encode!(payload), signature) do
      process_webhook_event(payload)
    end
  end

  @impl true
  def verify_webhook_signature(_payload, _signature) do
    Logger.info("LemonSqueezy.verify_webhook_signature - STUB implementation")

    # LemonSqueezy signature verification: use X-Signature header with HMAC-SHA256 when SDK is available
    # Uses X-Signature header with HMAC-SHA256

    # Stub - always valid
    :ok
  end

  # Customer Management

  @impl true
  def create_customer(%Workspace{} = workspace) do
    Logger.info("LemonSqueezy.create_customer - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # POST https://api.lemonsqueezy.com/v1/customers

    {:ok,
     %{
       id: "cus_ls_#{generate_id()}",
       workspace_id: workspace.id,
       email: workspace.metadata["contact_email"],
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def update_customer(customer_id, updates) do
    Logger.info("LemonSqueezy.update_customer - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # PATCH https://api.lemonsqueezy.com/v1/customers/{id}

    {:ok, Map.merge(%{id: customer_id}, updates)}
  end

  @impl true
  def delete_customer(customer_id) do
    Logger.info("LemonSqueezy.delete_customer - STUB implementation")

    # Lemon Squeezy may not support customer deletion
    {:ok, %{id: customer_id, deleted: true}}
  end

  # Usage Reporting

  @impl true
  def report_usage(%Subscription{} = subscription, usage_data) do
    Logger.info("LemonSqueezy.report_usage - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # POST https://api.lemonsqueezy.com/v1/usage-records

    {:ok,
     %{
       subscription_id: subscription.id,
       usage_data: usage_data,
       reported_at: DateTime.utc_now()
     }}
  end

  @impl true
  def get_usage_records(%Subscription{} = _subscription, _start_date, _end_date) do
    Logger.info("LemonSqueezy.get_usage_records - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/usage-records

    {:ok, []}
  end

  # Plan Management

  @impl true
  def list_plans do
    Logger.info("LemonSqueezy.list_plans - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/products

    {:ok,
     [
       %{
         id: "prod_free",
         name: "Free Plan",
         amount: Decimal.new("0"),
         currency: "USD",
         interval: "month"
       },
       %{
         id: "prod_starter",
         name: "Starter Plan",
         amount: Decimal.new("29"),
         currency: "USD",
         interval: "month"
       },
       %{
         id: "prod_professional",
         name: "Professional Plan",
         amount: Decimal.new("99"),
         currency: "USD",
         interval: "month"
       },
       %{
         id: "prod_enterprise",
         name: "Enterprise Plan",
         amount: Decimal.new("299"),
         currency: "USD",
         interval: "month"
       }
     ]}
  end

  @impl true
  def get_plan(plan_id) do
    Logger.info("LemonSqueezy.get_plan - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/products/{id}

    {:ok, plans} = list_plans()

    case Enum.find(plans, &(&1.id == plan_id)) do
      nil -> {:error, :not_found}
      plan -> {:ok, plan}
    end
  end

  # Checkout Sessions

  @impl true
  def create_checkout_session(%Workspace{} = workspace, plan_id, success_url, cancel_url) do
    Logger.info("LemonSqueezy.create_checkout_session - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # POST https://api.lemonsqueezy.com/v1/checkouts

    {:ok,
     %{
       id: "co_ls_#{generate_id()}",
       workspace_id: workspace.id,
       plan_id: plan_id,
       success_url: success_url,
       cancel_url: cancel_url,
       url: "https://#{store_id()}.lemonsqueezy.com/checkout/buy/#{generate_id()}",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def retrieve_checkout_session(session_id) do
    Logger.info("LemonSqueezy.retrieve_checkout_session - STUB implementation")

    # LemonSqueezy API integration: replace with actual API call when HTTP client is implemented
    # GET https://api.lemonsqueezy.com/v1/checkouts/{id}

    {:ok,
     %{
       id: session_id,
       status: "complete"
     }}
  end

  # Portal Sessions

  @impl true
  def create_portal_session(%Workspace{} = workspace, return_url) do
    Logger.info("LemonSqueezy.create_portal_session - STUB implementation")

    # Lemon Squeezy provides customer portal URLs
    # LemonSqueezy customer portal: replace with actual portal URL generation when SDK is available

    {:ok,
     %{
       id: "portal_ls_#{generate_id()}",
       workspace_id: workspace.id,
       return_url: return_url,
       url: "https://#{store_id()}.lemonsqueezy.com/billing/#{generate_id()}",
       created_at: DateTime.utc_now()
     }}
  end

  # Helper Functions

  defp generate_id do
    :crypto.strong_rand_bytes(12)
    |> Base.encode16(case: :lower)
  end

  defp store_id do
    Application.get_env(:sparkline, :lemon_squeezy, [])[:store_id] || "unconfigured_store"
  end

  defp get_stub_plan_amount(plan_id) do
    # Use database-backed product mapping instead of hardcoded values
    alias Sparkline.Billing.ProviderProductMapping

    provider = "lemonsqueezy"
    environment = get_environment()

    # Map external plan_id to internal package_id
    internal_package_id =
      case plan_id do
        id when id in ["basic", "prod_basic"] -> "starter"
        id when id in ["standard", "prod_standard"] -> "pro"
        _ -> nil
      end

    if internal_package_id do
      case ProviderProductMapping.get_by_package_id(internal_package_id, provider, environment) do
        {:ok, mapping} ->
          Decimal.div(Decimal.new(mapping.price_cents), 100)

        {:error, _} ->
          # FAIL FAST - No hardcoded fallbacks allowed
          raise "Product mapping not found for LemonSqueezy plan_id: #{plan_id}, package: #{internal_package_id}, environment: #{environment}"
      end
    else
      # FAIL FAST - Unknown plan_id
      raise "Unknown LemonSqueezy plan_id: #{plan_id} - no mapping to internal package"
    end
  end

  defp get_environment do
    # Match the environment detection used in other providers
    config = Application.get_env(:sparkline, :lemonsqueezy, [])

    case config[:environment] do
      :production -> "production"
      :sandbox -> "sandbox"
      _ -> "test"
    end
  end

  defp process_webhook_event(%{"meta" => %{"event_name" => event_type}} = payload) do
    case event_type do
      "subscription_created" ->
        handle_subscription_created(payload)

      "subscription_updated" ->
        handle_subscription_updated(payload)

      "subscription_cancelled" ->
        handle_subscription_cancelled(payload)

      "subscription_payment_success" ->
        handle_payment_success(payload)

      "subscription_payment_failed" ->
        handle_payment_failed(payload)

      "order_created" ->
        handle_order_created(payload)

      "order_refunded" ->
        handle_order_refunded(payload)

      _ ->
        Logger.info("Unhandled webhook event type: #{event_type}")
        {:ok, %{processed: false, event_type: event_type}}
    end
  end

  defp handle_subscription_created(_payload) do
    Logger.info("Processing subscription_created webhook")
    {:ok, %{processed: true, event_type: "subscription_created"}}
  end

  defp handle_subscription_updated(_payload) do
    Logger.info("Processing subscription_updated webhook")
    {:ok, %{processed: true, event_type: "subscription_updated"}}
  end

  defp handle_subscription_cancelled(_payload) do
    Logger.info("Processing subscription_cancelled webhook")
    {:ok, %{processed: true, event_type: "subscription_cancelled"}}
  end

  defp handle_payment_success(_payload) do
    Logger.info("Processing subscription_payment_success webhook")
    {:ok, %{processed: true, event_type: "subscription_payment_success"}}
  end

  defp handle_payment_failed(_payload) do
    Logger.info("Processing subscription_payment_failed webhook")
    {:ok, %{processed: true, event_type: "subscription_payment_failed"}}
  end

  defp handle_order_created(_payload) do
    Logger.info("Processing order_created webhook")
    {:ok, %{processed: true, event_type: "order_created"}}
  end

  defp handle_order_refunded(_payload) do
    Logger.info("Processing order_refunded webhook")
    {:ok, %{processed: true, event_type: "order_refunded"}}
  end
end
