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

  @types [:card, :bank_account, :sepa_debit, :ideal, :ach_debit]
  @card_brands [:visa, :mastercard, :amex, :discover, :diners, :jcb, :unionpay, :unknown]

  schema "payment_methods" do
    belongs_to(:tenant, Tenant)

    # Stripe integration
    field(:stripe_payment_method_id, :string)
    field(:stripe_customer_id, :string)

    # Payment method type
    field(:type, Ecto.Enum, values: @types)
    field(:is_default, :boolean, default: false)

    # Card details (for card type)
    field(:card_brand, Ecto.Enum, values: @card_brands)
    field(:card_last4, :string)
    field(:card_exp_month, :integer)
    field(:card_exp_year, :integer)
    field(:card_fingerprint, :string)
    field(:card_country, :string)

    # Bank account details (for bank_account type)
    field(:bank_account_last4, :string)
    field(:bank_name, :string)
    field(:bank_account_type, :string)
    field(:bank_routing_number, :string)

    # Verification status
    field(:verified, :boolean, default: false)
    field(:verification_method, :string)
    field(:verification_attempts, :integer, default: 0)
    field(:verified_at, :utc_datetime)

    # Billing details
    field(:billing_name, :string)
    field(:billing_email, :string)
    field(:billing_phone, :string)
    field(:billing_address_line1, :string)
    field(:billing_address_line2, :string)
    field(:billing_address_city, :string)
    field(:billing_address_state, :string)
    field(:billing_address_postal_code, :string)
    field(:billing_address_country, :string)

    # Status tracking
    field(:active, :boolean, default: true)
    field(:detached_at, :utc_datetime)
    field(:detachment_reason, :string)

    # Expiration alerts
    field(:expiration_alert_sent, :boolean, default: false)
    field(:expiration_alert_sent_at, :utc_datetime)

    # Metadata
    field(:metadata, :map, default: %{})

    timestamps(type: :utc_datetime)
  end

  @doc """
  Changeset for creating a payment method.
  """
  def changeset(payment_method, attrs) do
    payment_method
    |> cast(attrs, [
      :tenant_id,
      :stripe_payment_method_id,
      :stripe_customer_id,
      :type,
      :is_default,
      :card_brand,
      :card_last4,
      :card_exp_month,
      :card_exp_year,
      :card_fingerprint,
      :card_country,
      :bank_account_last4,
      :bank_name,
      :bank_account_type,
      :bank_routing_number,
      :verified,
      :verification_method,
      :verification_attempts,
      :verified_at,
      :billing_name,
      :billing_email,
      :billing_phone,
      :billing_address_line1,
      :billing_address_line2,
      :billing_address_city,
      :billing_address_state,
      :billing_address_postal_code,
      :billing_address_country,
      :active,
      :detached_at,
      :detachment_reason,
      :expiration_alert_sent,
      :expiration_alert_sent_at,
      :metadata
    ])
    |> validate_required([
      :tenant_id,
      :stripe_payment_method_id,
      :type
    ])
    |> validate_inclusion(:type, @types)
    |> validate_inclusion(:card_brand, @card_brands)
    |> validate_card_expiration()
    |> unique_constraint(:stripe_payment_method_id)
  end

  @doc """
  Marks payment method as default.
  """
  def mark_default(payment_method) do
    payment_method
    |> change()
    |> put_change(:is_default, true)
  end

  @doc """
  Marks payment method as detached.
  """
  def mark_detached(payment_method, reason \\ nil) do
    payment_method
    |> change()
    |> put_change(:active, false)
    |> put_change(:detached_at, DateTime.utc_now())
    |> put_change(:detachment_reason, reason)
  end

  @doc """
  Marks payment method as verified.
  """
  def mark_verified(payment_method, method \\ nil) do
    payment_method
    |> change()
    |> put_change(:verified, true)
    |> put_change(:verification_method, method)
    |> put_change(:verified_at, DateTime.utc_now())
  end

  @doc """
  Records expiration alert sent.
  """
  def record_expiration_alert(payment_method) do
    payment_method
    |> change()
    |> put_change(:expiration_alert_sent, true)
    |> put_change(:expiration_alert_sent_at, DateTime.utc_now())
  end

  @doc """
  Checks if card is expired.
  """
  def card_expired?(%__MODULE__{type: :card, card_exp_month: month, card_exp_year: year})
      when not is_nil(month) and not is_nil(year) do
    now = DateTime.utc_now()
    current_year = now.year
    current_month = now.month

    year < current_year || (year == current_year && month < current_month)
  end

  def card_expired?(_), do: false

  @doc """
  Checks if card expires soon (within 30 days).
  """
  def card_expiring_soon?(%__MODULE__{type: :card, card_exp_month: month, card_exp_year: year})
      when not is_nil(month) and not is_nil(year) do
    expiration_date = Date.new!(year, month, 1)
    days_until_expiration = Date.diff(expiration_date, Date.utc_today())

    days_until_expiration > 0 && days_until_expiration <= 30
  end

  def card_expiring_soon?(_), do: false

  @doc """
  Gets display name for payment method.
  """
  def display_name(%__MODULE__{type: :card, card_brand: brand, card_last4: last4})
      when not is_nil(brand) and not is_nil(last4) do
    "#{format_brand(brand)} •••• #{last4}"
  end

  def display_name(%__MODULE__{type: :bank_account, bank_name: bank, bank_account_last4: last4})
      when not is_nil(bank) and not is_nil(last4) do
    "#{bank} •••• #{last4}"
  end

  def display_name(%__MODULE__{type: type}) do
    type
    |> Atom.to_string()
    |> String.replace("_", " ")
    |> String.capitalize()
  end

  # Private functions

  defp validate_card_expiration(changeset) do
    type = get_field(changeset, :type)

    if type == :card do
      changeset
      |> validate_number(:card_exp_month, greater_than_or_equal_to: 1, less_than_or_equal_to: 12)
      |> validate_number(:card_exp_year, greater_than_or_equal_to: DateTime.utc_now().year)
    else
      changeset
    end
  end

  defp format_brand(brand) do
    case brand do
      :amex -> "American Express"
      :mastercard -> "Mastercard"
      :visa -> "Visa"
      :discover -> "Discover"
      :diners -> "Diners Club"
      :jcb -> "JCB"
      :unionpay -> "UnionPay"
      _ -> "Card"
    end
  end
end
