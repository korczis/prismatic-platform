defmodule Sparkline.Repo.Migrations.CreateCreditTransactions do
  use Ecto.Migration

  def change do
    # Credit transactions table for ledger-based accounting
    create table(:credit_transactions, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :workspace_id, references(:workspaces, type: :binary_id, on_delete: :restrict),
        null: false

      # Transaction details
      # debit, credit
      add :transaction_type, :string, null: false
      add :amount, :decimal, precision: 10, scale: 2, null: false
      add :balance_before, :decimal, precision: 10, scale: 2, null: false
      add :balance_after, :decimal, precision: 10, scale: 2, null: false
      add :description, :text

      # Reference tracking
      # invoice, adjustment, purchase, refund
      add :reference_type, :string
      # ID of related entity
      add :reference_id, :string

      # Metadata and idempotency
      add :metadata, :map, default: %{}
      add :idempotency_key, :string

      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    # Indexes for performance
    create index(:credit_transactions, [:workspace_id])
    create index(:credit_transactions, [:workspace_id, :inserted_at])
    create index(:credit_transactions, [:reference_type, :reference_id])

    create unique_index(:credit_transactions, [:idempotency_key],
             where: "idempotency_key IS NOT NULL"
           )

    # Add check constraint for valid transaction types
    create constraint(:credit_transactions, :valid_transaction_type,
             check: "transaction_type IN ('debit', 'credit')"
           )

    # Add check constraint for positive amounts
    create constraint(:credit_transactions, :positive_amount, check: "amount > 0")

    # Add check constraint for valid reference types
    create constraint(:credit_transactions, :valid_reference_type,
             check:
               "reference_type IS NULL OR reference_type IN ('invoice', 'adjustment', 'purchase', 'refund')"
           )

    # Create trigger to ensure balance consistency
    execute """
            CREATE OR REPLACE FUNCTION validate_credit_transaction_balance() RETURNS trigger AS $$
            DECLARE
              expected_balance DECIMAL(10,2);
            BEGIN
              -- For debit, balance_after should be balance_before - amount
              IF NEW.transaction_type = 'debit' THEN
                expected_balance := NEW.balance_before - NEW.amount;
                IF NEW.balance_after != expected_balance THEN
                  RAISE EXCEPTION 'Invalid balance calculation for debit: expected %, got %',
                                  expected_balance, NEW.balance_after;
                END IF;
              -- For credit, balance_after should be balance_before + amount
              ELSIF NEW.transaction_type = 'credit' THEN
                expected_balance := NEW.balance_before + NEW.amount;
                IF NEW.balance_after != expected_balance THEN
                  RAISE EXCEPTION 'Invalid balance calculation for credit: expected %, got %',
                                  expected_balance, NEW.balance_after;
                END IF;
              END IF;

              -- Ensure balance never goes negative
              IF NEW.balance_after < 0 THEN
                RAISE EXCEPTION 'Balance cannot be negative: %', NEW.balance_after;
              END IF;

              RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            """,
            "DROP FUNCTION IF EXISTS validate_credit_transaction_balance()"

    execute """
            CREATE TRIGGER validate_credit_transaction_balance_trigger
            BEFORE INSERT ON credit_transactions
            FOR EACH ROW EXECUTE FUNCTION validate_credit_transaction_balance();
            """,
            "DROP TRIGGER IF EXISTS validate_credit_transaction_balance_trigger ON credit_transactions"
  end
end
