defmodule Sparkline.Repo.Migrations.AddPaymentIntentProductionFields do
  use Ecto.Migration

  def change do
    alter table(:payment_intents) do
      # Critical production fields
      add :credited_at, :utc_datetime_usec
      add :credited_ledger_entry_id, references(:credit_transactions, type: :binary_id)
      add :error_count, :integer, default: 0
      add :last_error_at, :utc_datetime_usec
      add :last_error_message, :text
    end

    # Performance indexes for production monitoring
    create index(:payment_intents, [:credited_at])
    create index(:payment_intents, [:status, :credited_at])
    create index(:payment_intents, [:workspace_id, :status, :inserted_at])

    # Index for monitoring failed payments
    create index(:payment_intents, [:status, :error_count],
             where: "status = 'failed' OR error_count > 0",
             name: :idx_payment_intents_failures
           )
  end
end
