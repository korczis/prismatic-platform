defmodule PrismaticWeb.Billing.Schemas.PaymentMethod do
  @moduledoc """
  Payment method schema for tracking customer payment sources.

  Synced with Stripe payment methods to provide:
  - Credit/debit card management
  - ACH/bank account tracking
  - Default payment method selection
  - Payment method verification status
  - Card expiration tracking and alerts
  """

  use Ecto.Schema

  import Ecto.Changeset

  alias PrismaticWeb.Tenants.Tenant

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "payment_methods" do
    belongs_to(:tenant, Tenant)
    belongs_to(:subscription, PrismaticWeb.Billing.Subscription)

    # Stripe integration
    field(:stripe_payment_method_id, :string)
    field(:stripe_customer_id, :string)

    # Payment method type
    field(:type, :string)
    field(:is_default, :boolean, default: false)

    # Card details (for card type)
    field(:brand, :string)
    field(:last4, :string)
    field(:exp_month, :integer)
    field(:exp_year, :integer)

    # Bank account details (for bank_account type)
    field(:bank_name, :string)
    field(:account_holder_type, :string)
    field(:routing_number, :string)

    # Verification status
    field(:is_verified, :boolean, default: false)

    # Billing details
    field(:billing_name, :string)
    field(:billing_email, :string)
    field(:billing_address_line1, :string)
    field(:billing_address_line2, :string)
    field(:billing_city, :string)
    field(:billing_state, :string)
    field(:billing_postal_code, :string)
    field(:billing_country, :string)

    # Status tracking
    field(:status, :string, default: "active")

    # Usage tracking
    field(:last_used_at, :naive_datetime)
    field(:expires_at, :naive_datetime)

    # Metadata
    field(:metadata, :map, default: %{})

    timestamps()
  end

  @type t :: %__MODULE__{
          id: binary() | nil,
          tenant_id: binary() | nil,
          subscription_id: binary() | nil,
          stripe_payment_method_id: String.t() | nil,
          stripe_customer_id: String.t() | nil,
          type: String.t() | nil,
          is_default: boolean(),
          brand: String.t() | nil,
          last4: String.t() | nil,
          exp_month: integer() | nil,
          exp_year: integer() | nil,
          bank_name: String.t() | nil,
          account_holder_type: String.t() | nil,
          routing_number: String.t() | nil,
          is_verified: boolean(),
          billing_name: String.t() | nil,
          billing_email: String.t() | nil,
          billing_address_line1: String.t() | nil,
          billing_address_line2: String.t() | nil,
          billing_city: String.t() | nil,
          billing_state: String.t() | nil,
          billing_postal_code: String.t() | nil,
          billing_country: String.t() | nil,
          status: String.t(),
          last_used_at: NaiveDateTime.t() | nil,
          expires_at: NaiveDateTime.t() | nil,
          metadata: map(),
          tenant: term(),
          subscription: term(),
          inserted_at: NaiveDateTime.t() | nil,
          updated_at: NaiveDateTime.t() | nil
        }

  @doc """
  Changeset for creating a payment method.
  """
  @spec changeset(term(), term()) :: term()
  def changeset(payment_method, attrs) do
    payment_method
    |> cast(attrs, [
      :tenant_id,
      :subscription_id,
      :stripe_payment_method_id,
      :stripe_customer_id,
      :type,
      :is_default,
      :brand,
      :last4,
      :exp_month,
      :exp_year,
      :bank_name,
      :account_holder_type,
      :routing_number,
      :is_verified,
      :billing_name,
      :billing_email,
      :billing_address_line1,
      :billing_address_line2,
      :billing_city,
      :billing_state,
      :billing_postal_code,
      :billing_country,
      :status,
      :last_used_at,
      :expires_at,
      :metadata
    ])
    |> validate_required([
      :tenant_id,
      :stripe_payment_method_id,
      :stripe_customer_id,
      :type
    ])
    |> validate_card_expiration()
    |> unique_constraint(:stripe_payment_method_id)
  end

  @doc """
  Marks payment method as default.
  """
  @spec mark_default(term()) :: term()
  def mark_default(payment_method) do
    payment_method
    |> change()
    |> put_change(:is_default, true)
  end

  @doc """
  Marks payment method as inactive.
  """
  @spec mark_inactive(term()) :: term()
  def mark_inactive(payment_method) do
    payment_method
    |> change()
    |> put_change(:status, "inactive")
  end

  @doc """
  Marks payment method as verified.
  """
  @spec mark_verified(term()) :: term()
  def mark_verified(payment_method) do
    payment_method
    |> change()
    |> put_change(:is_verified, true)
  end

  @doc """
  Checks if card is expired.
  """
  def card_expired?(%__MODULE__{type: "card", exp_month: month, exp_year: year})
      when not is_nil(month) and not is_nil(year) do
    now = DateTime.truncate(DateTime.utc_now(), :second)
    current_year = now.year
    current_month = now.month

    year < current_year || (year == current_year && month < current_month)
  end

  def card_expired?(_), do: false

  @doc """
  Checks if card expires soon (within 30 days).
  """
  def card_expiring_soon?(%__MODULE__{type: "card", exp_month: month, exp_year: year})
      when not is_nil(month) and not is_nil(year) do
    expiration_date = Date.new!(year, month, 1)
    days_until_expiration = Date.diff(expiration_date, Date.utc_today())

    days_until_expiration > 0 && days_until_expiration <= 30
  end

  def card_expiring_soon?(_), do: false

  @doc """
  Gets display name for payment method.
  """
  def display_name(%__MODULE__{type: "card", brand: brand, last4: last4})
      when not is_nil(brand) and not is_nil(last4) do
    "#{brand} •••• #{last4}"
  end

  def display_name(%__MODULE__{type: "bank_account", bank_name: bank}) when not is_nil(bank) do
    bank
  end

  @spec display_name(t()) :: String.t()
  def display_name(%__MODULE__{type: type}) do
    type
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  # Private functions

  defp validate_card_expiration(changeset) do
    type = get_field(changeset, :type)

    if type == "card" do
      changeset
      |> validate_number(:exp_month, greater_than_or_equal_to: 1, less_than_or_equal_to: 12)
      |> validate_number(:exp_year, greater_than_or_equal_to: DateTime.truncate(DateTime.utc_now(), :second).year)
    else
      changeset
    end
  end
end
