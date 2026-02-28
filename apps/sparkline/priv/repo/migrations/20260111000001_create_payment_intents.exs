defmodule Sparkline.Repo.Migrations.CreatePaymentIntents do
  use Ecto.Migration

  def change do
    create table(:payment_intents, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :provider, :string, null: false
      add :environment, :string, null: false
      add :payment_id, :string
      add :checkout_session_id, :string
      add :workspace_id, :binary_id, null: false
      add :product_id, :string, null: false
      add :credits, :integer, null: false
      add :status, :string, null: false, default: "pending"
      add :metadata, :map, default: %{}

      timestamps()
    end

    # Critical indexes for performance + uniqueness
    create unique_index(:payment_intents, [:provider, :environment, :payment_id],
             where: "payment_id IS NOT NULL",
             name: :idx_payment_intents_payment_id
           )

    create unique_index(:payment_intents, [:provider, :environment, :checkout_session_id],
             where: "checkout_session_id IS NOT NULL",
             name: :idx_payment_intents_checkout_session
           )

    # Performance indexes
    create index(:payment_intents, [:workspace_id])
    create index(:payment_intents, [:status])
    create index(:payment_intents, [:provider, :environment, :status])
    create index(:payment_intents, [:inserted_at])
  end
end
