defmodule PrismaticWeb.Billing.PaymentEvent do
  @moduledoc """
  Payment event schema for tracking all payment transactions.
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @valid_statuses ~w(succeeded failed pending processing canceled)

  schema "billing_payment_events" do
    belongs_to(:customer, PrismaticWeb.Billing.Customer)
    belongs_to(:subscription, PrismaticWeb.Billing.Subscription)

    field(:stripe_payment_intent_id, :string)
    field(:stripe_invoice_id, :string)
    field(:amount, :integer)
    field(:currency, :string)
    field(:status, :string)
    field(:payment_method, :string)
    field(:description, :string)
    field(:metadata, :map, default: %{})

    timestamps()
  end

  @spec changeset(term(), term()) :: term()
  def changeset(payment_event, attrs) do
    payment_event
    |> cast(attrs, [
      :customer_id,
      :subscription_id,
      :stripe_payment_intent_id,
      :stripe_invoice_id,
      :amount,
      :currency,
      :status,
      :payment_method,
      :description,
      :metadata
    ])
    |> validate_required([:customer_id, :amount, :currency, :status])
    |> validate_inclusion(:status, @valid_statuses)
    |> foreign_key_constraint(:customer_id)
    |> foreign_key_constraint(:subscription_id)
  end
end
