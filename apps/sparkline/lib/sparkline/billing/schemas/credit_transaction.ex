defmodule Sparkline.Billing.Schemas.CreditTransaction do
  @moduledoc """
  Schema for credit transaction ledger entries.

  Tracks all credit additions and deductions with double-entry bookkeeping principles
  for accurate balance tracking. Each transaction records the balance before and after
  to ensure consistency and enable reconciliation.

  ## Transaction Types
  - `credit`: Adds to the balance (purchases, refunds, adjustments)
  - `debit`: Subtracts from the balance (usage, charges)

  ## Reference Types
  - `invoice`: Credit consumed by analysis or API usage
  - `adjustment`: Manual balance adjustments
  - `purchase`: Credit purchases or plan upgrades
  - `refund`: Credits returned due to refunds

  ## Database Constraints
  - Unique index on idempotency_key (when not nil)
  - Check constraint: transaction_type IN ('debit', 'credit')
  - Check constraint: amount > 0
  - Check constraint: reference_type IN ('invoice', 'adjustment', 'purchase', 'refund')
  - Trigger: Validates balance calculations on insert
  """
  use Ecto.Schema
  import Ecto.Changeset

  alias Sparkline.Workspace.Workspace

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @transaction_types ~w(debit credit)
  @reference_types ~w(invoice adjustment purchase refund)

  schema "credit_transactions" do
    belongs_to :workspace, Workspace

    field :transaction_type, :string
    field :amount, :decimal
    field :balance_before, :decimal
    field :balance_after, :decimal
    field :description, :string
    field :reference_type, :string
    field :reference_id, :string
    field :metadata, :map, default: %{}
    field :idempotency_key, :string

    timestamps(type: :utc_datetime_usec, updated_at: false)
  end

  @doc """
  Changeset for creating or updating a credit transaction.

  ## Required Fields
  - workspace_id
  - transaction_type
  - amount
  - balance_before
  - balance_after

  ## Optional Fields
  - description
  - reference_type
  - reference_id
  - metadata
  - idempotency_key
  """
  def changeset(transaction, attrs) do
    transaction
    |> cast(attrs, [
      :workspace_id,
      :transaction_type,
      :amount,
      :balance_before,
      :balance_after,
      :description,
      :reference_type,
      :reference_id,
      :metadata,
      :idempotency_key
    ])
    |> validate_required([
      :workspace_id,
      :transaction_type,
      :amount,
      :balance_before,
      :balance_after
    ])
    |> validate_inclusion(:transaction_type, @transaction_types)
    |> validate_inclusion(:reference_type, @reference_types)
    |> validate_number(:amount, greater_than: 0)
    |> validate_balance_calculation()
    |> unique_constraint(:idempotency_key)
    |> foreign_key_constraint(:workspace_id)
  end

  # Validates that the balance calculation is correct based on transaction type.
  # For credits: balance_after should equal balance_before + amount
  # For debits: balance_after should equal balance_before - amount
  defp validate_balance_calculation(changeset) do
    case {get_field(changeset, :transaction_type), get_field(changeset, :amount),
          get_field(changeset, :balance_before), get_field(changeset, :balance_after)} do
      {"credit", amount, before_balance, after_balance}
      when not is_nil(amount) and not is_nil(before_balance) and not is_nil(after_balance) ->
        expected = Decimal.add(before_balance, amount)

        if Decimal.equal?(after_balance, expected) do
          changeset
        else
          add_error(
            changeset,
            :balance_after,
            "must equal balance_before + amount for credit transactions"
          )
        end

      {"debit", amount, before_balance, after_balance}
      when not is_nil(amount) and not is_nil(before_balance) and not is_nil(after_balance) ->
        expected = Decimal.sub(before_balance, amount)

        if Decimal.equal?(after_balance, expected) do
          changeset
        else
          add_error(
            changeset,
            :balance_after,
            "must equal balance_before - amount for debit transactions"
          )
        end

      _ ->
        changeset
    end
  end

  @doc """
  Returns available transaction types.
  """
  def transaction_types, do: @transaction_types

  @doc """
  Returns available reference types.
  """
  def reference_types, do: @reference_types
end
