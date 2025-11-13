defmodule PrismaticWeb.Repo.Migrations.AddMemoryManagerColumns do
  @moduledoc false
  use Ecto.Migration

  def change do
    alter table(:llm_memories) do
      add_if_not_exists(:score, :float, default: 0.0)
      add_if_not_exists(:session_id, :string)
      add_if_not_exists(:embedding, {:array, :float})
      add_if_not_exists(:expires_at, :utc_datetime_usec)
    end

    create_if_not_exists(index(:llm_memories, [:score]))
    create_if_not_exists(index(:llm_memories, [:session_id]))
    create_if_not_exists(index(:llm_memories, [:expires_at]))
  end
end
