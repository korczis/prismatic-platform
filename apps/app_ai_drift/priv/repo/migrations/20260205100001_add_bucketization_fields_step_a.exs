defmodule AppAiDrift.Repo.Migrations.AddBucketizationFieldsStepA do
  use Ecto.Migration

  def change do
    alter table(:ai_drift_epistemic_states) do
      add :bucket_start, :utc_datetime_usec, null: true
      add :bucket_size_sec, :integer, null: true
      add :engine_version, :string, null: true
      add :ruleset_hash, :string, null: true
      add :last_event_at, :utc_datetime_usec, null: true
    end
  end
end
