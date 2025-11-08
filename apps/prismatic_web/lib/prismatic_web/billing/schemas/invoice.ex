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

  @statuses [
    :draft,
    :open,
    :paid,
    :void,
    :uncollectible
  ]

  schema "invoices" do
    belongs_to(:tenant, Tenant)
    belongs_to(:subscription, Subscription)

    # Stripe integration
    field(:stripe_invoice_id, :string)
    field(:stripe_customer_id, :string)
    field(:stripe_subscription_id, :string)
    field(:stripe_payment_intent_id, :string)

    # Invoice details
    field(:invoice_number, :string)
    field(:status, Ecto.Enum, values: @statuses)
    field(:invoice_pdf_url, :string)
    field(:hosted_invoice_url, :string)

    # Dates
    field(:invoice_date, :utc_datetime)
    field(:due_date, :utc_datetime)
    field(:paid_at, :utc_datetime)
    field(:voided_at, :utc_datetime)

    # Period covered
    field(:period_start, :utc_datetime)
    field(:period_end, :utc_datetime)

    # Amounts (in cents)
    field(:subtotal_cents, :integer)
    field(:tax_cents, :integer, default: 0)
    field(:discount_cents, :integer, default: 0)
    field(:total_cents, :integer)
    field(:amount_paid_cents, :integer, default: 0)
    field(:amount_due_cents, :integer)
    field(:amount_remaining_cents, :integer)
    field(:currency, :string, default: "USD")

    # Tax details
    field(:tax_percent, :decimal)
    field(:tax_id, :string)
    field(:tax_exempt, :boolean, default: false)

    # Discount details
    field(:discount_code, :string)
    field(:discount_percent, :decimal)

    # Line items (stored as JSON for flexibility)
    field(:line_items, :map, default: %{})

    # Payment tracking
    field(:payment_attempts, :integer, default: 0)
    field(:last_payment_attempt, :utc_datetime)
    field(:next_payment_attempt, :utc_datetime)
    field(:payment_error_message, :string)

    # Dunning management
    field(:dunning_level, :integer, default: 0)
    field(:dunning_emails_sent, :integer, default: 0)
    field(:last_dunning_email_sent_at, :utc_datetime)

    # Metadata
    field(:metadata, :map, default: %{})
    field(:notes, :string)

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating an invoice.
  """
  def changeset(invoice, attrs) do
    invoice
    |> cast(attrs, [
      :tenant_id,
      :subscription_id,
      :stripe_invoice_id,
      :stripe_customer_id,
      :stripe_subscription_id,
      :stripe_payment_intent_id,
      :invoice_number,
      :status,
      :invoice_pdf_url,
      :hosted_invoice_url,
      :invoice_date,
      :due_date,
      :paid_at,
      :voided_at,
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
      :tax_percent,
      :tax_id,
      :tax_exempt,
      :discount_code,
      :discount_percent,
      :line_items,
      :payment_attempts,
      :last_payment_attempt,
      :next_payment_attempt,
      :payment_error_message,
      :dunning_level,
      :dunning_emails_sent,
      :last_dunning_email_sent_at,
      :metadata,
      :notes
    ])
    |> validate_required([
      :stripe_invoice_id,
      :status,
      :invoice_date,
      :total_cents
    ])
    |> validate_inclusion(:status, @statuses)
    |> validate_number(:subtotal_cents, greater_than_or_equal_to: 0)
    |> validate_number(:tax_cents, greater_than_or_equal_to: 0)
    |> validate_number(:discount_cents, greater_than_or_equal_to: 0)
    |> validate_number(:total_cents, greater_than_or_equal_to: 0)
    |> validate_number(:payment_attempts, greater_than_or_equal_to: 0)
    |> validate_number(:dunning_level, greater_than_or_equal_to: 0, less_than_or_equal_to: 3)
    |> unique_constraint(:stripe_invoice_id)
  end

  @doc """
  Marks invoice as paid.
  """
  def mark_paid(invoice, paid_at \\ nil) do
    invoice
    |> change()
    |> put_change(:status, :paid)
    |> put_change(:paid_at, paid_at || DateTime.utc_now())
    |> put_change(:amount_paid_cents, invoice.total_cents)
    |> put_change(:amount_remaining_cents, 0)
  end

  @doc """
  Marks invoice as void.
  """
  def mark_void(invoice) do
    invoice
    |> change()
    |> put_change(:status, :void)
    |> put_change(:voided_at, DateTime.utc_now())
  end

  @doc """
  Records a failed payment attempt.
  """
  def record_payment_failure(invoice, error_message) do
    invoice
    |> change()
    |> put_change(:payment_attempts, invoice.payment_attempts + 1)
    |> put_change(:last_payment_attempt, DateTime.utc_now())
    |> put_change(:payment_error_message, error_message)
    |> increment_dunning_level()
  end

  @doc """
  Records dunning email sent.
  """
  def record_dunning_email(invoice) do
    invoice
    |> change()
    |> put_change(:dunning_emails_sent, invoice.dunning_emails_sent + 1)
    |> put_change(:last_dunning_email_sent_at, DateTime.utc_now())
  end

  @doc """
  Checks if invoice is overdue.
  """
  def overdue?(%__MODULE__{status: status, due_date: due_date}) when status == :open do
    DateTime.after?(DateTime.utc_now(), due_date)
  end

  def overdue?(_), do: false

  @doc """
  Calculates days overdue.
  """
  def days_overdue(%__MODULE__{} = invoice) do
    if overdue?(invoice) do
      DateTime.diff(DateTime.utc_now(), invoice.due_date, :day)
    else
      0
    end
  end

  # Private functions

  defp increment_dunning_level(changeset) do
    current_level = get_field(changeset, :dunning_level)
    new_level = min(current_level + 1, 3)
    put_change(changeset, :dunning_level, new_level)
  end
end
