defmodule PrismaticWeb.Repo.Migrations.AddCustomerIdToSubscriptions do
  use Ecto.Migration

  def change do
    alter table(:subscriptions) do
      add :customer_id, :binary_id
    end

    create_if_not_exists index(:subscriptions, [:customer_id])
  end
end
