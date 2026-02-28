defmodule SparklineWeb.Api.V1.BillingView do
  @moduledoc """
  View for rendering billing-related JSON responses.
  """

  def render("subscription.json", %{subscription: subscription}) do
    %{
      subscription: render_subscription(subscription)
    }
  end

  def render("invoices.json", %{invoices: invoices}) do
    %{
      invoices: Enum.map(invoices, &render_invoice/1)
    }
  end

  def render("invoice.json", %{invoice: invoice}) do
    %{
      invoice: render_invoice(invoice)
    }
  end

  def render("payment_methods.json", %{payment_methods: methods}) do
    %{
      payment_methods: Enum.map(methods, &render_payment_method/1)
    }
  end

  def render("payment_method.json", %{payment_method: method}) do
    %{
      payment_method: render_payment_method(method)
    }
  end

  defp render_subscription(subscription) do
    %{
      id: subscription.id,
      external_id: subscription.external_id,
      plan_id: subscription.plan_id,
      status: subscription.status,
      trial_ends_at: subscription.trial_ends_at,
      current_period_start: subscription.current_period_start,
      current_period_end: subscription.current_period_end,
      canceled_at: subscription.canceled_at,
      cancel_at_period_end: subscription.cancel_at_period_end,
      amount: subscription.amount,
      currency: subscription.currency,
      interval: subscription.interval,
      interval_count: subscription.interval_count,
      created_at: subscription.inserted_at,
      updated_at: subscription.updated_at
    }
  end

  defp render_invoice(invoice) do
    %{
      id: invoice.id,
      external_id: invoice.external_id,
      invoice_number: invoice.invoice_number,
      status: invoice.status,
      amount_due: invoice.amount_due,
      amount_paid: invoice.amount_paid,
      amount_remaining: invoice.amount_remaining,
      currency: invoice.currency,
      period_start: invoice.period_start,
      period_end: invoice.period_end,
      due_date: invoice.due_date,
      paid_at: invoice.paid_at,
      pdf_url: invoice.pdf_url,
      hosted_invoice_url: invoice.hosted_invoice_url,
      line_items: invoice.line_items,
      created_at: invoice.inserted_at
    }
  end

  defp render_payment_method(method) do
    base = %{
      id: method.id,
      type: method.type,
      is_default: method.is_default,
      status: method.status,
      created_at: method.inserted_at
    }

    case method.type do
      "card" ->
        Map.merge(base, %{
          card_brand: method.card_brand,
          card_last4: method.card_last4,
          card_exp_month: method.card_exp_month,
          card_exp_year: method.card_exp_year
        })

      "bank_account" ->
        Map.merge(base, %{
          bank_name: method.bank_name,
          bank_last4: method.bank_last4
        })

      _ ->
        base
    end
  end
end
