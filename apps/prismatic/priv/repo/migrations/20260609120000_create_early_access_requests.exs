defmodule Prismatic.Repo.Migrations.CreateEarlyAccessRequests do
  @moduledoc """
  Persistent storage for limited early-access registration requests submitted
  from the public landing page.

  Indexes:

    * unique on `email` → prevents duplicate registrations / supports dedupe
    * `status` → supports triage dashboards ("pending" queue)
  """

  use Ecto.Migration

  def change do
    create table(:early_access_requests, primary_key: false) do
      add(:id, :binary_id, primary_key: true)

      add(:email, :string, null: false)
      add(:name, :string, null: false)
      add(:organization, :string)
      add(:role, :string)
      add(:use_case, :string, null: false)
      add(:message, :text)
      add(:consent, :boolean, null: false, default: false)
      add(:status, :string, null: false, default: "pending")

      timestamps(type: :utc_datetime)
    end

    create(unique_index(:early_access_requests, [:email]))
    create(index(:early_access_requests, [:status]))
  end
end
