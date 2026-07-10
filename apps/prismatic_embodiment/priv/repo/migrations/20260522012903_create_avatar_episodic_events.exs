defmodule PrismaticEmbodiment.Repo.Migrations.CreateAvatarEpisodicEvents do
  use Ecto.Migration

  def change do
    create table(:avatar_episodic_events) do
      add(:avatar_id, :integer, null: false)
      add(:session_id, :string, null: false)
      add(:event_type, :string, null: false)
      add(:payload, :map)
      add(:occurred_at, :utc_datetime_usec)
      timestamps(type: :utc_datetime_usec, updated_at: false)
    end

    create(index(:avatar_episodic_events, [:avatar_id, :occurred_at]))
    create(index(:avatar_episodic_events, [:session_id]))
  end
end
