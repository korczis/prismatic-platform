defmodule Sparkline.Billing.Invoice do
  @moduledoc """
  Invoice schema for workspace billing records.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "invoices" do
    # Provider's invoice ID
    field :external_id, :string
    field :invoice_number, :string
    # draft, open, paid, void, uncollectible
    field :status, :string
    field :amount_due, :decimal
    field :amount_paid, :decimal
    field :amount_remaining, :decimal
    field :currency, :string, default: "USD"

    # Dates
    field :period_start, :utc_datetime
    field :period_end, :utc_datetime
    field :due_date, :utc_datetime
    field :paid_at, :utc_datetime
    field :voided_at, :utc_datetime

    # Payment details
    field :payment_intent_id, :string
    field :charge_id, :string
    field :payment_method_id, :binary_id

    # Line items stored as JSON
    field :line_items, {:array, :map}, default: []
    field :tax_amounts, {:array, :map}, default: []
    field :discounts, {:array, :map}, default: []

    # PDF and receipt
    field :pdf_url, :string
    field :receipt_url, :string
    field :hosted_invoice_url, :string

    field :metadata, :map, default: %{}

    belongs_to :workspace, Sparkline.Workspace.Workspace
    belongs_to :subscription, Sparkline.Billing.Subscription

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(invoice, attrs) do
    invoice
    |> cast(attrs, [
      :workspace_id,
      :subscription_id,
      :external_id,
      :invoice_number,
      :status,
      :amount_due,
      :amount_paid,
      :amount_remaining,
      :currency,
      :period_start,
      :period_end,
      :due_date,
      :paid_at,
      :voided_at,
      :payment_intent_id,
      :charge_id,
      :payment_method_id,
      :line_items,
      :tax_amounts,
      :discounts,
      :pdf_url,
      :receipt_url,
      :hosted_invoice_url,
      :metadata
    ])
    |> validate_required([:workspace_id, :status, :amount_due, :currency])
    |> validate_inclusion(:status, ["draft", "open", "paid", "void", "uncollectible"])
    |> validate_number(:amount_due, greater_than_or_equal_to: 0)
    |> validate_number(:amount_paid, greater_than_or_equal_to: 0)
    |> validate_number(:amount_remaining, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:workspace_id)
    |> foreign_key_constraint(:subscription_id)
  end
end
