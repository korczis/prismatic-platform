defmodule Sparkline.Repo.Migrations.CreateDualComparisons do
  use Ecto.Migration

  def change do
    create table(:dual_comparisons, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :workspace_id, :binary_id, null: false
      add :analysis_a_id, :binary_id, null: false
      add :analysis_b_id, :binary_id, null: false

      # Comparison results (from DualComparisonEngine.compare/2)
      # "post_a" | "post_b" | "tie" | "inconclusive"
      add :winner, :string, null: false
      # 0.0-1.0
      add :confidence, :float, null: false
      # "low" | "medium" | "high"
      add :confidence_level, :string, null: false
      add :primary_driver_metric, :string, null: false
      # max 280 chars
      add :reason_short, :text, null: false

      # Summary data for history endpoint (avoid full JSON storage)
      # truncated to 120 chars
      add :post_a_preview, :text, null: false
      # truncated to 120 chars
      add :post_b_preview, :text, null: false
      # minimal subset for history display
      add :key_metrics, :map, null: false

      # Full comparison data (for complete API responses)
      # full DualComparisonEngine result
      add :comparison_data, :map, null: false

      # Metadata
      add :credits_consumed, :integer, default: 2, null: false
      # for billing traceability
      add :request_id, :string, null: false

      timestamps(type: :utc_datetime)
    end

    # Indexes for efficient querying
    create index(:dual_comparisons, [:workspace_id, :inserted_at])
    create index(:dual_comparisons, [:workspace_id])
    create index(:dual_comparisons, [:analysis_a_id])
    create index(:dual_comparisons, [:analysis_b_id])
    create index(:dual_comparisons, [:request_id])

    # Foreign key constraints
    create constraint(:dual_comparisons, :winner_values,
             check: "winner IN ('post_a', 'post_b', 'tie', 'inconclusive')"
           )

    create constraint(:dual_comparisons, :confidence_level_values,
             check: "confidence_level IN ('low', 'medium', 'high')"
           )

    create constraint(:dual_comparisons, :confidence_range,
             check: "confidence >= 0.0 AND confidence <= 1.0"
           )
  end
end
