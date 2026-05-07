defmodule Sparkline.Billing.Providers.Dodo do
  @moduledoc """
  Dodo payment provider implementation.

  This is a placeholder implementation that requires the official Dodo API documentation
  to complete. All methods return placeholder responses until the actual Dodo SDK
  can be integrated.

  ## Configuration

  Add to your config:

      config :sparkline, :dodo,
        api_key: System.get_env("DODO_API_KEY"),
        webhook_secret: System.get_env("DODO_WEBHOOK_SECRET"),
        environment: :sandbox  # or :production

  ## Full Implementation Roadmap

  1. Obtain official Dodo API documentation
  2. Install Dodo Elixir SDK (if available) or implement HTTP client
  3. Replace placeholder implementations with actual API calls
  4. Add proper error handling for Dodo-specific errors
  5. Implement webhook signature verification
  """

  @behaviour Sparkline.Billing.Provider

  import Ecto.Query, warn: false

  alias Sparkline.Repo
  alias Sparkline.Workspace.Workspace
  alias Sparkline.Billing.{Invoice, PaymentMethod, Subscription}
  alias Sparkline.Billing.Providers.Dodo.ProductMapping

  require Logger

  # Configuration

  # These will be used when actual API integration is implemented
  # defp api_key do
  #   Application.get_env(:sparkline, :dodo)[:api_key] ||
  #     raise "Dodo API key not configured"
  # end

  # defp webhook_secret do
  #   Application.get_env(:sparkline, :dodo)[:webhook_secret] ||
  #     raise "Dodo webhook secret not configured"
  # end

  # defp base_url do
  #   case Application.get_env(:sparkline, :dodo)[:environment] do
  #     :production -> "https://api.dodo.com/v1"
  #     _ -> "https://sandbox.dodo.com/v1"
  #   end
  # end

  # Subscription Management

  @impl true
  def create_subscription(%Workspace{} = workspace, plan_id, payment_method_id) do
    Logger.warning("Dodo.create_subscription - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # Example structure based on typical payment provider patterns:
    # POST #{base_url}/subscriptions
    # {
    #   customer_id: workspace.external_customer_id,
    #   plan_id: plan_id,
    #   payment_method_id: payment_method_id
    # }

    # Placeholder implementation
    attrs = %{
      workspace_id: workspace.id,
      external_id: "sub_dodo_#{Ecto.UUID.generate()}",
      plan_id: plan_id,
      status: "active",
      current_period_start: DateTime.utc_now(),
      current_period_end: DateTime.utc_now() |> DateTime.add(30, :day),
      amount: get_plan_amount(plan_id),
      currency: "USD",
      interval: "month",
      interval_count: 1,
      metadata: %{
        "provider" => "dodo",
        "payment_method_id" => payment_method_id
      }
    }

    %Subscription{}
    |> Subscription.changeset(attrs)
    |> Repo.insert()
  end

  @impl true
  def update_subscription(%Subscription{} = subscription, new_plan_id) do
    Logger.warning("Dodo.update_subscription - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # PATCH #{base_url}/subscriptions/#{subscription.external_id}

    subscription
    |> Subscription.changeset(%{
      plan_id: new_plan_id,
      amount: get_plan_amount(new_plan_id),
      metadata: Map.put(subscription.metadata, "last_updated", DateTime.utc_now())
    })
    |> Repo.update()
  end

  @impl true
  def cancel_subscription(%Subscription{} = subscription, immediate) do
    Logger.warning("Dodo.cancel_subscription - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # DELETE #{base_url}/subscriptions/#{subscription.external_id}?immediate=#{immediate}

    attrs =
      if immediate do
        %{
          status: "canceled",
          canceled_at: DateTime.utc_now()
        }
      else
        %{
          cancel_at_period_end: true,
          canceled_at: DateTime.utc_now()
        }
      end

    subscription
    |> Subscription.changeset(attrs)
    |> Repo.update()
  end

  @impl true
  def reactivate_subscription(%Subscription{} = subscription) do
    Logger.warning("Dodo.reactivate_subscription - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/subscriptions/#{subscription.external_id}/reactivate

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
    Logger.warning("Dodo.pause_subscription - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/subscriptions/#{subscription.external_id}/pause

    subscription
    |> Subscription.changeset(%{status: "paused"})
    |> Repo.update()
  end

  @impl true
  def resume_subscription(%Subscription{} = subscription) do
    Logger.warning("Dodo.resume_subscription - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/subscriptions/#{subscription.external_id}/resume

    subscription
    |> Subscription.changeset(%{status: "active"})
    |> Repo.update()
  end

  # Payment Method Management

  @impl true
  def create_payment_method(%Workspace{} = workspace, payment_details) do
    Logger.warning("Dodo.create_payment_method - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/payment-methods

    attrs = %{
      workspace_id: workspace.id,
      external_id: "pm_dodo_#{Ecto.UUID.generate()}",
      type: payment_details["type"] || "card",
      status: "active",
      card_brand: payment_details["card_brand"],
      card_last4: payment_details["card_last4"],
      card_exp_month: payment_details["card_exp_month"],
      card_exp_year: payment_details["card_exp_year"],
      billing_name: payment_details["billing_name"],
      billing_email: payment_details["billing_email"],
      metadata: %{"provider" => "dodo"}
    }

    %PaymentMethod{}
    |> PaymentMethod.changeset(attrs)
    |> Repo.insert()
  end

  @impl true
  def delete_payment_method(%PaymentMethod{} = payment_method) do
    Logger.warning("Dodo.delete_payment_method - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # DELETE #{base_url}/payment-methods/#{payment_method.external_id}

    payment_method
    |> PaymentMethod.changeset(%{status: "canceled"})
    |> Repo.update()
  end

  @impl true
  def set_default_payment_method(%Workspace{} = workspace, %PaymentMethod{} = payment_method) do
    Logger.warning("Dodo.set_default_payment_method - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available

    # Reset all other payment methods for this workspace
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
    Logger.warning("Dodo.list_payment_methods - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # GET #{base_url}/customers/#{workspace.external_customer_id}/payment-methods

    payment_methods =
      Repo.all(
        from pm in PaymentMethod,
          where: pm.workspace_id == ^workspace.id,
          where: pm.status == "active",
          order_by: [desc: pm.is_default, desc: pm.inserted_at],
          limit: 1000
      )

    {:ok, payment_methods}
  end

  # Invoice Management

  @impl true
  def create_invoice(%Workspace{} = workspace, line_items) do
    Logger.warning("Dodo.create_invoice - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/invoices

    {:ok,
     %{
       id: "inv_dodo_#{Ecto.UUID.generate()}",
       workspace_id: workspace.id,
       line_items: line_items,
       status: "draft",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def retrieve_invoice(invoice_id) do
    Logger.warning("Dodo.retrieve_invoice - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # GET #{base_url}/invoices/#{invoice_id}

    case Repo.get(Invoice, invoice_id) do
      nil -> {:error, :not_found}
      invoice -> {:ok, Map.from_struct(invoice)}
    end
  end

  @impl true
  def list_invoices(%Workspace{} = workspace, start_date, end_date) do
    Logger.warning("Dodo.list_invoices - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # GET #{base_url}/invoices?customer_id=#{workspace.external_customer_id}

    invoices =
      Repo.all(
        from i in Invoice,
          where: i.workspace_id == ^workspace.id,
          where: i.inserted_at >= ^start_date,
          where: i.inserted_at <= ^end_date,
          order_by: [desc: i.inserted_at],
          limit: 1000
      )

    {:ok, invoices}
  end

  @impl true
  def void_invoice(invoice_id) do
    Logger.warning("Dodo.void_invoice - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/invoices/#{invoice_id}/void

    case Repo.get(Invoice, invoice_id) do
      nil ->
        {:error, :not_found}

      invoice ->
        {:ok, updated} =
          invoice
          |> Invoice.changeset(%{
            status: "void",
            voided_at: DateTime.utc_now()
          })
          |> Repo.update()

        {:ok, Map.from_struct(updated)}
    end
  end

  # Payment Processing

  @impl true
  def charge_payment_method(%PaymentMethod{} = payment_method, amount, currency, description) do
    Logger.warning("Dodo.charge_payment_method - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/charges

    {:ok,
     %{
       id: "ch_dodo_#{Ecto.UUID.generate()}",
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
    Logger.warning("Dodo.refund_charge - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/refunds

    {:ok,
     %{
       id: "re_dodo_#{Ecto.UUID.generate()}",
       charge_id: charge_id,
       amount: amount,
       reason: reason,
       status: "succeeded",
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def list_payments(%Workspace{} = _workspace, _start_date, _end_date) do
    Logger.warning("Dodo.list_payments - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # GET #{base_url}/charges?customer_id=#{workspace.external_customer_id}

    {:ok, []}
  end

  # Webhook Processing

  @impl true
  def process_webhook(raw_body, headers) when is_binary(raw_body) and is_map(headers) do
    Logger.info("Dodo.process_webhook - Processing webhook")

    alias Sparkline.Billing.Providers.DodoClient

    case DodoClient.process_webhook(raw_body, headers) do
      {:ok, webhook_data} ->
        process_webhook_event(webhook_data)

      {:error, reason} = error ->
        Logger.error("Failed to process Dodo webhook", reason: reason)
        error
    end
  end

  # Legacy method for backward compatibility
  def process_webhook(payload, _signature) when is_map(payload) do
    Logger.warning(
      "Dodo.process_webhook called with legacy parameters - use (raw_body, headers) instead"
    )

    {:error, :deprecated_webhook_format}
  end

  @impl true
  def verify_webhook_signature(raw_body, headers) when is_map(headers) do
    webhook_secret = Application.get_env(:sparkline, :dodo)[:webhook_secret]

    if is_nil(webhook_secret) do
      Logger.error("DODO_WEBHOOK_SECRET not configured")
      {:error, :webhook_secret_missing}
    else
      alias Sparkline.Billing.Providers.Dodo.WebhookVerification
      WebhookVerification.verify_signature(raw_body, headers, webhook_secret)
    end
  end

  # Legacy signature verification (deprecated, for backward compatibility)
  def verify_webhook_signature(_payload, _signature) do
    Logger.warning(
      "Dodo.verify_webhook_signature called with legacy parameters - use (raw_body, headers) instead"
    )

    {:error, :deprecated_signature_format}
  end

  # Customer Management

  @impl true
  def create_customer(%Workspace{} = workspace) do
    Logger.warning("Dodo.create_customer - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/customers

    {:ok,
     %{
       id: "cus_dodo_#{Ecto.UUID.generate()}",
       workspace_id: workspace.id,
       email: workspace.metadata["contact_email"],
       created_at: DateTime.utc_now()
     }}
  end

  @impl true
  def update_customer(customer_id, updates) do
    Logger.warning("Dodo.update_customer - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # PATCH #{base_url}/customers/#{customer_id}

    {:ok, Map.merge(%{id: customer_id}, updates)}
  end

  @impl true
  def delete_customer(customer_id) do
    Logger.warning("Dodo.delete_customer - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # DELETE #{base_url}/customers/#{customer_id}

    {:ok, %{id: customer_id, deleted: true}}
  end

  # Usage Reporting

  @impl true
  def report_usage(%Subscription{} = subscription, usage_data) do
    Logger.warning("Dodo.report_usage - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available for metered billing
    # POST #{base_url}/usage-records

    {:ok,
     %{
       subscription_id: subscription.id,
       usage_data: usage_data,
       reported_at: DateTime.utc_now()
     }}
  end

  @impl true
  def get_usage_records(%Subscription{} = _subscription, _start_date, _end_date) do
    Logger.warning("Dodo.get_usage_records - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # GET #{base_url}/usage-records?subscription_id=#{subscription.external_id}

    {:ok, []}
  end

  # Plan Management

  @impl true
  def list_plans do
    Logger.info("Dodo.list_plans - Fetching available packages")

    # Map our package structure to plans
    packages = ProductMapping.list_packages()

    plans =
      Enum.map(packages, fn package ->
        %{
          id: package.id,
          name: package.name,
          product_id: package.product_id,
          amount: package.price,
          credits: package.credits,
          currency: package.currency,
          # These are one-time credit packages
          interval: "one_time"
        }
      end)

    {:ok, plans}
  end

  @impl true
  def get_plan(package_id) do
    Logger.info("Dodo.get_plan - Fetching package: #{package_id}")

    case ProductMapping.get_package_details(package_id) do
      {:ok, package} ->
        plan = %{
          id: package_id,
          name: package.name,
          product_id: package.product_id,
          amount: package.price,
          credits: package.credits,
          currency: package.currency,
          interval: "one_time"
        }

        {:ok, plan}

      {:error, _reason} ->
        {:error, :not_found}
    end
  end

  # Checkout Sessions

  @impl true
  def create_checkout_session(%Workspace{} = workspace, package_id, success_url, cancel_url) do
    Logger.info("Dodo.create_checkout_session - Creating checkout for package: #{package_id}")

    # Get product mapping
    case ProductMapping.get_package_details(package_id) do
      {:ok, package_details} ->
        # Make REAL API call to Dodo using the new client
        alias Sparkline.Billing.Providers.DodoClient

        case DodoClient.create_checkout_session(
               workspace,
               package_details,
               success_url,
               cancel_url
             ) do
          {:ok, dodo_response} ->
            # Return the response with Dodo's actual checkout_url
            {:ok,
             %{
               id: dodo_response["id"] || dodo_response["session_id"],
               workspace_id: workspace.id,
               package_id: package_id,
               product_id: package_details.product_id,
               credits: package_details.credits,
               price: package_details.price,
               currency: package_details.currency,
               success_url: success_url,
               cancel_url: cancel_url,
               # USE ACTUAL CHECKOUT_URL FROM DODO API RESPONSE
               url: dodo_response["checkout_url"] || dodo_response["url"],
               checkout_url: dodo_response["checkout_url"] || dodo_response["url"],
               status: dodo_response["status"] || "pending",
               created_at: DateTime.utc_now()
             }}

          {:error, reason} ->
            Logger.error("Failed to create Dodo checkout session: #{inspect(reason)}")
            {:error, reason}
        end

      {:error, reason} ->
        error_msg = "Failed to get package details for '#{package_id}': #{inspect(reason)}"
        Logger.error(error_msg)
        raise RuntimeError, error_msg
    end
  end

  # NOTE: This function was deprecated and removed to enforce using actual Dodo API responses.
  # All checkout URLs must come from the Dodo API response, never be constructed manually.
  # See create_dodo_checkout_session/4 for the correct implementation.

  @impl true
  def retrieve_checkout_session(session_id) do
    Logger.warning("Dodo.retrieve_checkout_session - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # GET #{base_url}/checkout-sessions/#{session_id}

    {:ok,
     %{
       id: session_id,
       status: "complete"
     }}
  end

  # Portal Sessions

  @impl true
  def create_portal_session(%Workspace{} = workspace, return_url) do
    Logger.warning("Dodo.create_portal_session - PLACEHOLDER implementation")

    # Dodo API integration: replace with actual Dodo SDK call when client is available
    # POST #{base_url}/portal-sessions

    {:ok,
     %{
       id: "ps_dodo_#{Ecto.UUID.generate()}",
       workspace_id: workspace.id,
       return_url: return_url,
       url: "https://portal.dodo.com/session/#{Ecto.UUID.generate()}",
       created_at: DateTime.utc_now()
     }}
  end

  # Helper Functions

  defp get_plan_amount(package_id) do
    case ProductMapping.get_price(package_id) do
      {:ok, price} ->
        price

      {:error, reason} ->
        # NO FALLBACK - fail explicitly
        raise "Failed to get price for package #{package_id}: #{inspect(reason)}"
    end
  end

  defp process_webhook_event(%{"type" => event_type} = payload) do
    # ENHANCED: Log all webhook events with full payload for debugging
    Logger.info("🔔 Processing Dodo webhook event",
      event_type: event_type,
      event_id: payload["id"],
      payload_keys: Map.keys(payload)
    )

    case event_type do
      # CRITICAL: Handle checkout.session.completed for credit purchases
      "checkout.session.completed" ->
        handle_checkout_completed(payload)

      "payment.succeeded" ->
        handle_payment_succeeded(payload)

      "subscription.created" ->
        handle_subscription_created(payload)

      "subscription.updated" ->
        handle_subscription_updated(payload)

      "subscription.deleted" ->
        handle_subscription_deleted(payload)

      "invoice.paid" ->
        handle_invoice_paid(payload)

      "invoice.payment_failed" ->
        handle_invoice_payment_failed(payload)

      "payment_method.attached" ->
        handle_payment_method_attached(payload)

      "payment_method.detached" ->
        handle_payment_method_detached(payload)

      _ ->
        Logger.info("Unhandled webhook event type: #{event_type}")
        {:ok, %{processed: false, event_type: event_type}}
    end
  end

  defp handle_checkout_completed(payload) do
    Logger.info("💳 Processing checkout.session.completed webhook")

    # Extract critical IDs from payload
    checkout_session_id =
      get_in(payload, ["data", "id"]) ||
        get_in(payload, ["data", "object", "id"]) ||
        get_in(payload, ["id"])

    payment_id =
      get_in(payload, ["data", "payment_intent"]) ||
        get_in(payload, ["data", "object", "payment_intent"]) ||
        get_in(payload, ["payment_intent"])

    product_id =
      get_in(payload, ["data", "product_id"]) ||
        get_in(payload, ["data", "object", "product_id"]) ||
        get_in(payload, ["product_id"])

    workspace_id =
      get_in(payload, ["data", "metadata", "workspace_id"]) ||
        get_in(payload, ["data", "workspace_id"]) ||
        get_in(payload, ["metadata", "workspace_id"])

    Logger.info("🔍 Checkout completed data",
      checkout_session_id: checkout_session_id,
      payment_id: payment_id,
      product_id: product_id,
      workspace_id: workspace_id
    )

    # CRITICAL: Use database transaction for atomicity
    result =
      Repo.transaction(fn ->
        # 1. Find and lock PaymentIntent
        intent = find_and_lock_payment_intent(payment_id, checkout_session_id)

        case intent do
          nil ->
            Logger.error("❌ PaymentIntent not found",
              payment_id: payment_id,
              checkout_session_id: checkout_session_id
            )

            Repo.rollback({:error, :intent_not_found})

          %{status: "credited"} = intent ->
            # Already credited - idempotent success
            Logger.info("✅ PaymentIntent already credited (idempotent)",
              intent_id: intent.id
            )

            {:ok, :already_credited, intent}

          %{status: "pending"} = intent ->
            # 2. Apply credits to workspace
            case apply_credits_to_workspace(intent, payment_id || checkout_session_id) do
              {:ok, ledger_entry_id, credits_added, new_balance} ->
                # 3. Mark PaymentIntent as credited
                updated_intent =
                  Sparkline.Billing.PaymentIntent.mark_credited!(intent, ledger_entry_id)

                Logger.info("✅ Credits successfully applied",
                  intent_id: intent.id,
                  workspace_id: intent.workspace_id,
                  credits_added: credits_added,
                  new_balance: new_balance,
                  ledger_entry_id: ledger_entry_id
                )

                {:ok, :credits_applied,
                 %{
                   intent: updated_intent,
                   credits_added: credits_added,
                   new_balance: new_balance,
                   ledger_entry_id: ledger_entry_id
                 }}

              {:error, reason} = error ->
                # Mark intent as failed
                Sparkline.Billing.PaymentIntent.mark_failed!(intent, reason)

                Logger.error("❌ Failed to apply credits",
                  intent_id: intent.id,
                  reason: inspect(reason)
                )

                Repo.rollback(error)
            end

          %{status: status} = intent ->
            # Unexpected status
            Logger.warning("⚠️ PaymentIntent in unexpected status",
              intent_id: intent.id,
              status: status
            )

            Repo.rollback({:error, {:unexpected_status, status}})
        end
      end)

    # Return appropriate response based on transaction result
    case result do
      {:ok, {:ok, :already_credited, intent}} ->
        {:ok,
         %{
           processed: true,
           status: "already_credited",
           event_type: "checkout.session.completed",
           intent_id: intent.id
         }}

      {:ok, {:ok, :credits_applied, details}} ->
        {:ok,
         %{
           processed: true,
           status: "credits_applied",
           event_type: "checkout.session.completed",
           intent_id: details.intent.id,
           credits_added: details.credits_added,
           new_balance: details.new_balance
         }}

      {:error, {:error, :intent_not_found}} ->
        # Log as warning but return success to avoid webhook retries
        Logger.warning("PaymentIntent not found for webhook - possible test or duplicate")
        {:ok, %{processed: false, status: "intent_not_found"}}

      {:error, reason} ->
        Logger.error("Failed to process checkout.completed webhook",
          reason: inspect(reason)
        )

        {:error, :credit_application_failed}
    end
  end

  # Helper function to find and lock payment intent
  defp find_and_lock_payment_intent(payment_id, checkout_session_id) do
    import Ecto.Query
    alias Sparkline.Billing.PaymentIntent

    query =
      from(pi in PaymentIntent,
        where:
          (not is_nil(^payment_id) and pi.payment_id == ^payment_id) or
            (not is_nil(^checkout_session_id) and pi.checkout_session_id == ^checkout_session_id),
        lock: "FOR UPDATE"
      )

    Repo.one(query)
  end

  # Helper function to apply credits to workspace
  defp apply_credits_to_workspace(intent, payment_reference) do
    alias Sparkline.Billing.CreditLedgerRepository

    # Get package details to determine credits
    case ProductMapping.get_package_by_product_id(intent.product_id) do
      {:ok, package_id} ->
        case ProductMapping.get_credits(package_id) do
          {:ok, credits} ->
            # Apply credits using CreditLedgerRepository directly for control
            case CreditLedgerRepository.add_credit(
                   intent.workspace_id,
                   Decimal.new(credits),
                   "Credits purchased via Dodo - #{package_id} package",
                   %{
                     reference_type: "purchase",
                     reference_id: payment_reference,
                     metadata: %{
                       payment_intent_id: intent.id,
                       product_id: intent.product_id,
                       package_id: package_id,
                       provider: "dodo",
                       purchased_at: DateTime.utc_now()
                     },
                     idempotency_key: "dodo_#{payment_reference}"
                   }
                 ) do
              {:ok, new_balance} ->
                # Get the ledger entry ID for reference
                ledger_entry = get_latest_ledger_entry(intent.workspace_id)
                {:ok, ledger_entry.id, credits, new_balance}

              {:error, reason} ->
                {:error, reason}
            end

          {:error, reason} ->
            {:error, {:credits_lookup_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:package_lookup_failed, reason}}
    end
  end

  # Helper to get the latest ledger entry for a workspace
  defp get_latest_ledger_entry(workspace_id) do
    import Ecto.Query
    alias Sparkline.Billing.Schemas.CreditTransaction

    Repo.one!(
      from(ct in CreditTransaction,
        where: ct.workspace_id == ^workspace_id,
        order_by: [desc: ct.inserted_at],
        limit: 1
      )
    )
  end

  defp handle_payment_succeeded(payload) do
    Logger.info("💵 Processing payment.succeeded webhook")

    # Similar to checkout completed, extract product info
    product_id =
      get_in(payload, ["data", "product_id"]) ||
        get_in(payload, ["product_id"])

    if product_id do
      case ProductMapping.get_package_by_product_id(product_id) do
        {:ok, package_id} ->
          Logger.info("Payment succeeded for package",
            product_id: product_id,
            package_id: package_id
          )

          {:ok,
           %{
             processed: true,
             event_type: "payment.succeeded",
             product_id: product_id,
             package_id: package_id
           }}

        {:error, reason} ->
          Logger.error("Failed to find package for product_id",
            product_id: product_id,
            reason: inspect(reason)
          )

          {:error, :unknown_product_id}
      end
    else
      {:ok, %{processed: true, event_type: "payment.succeeded"}}
    end
  end

  defp handle_subscription_created(_payload) do
    Logger.info("Processing subscription.created webhook")
    # Subscription creation webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "subscription.created"}}
  end

  defp handle_subscription_updated(_payload) do
    Logger.info("Processing subscription.updated webhook")
    # Subscription update webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "subscription.updated"}}
  end

  defp handle_subscription_deleted(_payload) do
    Logger.info("Processing subscription.deleted webhook")
    # Subscription deletion webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "subscription.deleted"}}
  end

  defp handle_invoice_paid(_payload) do
    Logger.info("Processing invoice.paid webhook")
    # Invoice payment webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "invoice.paid"}}
  end

  defp handle_invoice_payment_failed(_payload) do
    Logger.info("Processing invoice.payment_failed webhook")
    # Payment failure webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "invoice.payment_failed"}}
  end

  defp handle_payment_method_attached(_payload) do
    Logger.info("Processing payment_method.attached webhook")
    # Payment method attachment webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "payment_method.attached"}}
  end

  defp handle_payment_method_detached(_payload) do
    Logger.info("Processing payment_method.detached webhook")
    # Payment method detachment webhook handling - requires Dodo SDK for full processing
    {:ok, %{processed: true, event_type: "payment_method.detached"}}
  end
end
