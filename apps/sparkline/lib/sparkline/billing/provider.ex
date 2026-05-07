defmodule Sparkline.Billing.Provider do
  @moduledoc """
  Behavior definition for billing providers.

  All payment providers must implement this interface to ensure
  consistent billing operations across different payment systems.
  """

  alias Sparkline.Workspace.Workspace
  alias Sparkline.Billing.{PaymentMethod, Subscription}

  @type error :: {:error, term()}

  # Subscription Management

  @callback create_subscription(
              workspace :: Workspace.t(),
              plan_id :: String.t(),
              payment_method_id :: String.t()
            ) :: {:ok, Subscription.t()} | error()

  @callback update_subscription(
              subscription :: Subscription.t(),
              new_plan_id :: String.t()
            ) :: {:ok, Subscription.t()} | error()

  @callback cancel_subscription(
              subscription :: Subscription.t(),
              immediate :: boolean()
            ) :: {:ok, Subscription.t()} | error()

  @callback reactivate_subscription(subscription :: Subscription.t()) ::
              {:ok, Subscription.t()} | error()

  @callback pause_subscription(subscription :: Subscription.t()) ::
              {:ok, Subscription.t()} | error()

  @callback resume_subscription(subscription :: Subscription.t()) ::
              {:ok, Subscription.t()} | error()

  # Payment Method Management

  @callback create_payment_method(
              workspace :: Workspace.t(),
              payment_details :: map()
            ) :: {:ok, PaymentMethod.t()} | error()

  @callback delete_payment_method(payment_method :: PaymentMethod.t()) ::
              {:ok, PaymentMethod.t()} | error()

  @callback set_default_payment_method(
              workspace :: Workspace.t(),
              payment_method :: PaymentMethod.t()
            ) :: {:ok, PaymentMethod.t()} | error()

  @callback list_payment_methods(workspace :: Workspace.t()) ::
              {:ok, list(PaymentMethod.t())} | error()

  # Invoice Management

  @callback create_invoice(
              workspace :: Workspace.t(),
              line_items :: list(map())
            ) :: {:ok, map()} | error()

  @callback retrieve_invoice(invoice_id :: String.t()) :: {:ok, map()} | error()

  @callback list_invoices(
              workspace :: Workspace.t(),
              start_date :: DateTime.t(),
              end_date :: DateTime.t()
            ) :: {:ok, list(map())} | error()

  @callback void_invoice(invoice_id :: String.t()) :: {:ok, map()} | error()

  # Payment Processing

  @callback charge_payment_method(
              payment_method :: PaymentMethod.t(),
              amount :: Decimal.t(),
              currency :: String.t(),
              description :: String.t()
            ) :: {:ok, map()} | error()

  @callback refund_charge(
              charge_id :: String.t(),
              amount :: Decimal.t() | nil,
              reason :: String.t() | nil
            ) :: {:ok, map()} | error()

  @callback list_payments(
              workspace :: Workspace.t(),
              start_date :: DateTime.t(),
              end_date :: DateTime.t()
            ) :: {:ok, list(map())} | error()

  # Webhook Processing

  @callback process_webhook(
              payload :: map(),
              signature :: String.t() | nil
            ) :: {:ok, map()} | error()

  @callback verify_webhook_signature(
              payload :: binary(),
              signature :: String.t()
            ) :: :ok | {:error, :invalid_signature}

  # Customer Management

  @callback create_customer(workspace :: Workspace.t()) :: {:ok, map()} | error()

  @callback update_customer(
              customer_id :: String.t(),
              updates :: map()
            ) :: {:ok, map()} | error()

  @callback delete_customer(customer_id :: String.t()) :: {:ok, map()} | error()

  # Usage Reporting

  @callback report_usage(
              subscription :: Subscription.t(),
              usage_data :: map()
            ) :: {:ok, map()} | error()

  @callback get_usage_records(
              subscription :: Subscription.t(),
              start_date :: DateTime.t(),
              end_date :: DateTime.t()
            ) :: {:ok, list(map())} | error()

  # Plan Management

  @callback list_plans() :: {:ok, list(map())} | error()

  @callback get_plan(plan_id :: String.t()) :: {:ok, map()} | error()

  # Checkout Sessions

  @callback create_checkout_session(
              workspace :: Workspace.t(),
              plan_id :: String.t(),
              success_url :: String.t(),
              cancel_url :: String.t()
            ) :: {:ok, map()} | error()

  @callback retrieve_checkout_session(session_id :: String.t()) :: {:ok, map()} | error()

  # Portal Sessions

  @callback create_portal_session(
              workspace :: Workspace.t(),
              return_url :: String.t()
            ) :: {:ok, map()} | error()
end
