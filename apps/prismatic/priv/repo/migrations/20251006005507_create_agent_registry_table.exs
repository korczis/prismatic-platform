defmodule Prismatic.Repo.Migrations.CreateAppsRegistryTable do
  use Ecto.Migration

  def change do
    create table(:apps_registry, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :slug, :string, null: false
      add :name, :string, null: false
      add :summary, :string
      add :description, :text
      add :version, :string, default: "1.0.0"
      add :status, :string, default: "active"
      add :route, :string, null: false
      add :icon, :string
      add :tags, {:array, :string}, default: []
      add :capabilities, {:array, :string}, default: []
      add :classification_level, :string, default: "public"
      add :metadata, :map, default: %{}
      add :config, :map, default: %{}

      # Metrics and analytics
      add :usage_count, :integer, default: 0
      add :avg_response_time_ms, :float
      add :success_rate, :float, default: 1.0
      add :user_rating, :float
      add :total_ratings, :integer, default: 0

      # Deployment and health
      add :health_status, :string, default: "healthy"
      add :last_health_check_at, :utc_datetime_usec
      add :deployment_status, :string, default: "deployed"
      add :last_deployed_at, :utc_datetime_usec

      # Ownership and management
      add :created_by, :binary_id
      add :maintained_by, :binary_id

      # Feature flags
      add :is_featured, :boolean, default: false
      add :is_beta, :boolean, default: false
      add :is_deprecated, :boolean, default: false
      add :requires_auth, :boolean, default: true

      timestamps(type: :utc_datetime_usec)
    end

    create unique_index(:apps_registry, [:slug])
    create unique_index(:apps_registry, [:route])
    create index(:apps_registry, [:status])
    create index(:apps_registry, [:classification_level])
    create index(:apps_registry, [:capabilities], using: :gin)
    create index(:apps_registry, [:tags], using: :gin)
    create index(:apps_registry, [:is_featured])
    create index(:apps_registry, [:health_status])
    create index(:apps_registry, [:deployment_status])
    create index(:apps_registry, [:created_by])
    create index(:apps_registry, [:maintained_by])
    create index(:apps_registry, [:usage_count])
    create index(:apps_registry, [:user_rating])
    create index(:apps_registry, [:inserted_at])
  end
end
