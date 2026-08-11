defmodule Prismatic.Repo.Migrations.CreateContactInquiries do
  use Ecto.Migration

  def change do
    create table(:contact_inquiries, primary_key: false) do
      add(:id, :binary_id, primary_key: true)
      add(:name, :string, null: false)
      add(:email, :string, null: false)
      add(:company, :string)
      add(:phone, :string)
      add(:inquiry_type, :string, null: false)
      add(:subject, :string, null: false)
      add(:message, :text, null: false)
      add(:status, :string, null: false, default: "new")
      add(:priority, :string, null: false, default: "normal")
      add(:assigned_to, :string)
      add(:notes, :text)
      add(:user_id, references(:users, type: :binary_id, on_delete: :nilify_all))

      timestamps(type: :utc_datetime)
    end

    create(index(:contact_inquiries, [:email]))
    create(index(:contact_inquiries, [:status]))
    create(index(:contact_inquiries, [:inquiry_type]))
    create(index(:contact_inquiries, [:user_id]))
    create(index(:contact_inquiries, [:inserted_at]))
  end
end
