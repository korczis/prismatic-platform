defmodule AppAiDrift.Repo.Migrations.BackfillBucketizationStepB do
  use Ecto.Migration

  def change do
    # Backfill legacy data with deterministic bucket calculation
    execute("""
    UPDATE ai_drift_epistemic_states
    SET
      bucket_start = TO_TIMESTAMP(
        FLOOR(EXTRACT(EPOCH FROM observed_at AT TIME ZONE 'UTC') / 60) * 60
      ) AT TIME ZONE 'UTC',
      bucket_size_sec = 60,
      engine_version = '1.0.0',
      ruleset_hash = 'legacy'
    WHERE bucket_start IS NULL;
    """)

    # Add NOT NULL constraints
    alter table(:ai_drift_epistemic_states) do
      modify :bucket_start, :utc_datetime_usec, null: false
      modify :bucket_size_sec, :integer, null: false
      modify :engine_version, :string, null: false
      modify :ruleset_hash, :string, null: false
    end

    # Add unique constraint for append-only audit (6-field canonical uniqueness)
    create unique_index(:ai_drift_epistemic_states,
      [:tenant_id, :system_id, :bucket_start, :bucket_size_sec, :engine_version, :ruleset_hash],
      name: :ai_drift_epistemic_states_bucket_unique_idx)
  end
end
