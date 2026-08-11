defmodule Prismatic.Repo.Migrations.CreatePersonaChannels do
  use Ecto.Migration

  def change do
    create table(:persona_channels, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:persona_id, references(:personas, type: :binary_id, on_delete: :delete_all),
        null: false
      )

      add(:platform, :string, null: false)
      # Platform: "twitter", "facebook", etc.

      add(:credentials_encrypted, :text)
      # Encrypted OAuth tokens/API keys

      add(:status, :string, default: "disconnected", null: false)
      # Status: "connected", "disconnected", "error", "rate_limited"

      add(:rate_limit_remaining, :integer)
      add(:rate_limit_reset_at, :utc_datetime)

      add(:metadata, :map, default: %{})
      # Platform-specific metadata (user handle, page ID, etc.)

      add(:last_post_at, :utc_datetime)
      add(:last_error, :text)

      timestamps(type: :utc_datetime)
    end

    create(index(:persona_channels, [:persona_id]))
    create(index(:persona_channels, [:platform]))
    create(index(:persona_channels, [:status]))
    create(unique_index(:persona_channels, [:persona_id, :platform]))
  end
end
