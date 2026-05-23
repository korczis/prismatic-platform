defmodule PrismaticIrPvm.Repo.Migrations.AddPgcryptoAndDarwinLineageFks do
  @moduledoc """
  Hardens the darwin persistence layer (migrations 060000-060002) with two
  follow-up fixes flagged by AI review on commit 128f11e648:

  1. Enables the pgcrypto extension so `gen_random_uuid()` works on any
     PostgreSQL deployment regardless of server version. PG13+ ships it
     natively, but explicit `CREATE EXTENSION IF NOT EXISTS` makes the
     dependency unambiguous and lets the same migrations run against
     older servers if pgcrypto is installed.

  2. Adds foreign-key constraints from `darwin_fitness_stats.lineage_id`
     and `darwin_fitness_samples.lineage_id` to `darwin_lineages.lineage_id`.
     Without these, deleting a lineage leaves orphan rows accumulating
     silently and queries cannot rely on referential integrity.
     Cascade-delete keeps stats and samples in sync with their parent
     lineage automatically.
  """

  use Ecto.Migration

  def up do
    execute("CREATE EXTENSION IF NOT EXISTS pgcrypto")

    alter table(:darwin_fitness_stats) do
      modify :lineage_id, references(:darwin_lineages,
                            type: :string,
                            column: :lineage_id,
                            on_delete: :delete_all),
                          null: false,
                          from: {:string, null: false, size: 100}
    end

    alter table(:darwin_fitness_samples) do
      modify :lineage_id, references(:darwin_lineages,
                            type: :string,
                            column: :lineage_id,
                            on_delete: :delete_all),
                          null: false,
                          from: {:string, null: false, size: 100}
    end
  end

  def down do
    alter table(:darwin_fitness_samples) do
      modify :lineage_id, :string,
                          null: false,
                          size: 100,
                          from: references(:darwin_lineages,
                                  type: :string,
                                  column: :lineage_id,
                                  on_delete: :delete_all)
    end

    alter table(:darwin_fitness_stats) do
      modify :lineage_id, :string,
                          null: false,
                          size: 100,
                          from: references(:darwin_lineages,
                                  type: :string,
                                  column: :lineage_id,
                                  on_delete: :delete_all)
    end

    execute("DROP EXTENSION IF EXISTS pgcrypto")
  end
end
