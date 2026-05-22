defmodule PrismaticEmbodiment.Repo.Migrations.CreateAvatarPersonaSignatures do
  use Ecto.Migration

  def change do
    create table(:avatar_persona_signatures) do
      add(:avatar_id, :integer)
      add(:formality, :float, null: false)
      add(:warmth, :float, null: false)
      add(:directness, :float, null: false)
      add(:certainty_style, :float, null: false)
      add(:status, :string, null: false, default: "active")
      add(:language_mode, :string, null: false, default: "czech")
      add(:version, :string, null: false)
      add(:hedge_threshold, :float, default: 0.3)
      add(:dissent_required_above, :float, default: 0.8)
      timestamps(type: :utc_datetime_usec)
    end

    create(index(:avatar_persona_signatures, [:avatar_id]))
    create(index(:avatar_persona_signatures, [:avatar_id, :status]))
  end
end
