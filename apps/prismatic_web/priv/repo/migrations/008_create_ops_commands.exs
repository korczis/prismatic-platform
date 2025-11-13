defmodule PrismaticWeb.Repo.Migrations.CreateOpsCommands do
  @moduledoc false
  use Ecto.Migration

  def change do
    create table(:ops_commands, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:created_by, :string, null: false)
      add(:intent, :string, null: false)
      add(:priority, :string, null: false)
      add(:target, :map, null: false)
      add(:payload, :map, null: false)
      add(:dry_run, :boolean, default: true, null: false)
      add(:policy_tags, {:array, :string}, default: [], null: false)
      add(:approval, :map, null: false)
      add(:audit_meta, :map, null: false)
      add(:status, :string, default: "prepared", null: false)

      # Audit and execution results
      add(:dry_run_report, :map)
      add(:execution_result, :map)
      add(:bundle_signature, :text)

      timestamps(type: :utc_datetime)
    end

    # Indexes for efficient querying
    create(index(:ops_commands, [:created_by]))
    create(index(:ops_commands, [:intent]))
    create(index(:ops_commands, [:priority]))
    create(index(:ops_commands, [:status]))
    create(index(:ops_commands, [:inserted_at]))
    create(index(:ops_commands, ["(audit_meta->>'correlation_id')"], name: :ops_commands_correlation_id_index))

    # Compound indexes for common queries
    create(index(:ops_commands, [:status, :priority]))
    create(index(:ops_commands, [:created_by, :status]))
  end
end
