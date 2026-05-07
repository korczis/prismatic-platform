defmodule SparklineWeb.Api.V1.BillingJSON do
  @moduledoc """
  JSON rendering for billing endpoints.
  """

  alias Sparkline.Billing.{Invoice, PaymentMethod, Subscription}

  @doc """
  Renders subscription details.
  """
  def subscription(%{subscription: subscription}) do
    %{
      data: subscription_data(subscription)
    }
  end

  @doc """
  Renders list of invoices.
  """
  def invoices(%{invoices: invoices}) do
    %{
      data: Enum.map(invoices, &invoice_summary/1)
    }
  end

  @doc """
  Renders invoice details.
  """
  def invoice(%{invoice: invoice}) do
    %{
      data: invoice_data(invoice)
    }
  end

  @doc """
  Renders list of payment methods.
  """
  def payment_methods(%{payment_methods: methods}) do
    %{
      data: Enum.map(methods, &payment_method_data/1)
    }
  end

  @doc """
  Renders payment method details.
  """
  def payment_method(%{payment_method: method}) do
    %{
      data: payment_method_data(method)
    }
  end

  # Private helper functions

  defp subscription_data(%Subscription{} = subscription) do
    %{
      id: subscription.id,
      plan_id: subscription.plan_id,
      status: subscription.status,
      current_period_start: format_datetime(subscription.current_period_start),
      current_period_end: format_datetime(subscription.current_period_end),
      trial_ends_at: format_datetime(subscription.trial_ends_at),
      cancel_at_period_end: subscription.cancel_at_period_end,
      canceled_at: format_datetime(subscription.canceled_at),
      amount: subscription.amount,
      currency: subscription.currency,
      interval: subscription.interval,
      interval_count: subscription.interval_count,
      metadata: subscription.metadata || %{},
      created_at: format_datetime(subscription.inserted_at),
      updated_at: format_datetime(subscription.updated_at)
    }
  end

  defp invoice_summary(%Invoice{} = invoice) do
    %{
      id: invoice.id,
      number: invoice.invoice_number,
      status: invoice.status,
      amount_due: invoice.amount_due,
      amount_paid: invoice.amount_paid,
      currency: invoice.currency,
      due_date: format_datetime(invoice.due_date),
      created_at: format_datetime(invoice.inserted_at)
    }
  end

  defp invoice_data(%Invoice{} = invoice) do
    invoice
    |> invoice_summary()
    |> Map.merge(%{
      period_start: format_datetime(invoice.period_start),
      period_end: format_datetime(invoice.period_end),
      paid_at: format_datetime(invoice.paid_at),
      line_items: invoice.line_items || [],
      metadata: invoice.metadata || %{}
    })
  end

  defp payment_method_data(%PaymentMethod{} = method) do
    %{
      id: method.id,
      type: method.type,
      last4: method.card_last4,
      brand: method.card_brand,
      exp_month: method.card_exp_month,
      exp_year: method.card_exp_year,
      is_default: method.is_default,
      created_at: format_datetime(method.inserted_at)
    }
  end

  defp format_datetime(nil), do: nil
  defp format_datetime(datetime), do: DateTime.to_iso8601(datetime)
end
