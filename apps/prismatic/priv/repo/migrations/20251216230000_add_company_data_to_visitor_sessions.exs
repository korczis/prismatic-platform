defmodule Prismatic.Repo.Migrations.AddCompanyDataToVisitorSessions do
  use Ecto.Migration

  def change do
    alter table(:visitor_sessions) do
      add_if_not_exists :company_data, :jsonb, default: "{}"
    end

    # Add index for JSONB queries
    create_if_not_exists index(:visitor_sessions, [:company_data], using: :gin)
  end
end
