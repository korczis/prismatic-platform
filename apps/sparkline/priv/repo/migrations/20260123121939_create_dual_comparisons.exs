defmodule Sparkline.Repo.Migrations.CreateDualComparisons do
  use Ecto.Migration

  def change do
    create table(:dual_comparisons, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :workspace_id, :binary_id, null: false
      add :analysis_a_id, :binary_id, null: false
      add :analysis_b_id, :binary_id, null: false

      # Comparison results (from DualComparisonEngine.compare/2)
      add :winner, :string, null: false  # "post_a" | "post_b" | "tie" | "inconclusive"
      add :confidence, :float, null: false  # 0.0-1.0
      add :confidence_level, :string, null: false  # "low" | "medium" | "high"
      add :primary_driver_metric, :string, null: false
      add :reason_short, :text, null: false  # max 280 chars

      # Summary data for history endpoint (avoid full JSON storage)
      add :post_a_preview, :text, null: false  # truncated to 120 chars
      add :post_b_preview, :text, null: false  # truncated to 120 chars
      add :key_metrics, :map, null: false  # minimal subset for history display

      # Full comparison data (for complete API responses)
      add :comparison_data, :map, null: false  # full DualComparisonEngine result

      # Metadata
      add :credits_consumed, :integer, default: 2, null: false
      add :request_id, :string, null: false  # for billing traceability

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
           check: "winner IN ('post_a', 'post_b', 'tie', 'inconclusive')")
    create constraint(:dual_comparisons, :confidence_level_values,
           check: "confidence_level IN ('low', 'medium', 'high')")
    create constraint(:dual_comparisons, :confidence_range,
           check: "confidence >= 0.0 AND confidence <= 1.0")
  end
end
