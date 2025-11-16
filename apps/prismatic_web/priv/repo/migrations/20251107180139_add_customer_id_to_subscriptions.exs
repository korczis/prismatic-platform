defmodule PrismaticWeb.Repo.Migrations.AddCustomerIdToSubscriptions do
  use Ecto.Migration

  def change do
    alter table(:subscriptions) do
      add :customer_id, references(:billing_customers, on_delete: :nilify_all, type: :binary_id)
    end

    create index(:subscriptions, [:customer_id])
  end
end
