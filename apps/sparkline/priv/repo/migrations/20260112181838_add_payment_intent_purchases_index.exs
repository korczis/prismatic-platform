defmodule Sparkline.Repo.Migrations.AddPaymentIntentPurchasesIndex do
  use Ecto.Migration

  def change do
    # Optimized index for purchases endpoint query pattern:
    # WHERE workspace_id = ? AND status IN (...)
    # ORDER BY inserted_at DESC, id DESC
    #
    # This composite index supports:
    # 1. Workspace filtering (primary filter)
    # 2. Status filtering (secondary filter)
    # 3. Efficient DESC ordering on (inserted_at, id)
    # 4. Cursor pagination using (inserted_at, id) seek method
    create index(:payment_intents, [:workspace_id, :status, :inserted_at, :id],
             name: :payment_intents_purchases_idx,
             comment: "Optimized index for purchases endpoint with cursor pagination"
           )
  end
end
