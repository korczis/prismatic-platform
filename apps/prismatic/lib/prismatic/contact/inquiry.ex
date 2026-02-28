defmodule Prismatic.Contact.Inquiry do
  @moduledoc """
  Inquiry schema for contact form submissions and enterprise inquiries.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @inquiry_types ~w(general enterprise support demo partnership technical sales)
  @statuses ~w(new in_progress resolved closed)
  @priorities ~w(low normal high urgent)

  schema "contact_inquiries" do
    field :name, :string
    field :email, :string
    field :company, :string
    field :phone, :string
    field :inquiry_type, :string
    field :subject, :string
    field :message, :string
    field :status, :string, default: "new"
    field :priority, :string, default: "normal"
    field :assigned_to, :string
    field :notes, :string

    belongs_to :user, Prismatic.Accounts.User

    timestamps(type: :utc_datetime)
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(inquiry, attrs) do
    inquiry
    |> cast(attrs, [
      :name,
      :email,
      :company,
      :phone,
      :inquiry_type,
      :subject,
      :message,
      :status,
      :priority,
      :assigned_to,
      :notes,
      :user_id
    ])
    |> validate_required([:name, :email, :inquiry_type, :subject, :message])
    |> validate_email()
    |> validate_inquiry_type()
    |> validate_status()
    |> validate_priority()
    |> validate_length(:name, min: 2, max: 100)
    |> validate_length(:subject, min: 5, max: 200)
    |> validate_length(:message, min: 10, max: 5000)
  end

  defp validate_email(changeset) do
    changeset
    |> validate_format(:email, ~r/^[^\s]+@[^\s]+$/, message: "must have the @ sign and no spaces")
    |> validate_length(:email, max: 160)
  end

  defp validate_inquiry_type(changeset) do
    validate_inclusion(changeset, :inquiry_type, @inquiry_types)
  end

  defp validate_status(changeset) do
    validate_inclusion(changeset, :status, @statuses)
  end

  defp validate_priority(changeset) do
    validate_inclusion(changeset, :priority, @priorities)
  end

  @doc """
  Returns the list of valid inquiry types.
  """
  def inquiry_types, do: @inquiry_types

  @doc """
  Returns the list of valid statuses.
  """
  def statuses, do: @statuses

  @doc """
  Returns the list of valid priorities.
  """
  def priorities, do: @priorities
end
