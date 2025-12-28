defmodule PrismaticWeb.Billing.CheckoutController do
  @moduledoc """
  Checkout flow controller for TASK F.2 and F.3 - Dodo payment success/cancel handling.

  Handles the success and cancel URLs from Dodo Payments checkout flow.

  SAFETY RULES (TASK F):
  - NO automatic charges or upgrades
  - ALL writes must be idempotent
  - Never delete or mutate Stripe subscriptions
  - Dodo subscriptions govern Hawkeye entitlements only
  """

  use PrismaticWeb, :controller

  require Logger

  @doc """
  Success handler for checkout completion (TASK F.2 + F.3).

  URL: GET /billing/checkout/success?checkout_id=...

  This endpoint is called by Dodo after successful payment.
  At this stage, we redirect to billing UI with success message.

  The actual subscription creation happens via webhook (TASK F.3).
  """
  def success(conn, %{"checkout_id" => checkout_id} = params) do
    Logger.info("[CheckoutController] Checkout success callback received",
      checkout_id: checkout_id,
      params: inspect(params)
    )

    # TASK F.2: NO writes to DB at this stage - webhook handles that
    # Just redirect to billing with success message

    conn
    |> put_flash(:info, "Payment successful! Your subscription is being activated.")
    |> redirect(to: ~p"/billing?checkout_success=#{checkout_id}")
  end

  def success(conn, params) do
    Logger.warning("[CheckoutController] Success callback without checkout_id",
      params: inspect(params)
    )

    conn
    |> put_flash(:error, "Invalid checkout completion. Please try again.")
    |> redirect(to: ~p"/billing")
  end

  @doc """
  Cancel handler for checkout cancellation (TASK F.2).

  URL: GET /billing/checkout/cancel

  This endpoint is called when user cancels Dodo checkout.
  """
  def cancel(conn, params) do
    Logger.info("[CheckoutController] Checkout cancelled by user",
      params: inspect(params)
    )

    # TASK F.6: Cancel flow causes NO state change
    conn
    |> put_flash(:info, "No changes made. You can try upgrading again anytime.")
    |> redirect(to: ~p"/billing")
  end
end
