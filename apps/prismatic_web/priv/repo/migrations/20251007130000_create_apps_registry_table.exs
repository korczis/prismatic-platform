defmodule PrismaticWeb.Repo.Migrations.CreateAppsRegistryTable do
  @moduledoc false
  use Ecto.Migration

  def change do
    create_if_not_exists table(:apps_registry, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:slug, :string, null: false)
      add(:name, :string, null: false)
      add(:summary, :text)
      add(:description, :text)
      add(:version, :string, null: false, default: "1.0.0")
      add(:status, :string, null: false, default: "active")
      add(:route, :string, null: false)
      add(:icon, :string)
      add(:tags, {:array, :string}, default: [])
      add(:capabilities, {:array, :string}, default: [])
      add(:classification_level, :string, null: false, default: "public")
      add(:metadata, :map, default: %{})
      add(:config, :map, default: %{})

      # Metrics and analytics
      add(:usage_count, :integer, default: 0)
      add(:avg_response_time_ms, :float)
      add(:success_rate, :float, default: 1.0)
      add(:user_rating, :float)
      add(:total_ratings, :integer, default: 0)

      # Deployment and health
      add(:health_status, :string, null: false, default: "healthy")
      add(:last_health_check_at, :utc_datetime_usec)
      add(:deployment_status, :string, null: false, default: "deployed")
      add(:last_deployed_at, :utc_datetime_usec)

      # Ownership and management
      add(:created_by, references(:users, type: :binary_id, on_delete: :nilify_all))
      add(:maintained_by, references(:users, type: :binary_id, on_delete: :nilify_all))

      # Feature flags
      add(:is_featured, :boolean, default: false)
      add(:is_beta, :boolean, default: false)
      add(:is_deprecated, :boolean, default: false)
      add(:requires_auth, :boolean, default: true)

      timestamps(type: :utc_datetime_usec)
    end

    # Primary indexes for performance
    create_if_not_exists(unique_index(:apps_registry, [:slug]))
    create_if_not_exists(index(:apps_registry, [:name]))
    create_if_not_exists(index(:apps_registry, [:status]))
    create_if_not_exists(index(:apps_registry, [:classification_level]))
    create_if_not_exists(index(:apps_registry, [:health_status]))
    create_if_not_exists(index(:apps_registry, [:deployment_status]))
    create_if_not_exists(index(:apps_registry, [:created_by]))
    create_if_not_exists(index(:apps_registry, [:maintained_by]))
    create_if_not_exists(index(:apps_registry, [:is_featured]))
    create_if_not_exists(index(:apps_registry, [:is_beta]))
    create_if_not_exists(index(:apps_registry, [:is_deprecated]))

    # GIN indexes for array fields
    execute("CREATE INDEX apps_registry_tags_gin_idx ON apps_registry USING gin (tags)")
    execute("CREATE INDEX apps_registry_capabilities_gin_idx ON apps_registry USING gin (capabilities)")

    # Composite indexes for common queries
    create_if_not_exists(index(:apps_registry, [:status, :classification_level]))
    create_if_not_exists(index(:apps_registry, [:is_featured, :status]))

    # Check constraints for valid enum values
    create(
      constraint(:apps_registry, :valid_status, check: "status IN ('active', 'maintenance', 'deprecated', 'disabled')")
    )

    create(
      constraint(:apps_registry, :valid_classification_level,
        check: "classification_level IN ('public', 'internal', 'confidential', 'secret', 'top_secret')"
      )
    )

    create(
      constraint(:apps_registry, :valid_health_status,
        check: "health_status IN ('healthy', 'degraded', 'unhealthy', 'unknown')"
      )
    )

    create(
      constraint(:apps_registry, :valid_deployment_status,
        check: "deployment_status IN ('deployed', 'deploying', 'failed', 'rollback', 'maintenance')"
      )
    )

    create(
      constraint(:apps_registry, :valid_capabilities,
        check:
          "capabilities <@ ARRAY['ops', 'osint', 'lean', 'smalltalk', 'analytics', 'monitoring', 'coordination', 'intelligence']::varchar[]"
      )
    )

    create(constraint(:apps_registry, :valid_success_rate, check: "success_rate >= 0.0 AND success_rate <= 1.0"))

    create(constraint(:apps_registry, :valid_user_rating, check: "user_rating >= 0.0 AND user_rating <= 5.0"))

    create(constraint(:apps_registry, :valid_route_format, check: "route ~ '^/[a-zA-Z0-9/_-]+$'"))

    create(constraint(:apps_registry, :valid_slug_format, check: "slug ~ '^[a-z0-9-]+$' AND length(slug) >= 3"))
  end
end
