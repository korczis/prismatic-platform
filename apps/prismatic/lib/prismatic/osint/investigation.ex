defmodule Prismatic.OSINT.Investigation do
  @moduledoc """
  Temporary legacy Investigation schema to match existing investigations table.
  This allows tests to run while we work on the full implementation.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigations" do
    field :investigation_id, :string
    field :target_name, :string
    field :target_location, :string
    field :investigation_type, :string
    field :status, :string, default: "pending"
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :error_message, :string
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @spec changeset(term(), term()) :: term()
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :investigation_id,
      :target_name,
      :target_location,
      :investigation_type,
      :status,
      :started_at,
      :completed_at,
      :error_message,
      :metadata
    ])
    |> validate_required([:investigation_id, :target_name, :investigation_type])
    |> unique_constraint(:investigation_id)
  end

  @doc """
  Creates an investigation record.

  ## Parameters

  - `attrs` - Map of investigation attributes

  ## Returns

  - `{:ok, investigation}` - Successfully created investigation
  - `{:error, changeset}` - Validation errors
  """
  @spec create_investigation(map()) :: {:ok, t()} | {:error, Ecto.Changeset.t()}
  def create_investigation(attrs \\ %{}) do
    %__MODULE__{}
    |> changeset(attrs)
    |> Prismatic.Repo.insert()
  end

  @type t :: %__MODULE__{
          id: binary(),
          investigation_id: String.t(),
          target_name: String.t(),
          target_location: String.t() | nil,
          investigation_type: String.t(),
          status: String.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          error_message: String.t() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }
end
