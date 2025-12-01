defmodule PrismaticWeb.Billing.Schemas.Invoice do
  @moduledoc """
  Invoice schema for tracking billing invoices and payment history.

  Synced with Stripe invoices to provide:
  - Invoice history and PDF downloads
  - Payment tracking and status
  - Line items and pricing breakdown
  - Tax and discount calculations
  - Dunning management for failed payments
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Billing.Subscription
  alias PrismaticWeb.Tenants.Tenant

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "invoices" do
    belongs_to(:tenant, Tenant)
    belongs_to(:subscription, Subscription)

    # Stripe integration
    field(:stripe_invoice_id, :string)
    field(:stripe_payment_intent_id, :string)
    field(:stripe_charge_id, :string)

    # Invoice details
    field(:invoice_number, :string)
    field(:status, :string)
    field(:paid, :boolean, default: false)
    field(:invoice_pdf_url, :string)
    field(:hosted_invoice_url, :string)

    # Dates (timestamp(0) - no microseconds)
    field(:due_date, :naive_datetime)
    field(:paid_at, :naive_datetime)

    # Period covered (timestamp(0) - no microseconds)
    field(:period_start, :naive_datetime)
    field(:period_end, :naive_datetime)

    # Amounts (in cents)
    field(:subtotal_cents, :integer)
    field(:tax_cents, :integer, default: 0)
    field(:discount_cents, :integer, default: 0)
    field(:total_cents, :integer)
    field(:amount_paid_cents, :integer, default: 0)
    field(:amount_due_cents, :integer)
    field(:amount_remaining_cents, :integer)
    field(:currency, :string, default: "USD")

    # Line items (stored as JSON for flexibility)
    field(:line_items, :map, default: %{})

    # Payment tracking (timestamp(0) - no microseconds)
    field(:attempt_count, :integer, default: 0)
    field(:next_payment_attempt_at, :naive_datetime)

    # Metadata
    field(:metadata, :map, default: %{})

    timestamps()
  end

  @doc """
  Changeset for creating an invoice.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(invoice, attrs) do
    invoice
    |> cast(attrs, [
      :tenant_id,
      :subscription_id,
      :stripe_invoice_id,
      :stripe_payment_intent_id,
      :stripe_charge_id,
      :invoice_number,
      :status,
      :paid,
      :invoice_pdf_url,
      :hosted_invoice_url,
      :due_date,
      :paid_at,
      :period_start,
      :period_end,
      :subtotal_cents,
      :tax_cents,
      :discount_cents,
      :total_cents,
      :amount_paid_cents,
      :amount_due_cents,
      :amount_remaining_cents,
      :currency,
      :line_items,
      :attempt_count,
      :next_payment_attempt_at,
      :metadata
    ])
    |> validate_required([
      :stripe_invoice_id,
      :status,
      :period_start,
      :period_end,
      :total_cents,
      :subtotal_cents,
      :amount_due_cents
    ])
    |> validate_number(:subtotal_cents, greater_than_or_equal_to: 0)
    |> validate_number(:tax_cents, greater_than_or_equal_to: 0)
    |> validate_number(:discount_cents, greater_than_or_equal_to: 0)
    |> validate_number(:total_cents, greater_than_or_equal_to: 0)
    |> validate_number(:attempt_count, greater_than_or_equal_to: 0)
    |> unique_constraint(:stripe_invoice_id)
  end

  @doc """
  Marks invoice as paid.
  """
  @spec mark_paid(term(), term()) :: term()
  def mark_paid(invoice, paid_at \\ nil) do
    now = paid_at || NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)

    invoice
    |> change()
    |> put_change(:status, "paid")
    |> put_change(:paid, true)
    |> put_change(:paid_at, now)
    |> put_change(:amount_paid_cents, invoice.total_cents)
    |> put_change(:amount_remaining_cents, 0)
  end

  @doc """
  Marks invoice as void.
  """
  @spec mark_void(term()) :: term()
  def mark_void(invoice) do
    invoice
    |> change()
    |> put_change(:status, "void")
  end

  @doc """
  Records a failed payment attempt.
  """
  @spec record_payment_failure(term()) :: term()
  def record_payment_failure(invoice) do
    now = NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)

    invoice
    |> change()
    |> put_change(:attempt_count, invoice.attempt_count + 1)
    |> put_change(:next_payment_attempt_at, NaiveDateTime.add(now, 24 * 3600, :second))
  end

  @doc """
  Checks if invoice is overdue.
  """
  def overdue?(%__MODULE__{status: status, due_date: due_date}) when status == "open" and not is_nil(due_date) do
    now = NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)
    NaiveDateTime.after?(now, due_date)
  end

  def overdue?(_), do: false

  @doc """
  Calculates days overdue.
  """
  @spec days_overdue(term()) :: term()
  def days_overdue(%__MODULE__{} = invoice) do
    if overdue?(invoice) do
      now = NaiveDateTime.utc_now() |> DateTime.truncate(:second) |> NaiveDateTime.truncate(:second)
      NaiveDateTime.diff(now, invoice.due_date, :day)
    else
      0
    end
  end
end
