defmodule PrismaticKernel.Schemas.RollbackPoint do
  @moduledoc """
  Schema for rollback points.

  Represents system snapshots that can be used to rollback changes if
  kernel operations fail or cause issues. Each rollback point captures
  the state before a potentially destructive operation.
  """

  use Ecto.Schema
  import Ecto.Changeset

  alias PrismaticKernel.Schemas.KernelOperation

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          operation_id: Ecto.UUID.t(),
          snapshot_type: String.t(),
          snapshot_data: map(),
          description: String.t() | nil,
          git_commit_hash: String.t() | nil,
          git_branch: String.t() | nil,
          backed_up_files: map(),
          schema_version: String.t() | nil,
          migration_version: String.t() | nil,
          kernel_operation: KernelOperation.t(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @snapshot_types ~w(git_commit file_backup database_snapshot full_system)

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "rollback_points" do
    field :snapshot_type, :string
    field :snapshot_data, :map, default: %{}
    field :description, :string
    field :git_commit_hash, :string
    field :git_branch, :string
    field :backed_up_files, :map, default: %{}
    field :schema_version, :string
    field :migration_version, :string

    belongs_to :kernel_operation, KernelOperation, foreign_key: :operation_id

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for a new rollback point.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(rollback_point, attrs) do
    rollback_point
    |> cast(attrs, [
      :operation_id,
      :snapshot_type,
      :snapshot_data,
      :description,
      :git_commit_hash,
      :git_branch,
      :backed_up_files,
      :schema_version,
      :migration_version
    ])
    |> validate_required([:operation_id, :snapshot_type])
    |> validate_inclusion(:snapshot_type, @snapshot_types)
    |> foreign_key_constraint(:operation_id)
    |> validate_git_fields()
  end

  defp validate_git_fields(changeset) do
    snapshot_type = get_field(changeset, :snapshot_type)

    if snapshot_type == "git_commit" do
      changeset
      |> validate_required([:git_commit_hash, :git_branch])
      |> validate_format(:git_commit_hash, ~r/^[a-f0-9]{40}$/i,
        message: "must be a valid 40-character SHA-1 hash"
      )
    else
      changeset
    end
  end
end
