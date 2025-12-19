defmodule PrismaticWeb.Repo.Migrations.CreateHawkeyeOnboardingStates do
  use Ecto.Migration

  def change do
    create table(:hawkeye_onboarding_states, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, on_delete: :delete_all, type: :binary_id), null: false

      # Step tracking
      add :current_step, :integer, default: 1, null: false
      add :completed_steps, {:array, :integer}, default: []

      # Step 1: Company Details
      add :company_name, :string
      add :company_website, :string
      add :company_size, :string  # "1-10", "11-50", "51-200", "201-500", "500+"
      add :industry, :string

      # Step 2: Website & Tracking Script
      add :website_url, :string
      add :tracking_script_installed, :boolean, default: false

      # Step 3: Notification Preferences
      add :notification_preferences, :map  # {email: true, slack: false, webhook: nil}

      # Step 4: Integration Setup
      add :integrations, :map  # {salesforce: {...}, hubspot: {...}, zapier: {...}}

      # Completion tracking
      add :completed_at, :utc_datetime
      add :skipped_at, :utc_datetime

      timestamps(type: :utc_datetime)
    end

    create unique_index(:hawkeye_onboarding_states, [:user_id])
  end
end
