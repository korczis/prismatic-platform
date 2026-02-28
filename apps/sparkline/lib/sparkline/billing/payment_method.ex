defmodule Sparkline.Billing.PaymentMethod do
  @moduledoc """
  Payment method schema for workspace billing.
  """
  use Ecto.Schema
  import Ecto.Changeset

  @type t :: %__MODULE__{}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "payment_methods" do
    # Provider's payment method ID
    field :external_id, :string
    # card, bank_account, etc.
    field :type, :string
    field :is_default, :boolean, default: false
    # active, requires_action, processing, canceled
    field :status, :string

    # Card details (masked)
    # visa, mastercard, amex, etc.
    field :card_brand, :string
    field :card_last4, :string
    field :card_exp_month, :integer
    field :card_exp_year, :integer
    field :card_fingerprint, :string

    # Bank account details (masked)
    field :bank_name, :string
    field :bank_last4, :string
    # Masked except last 4
    field :bank_routing_number, :string

    # Billing address
    field :billing_name, :string
    field :billing_email, :string
    field :billing_phone, :string
    field :billing_address, :map, default: %{}

    field :metadata, :map, default: %{}

    belongs_to :workspace, Sparkline.Workspace.Workspace

    timestamps(type: :utc_datetime_usec)
  end

  @doc false
  def changeset(payment_method, attrs) do
    payment_method
    |> cast(attrs, [
      :workspace_id,
      :external_id,
      :type,
      :is_default,
      :status,
      :card_brand,
      :card_last4,
      :card_exp_month,
      :card_exp_year,
      :card_fingerprint,
      :bank_name,
      :bank_last4,
      :bank_routing_number,
      :billing_name,
      :billing_email,
      :billing_phone,
      :billing_address,
      :metadata
    ])
    |> validate_required([:workspace_id, :type, :status])
    |> validate_inclusion(:type, ["card", "bank_account", "paypal", "crypto"])
    |> validate_inclusion(:status, ["active", "requires_action", "processing", "canceled"])
    |> validate_card_fields()
    |> validate_bank_fields()
    |> foreign_key_constraint(:workspace_id)
  end

  defp validate_card_fields(changeset) do
    if get_field(changeset, :type) == "card" do
      changeset
      |> validate_required([:card_brand, :card_last4, :card_exp_month, :card_exp_year])
      |> validate_inclusion(:card_brand, [
        "visa",
        "mastercard",
        "amex",
        "discover",
        "diners",
        "jcb"
      ])
      |> validate_number(:card_exp_month, greater_than_or_equal_to: 1, less_than_or_equal_to: 12)
      |> validate_number(:card_exp_year, greater_than_or_equal_to: DateTime.utc_now().year)
    else
      changeset
    end
  end

  defp validate_bank_fields(changeset) do
    if get_field(changeset, :type) == "bank_account" do
      changeset
      |> validate_required([:bank_name, :bank_last4])
    else
      changeset
    end
  end
end
