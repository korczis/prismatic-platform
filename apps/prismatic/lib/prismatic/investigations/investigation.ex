defmodule Prismatic.Investigations.Investigation do
  @moduledoc """
  Investigation schema for OSINT investigations.
  """

  use Ecto.Schema
  import Ecto.Changeset
  alias Prismatic.Repo

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "investigations" do
    field :title, :string
    field :description, :string
    field :status, Ecto.Enum, values: [:active, :completed, :failed, :archived], default: :active
    field :priority, Ecto.Enum, values: [:low, :normal, :high, :critical], default: :normal
    field :target_type, Ecto.Enum, values: [:person, :organization, :domain, :ip, :phone, :email]
    field :target_value, :string
    field :template, :map, default: %{}
    field :metadata, :map, default: %{}
    field :started_at, :utc_datetime
    field :completed_at, :utc_datetime

    # SessionContext relationship (M1.4 - mycelial hub integration)
    belongs_to :session_context, Prismatic.SessionContext

    timestamps()
  end

  @doc false
  @spec changeset(term(), term()) :: term()
  def changeset(investigation, attrs) do
    investigation
    |> cast(attrs, [
      :title,
      :description,
      :status,
      :priority,
      :target_type,
      :target_value,
      :template,
      :metadata,
      :started_at,
      :completed_at,
      :session_context_id
    ])
    |> validate_required([:title, :target_type, :target_value])
    |> validate_length(:title, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_length(:target_value, min: 1, max: 255)
    |> foreign_key_constraint(:session_context_id)
  end

  @doc """
  Update investigation progress with metadata.

  ## Parameters
    - `investigation` - Investigation struct
    - `progress` - Progress percentage (0-100)
    - `data` - Additional metadata to merge

  ## Returns
    - Ecto.Changeset
  """
  def update_progress_changeset(%__MODULE__{} = investigation, progress, data)
      when is_integer(progress) and progress >= 0 and progress <= 100 do
    updated_metadata =
      investigation.metadata
      |> Map.put("progress", progress)
      |> Map.merge(data)

    changeset(investigation, %{metadata: updated_metadata})
  end

  @doc """
  Count the total number of investigations.

  ## Returns
    - integer() - The total count of investigations
  """
  @spec count() :: term()
  def count do
    Repo.aggregate(__MODULE__, :count, :id)
  end
end
