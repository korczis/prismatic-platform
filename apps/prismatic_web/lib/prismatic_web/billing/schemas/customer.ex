defmodule PrismaticWeb.Billing.Customer do
  @moduledoc """
  Customer schema for Stripe billing integration.

  Stores customer information synced from Stripe, including contact details
  and metadata. Each customer is uniquely identified by their email and
  Stripe customer ID.

  ## Fields

  - `id`: UUID primary key
  - `email`: Customer email (unique, required)
  - `stripe_customer_id`: Stripe customer ID (unique, required)
  - `name`: Customer full name (optional)
  - `phone`: Customer phone number (optional)
  - `metadata`: Additional custom metadata

  ## Indexes

  - Unique index on `email`
  - Unique index on `stripe_customer_id`

  ## Associations

  - `has_many :subscriptions` - Customer subscriptions
  - `has_many :payment_events` - Payment transaction history
  - `has_many :audit_logs` - Compliance audit logs
  """

  use Ecto.Schema

  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "billing_customers" do
    field(:email, :string)
    field(:stripe_customer_id, :string)
    field(:name, :string)
    field(:phone, :string)
    field(:metadata, :map, default: %{})

    # Associations (payment_events and audit_logs have customer_id FK)
    has_many(:payment_events, PrismaticWeb.Billing.PaymentEvent,
      foreign_key: :customer_id)
    has_many(:audit_logs, PrismaticWeb.Billing.Schemas.AuditLog,
      foreign_key: :customer_id)

    # Note: Subscription schema uses stripe_customer_id (string) instead of customer_id FK
    # If needed in future, add belongs_to(:customer, Customer) to Subscription schema

    timestamps()
  end

  @doc """
  Changeset for creating a new customer.

  Required fields: email, stripe_customer_id
  """
  @spec changeset(term(), term()) :: term()
  def changeset(customer, attrs) do
    customer
    |> cast(attrs, [:email, :stripe_customer_id, :name, :phone, :metadata])
    |> validate_required([:email, :stripe_customer_id])
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must be a valid email")
    |> unique_constraint(:email)
    |> unique_constraint(:stripe_customer_id)
  end

  @doc """
  Changeset for updating an existing customer.

  Allows updating all fields except stripe_customer_id and email.
  """
  @spec update_changeset(term(), term()) :: {:ok, term()} | {:error, term()}
  def update_changeset(customer, attrs) do
    cast(customer, attrs, [:name, :phone, :metadata])
  end
end
