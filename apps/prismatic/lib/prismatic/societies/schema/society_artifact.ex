defmodule Prismatic.Societies.Schema.SocietyArtifact do
  @moduledoc """
  Schema for society artifacts - outputs produced by society runs.

  Artifacts represent tangible outputs from society executions such as:
  - Generated code
  - Analysis reports
  - Documentation
  - Test suites
  - Configuration files
  - Pull requests

  ## Artifact Types

  - `:code` - Source code files
  - `:documentation` - Documentation files
  - `:report` - Analysis or status reports
  - `:test` - Test files
  - `:config` - Configuration files
  - `:data` - Data files or datasets
  - `:pr` - Pull request metadata
  - `:other` - Other artifact types
  """

  use Ecto.Schema
  import Ecto.Changeset

  @derive {Jason.Encoder, except: [:__meta__, :run]}

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: binary(),
          run_id: binary(),
          name: String.t(),
          type: atom(),
          description: String.t() | nil,
          content: String.t() | nil,
          file_path: String.t() | nil,
          metadata: map(),
          size_bytes: integer() | nil,
          checksum: String.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "society_artifacts" do
    belongs_to :run, Prismatic.Societies.Schema.SocietyRun

    field :name, :string

    field :type, Ecto.Enum,
      values: [:code, :documentation, :report, :test, :config, :data, :pr, :other],
      default: :other

    field :description, :string
    field :content, :string
    field :file_path, :string

    field :metadata, :map, default: %{}
    field :size_bytes, :integer
    field :checksum, :string

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Changeset for creating or updating an artifact.
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  def changeset(artifact, attrs) do
    artifact
    |> cast(attrs, [
      :run_id,
      :name,
      :type,
      :description,
      :content,
      :file_path,
      :metadata,
      :size_bytes,
      :checksum
    ])
    |> validate_required([:run_id, :name, :type])
    |> validate_length(:name, min: 1, max: 255)
    |> validate_length(:description, max: 1000)
    |> validate_number(:size_bytes, greater_than_or_equal_to: 0)
    |> foreign_key_constraint(:run_id)
    |> maybe_calculate_checksum()
    |> maybe_calculate_size()
  end

  defp maybe_calculate_checksum(changeset) do
    case get_change(changeset, :content) do
      nil ->
        changeset

      content when is_binary(content) ->
        checksum = :crypto.hash(:sha256, content) |> Base.encode16(case: :lower)
        put_change(changeset, :checksum, checksum)
    end
  end

  defp maybe_calculate_size(changeset) do
    case get_change(changeset, :content) do
      nil ->
        changeset

      content when is_binary(content) ->
        put_change(changeset, :size_bytes, byte_size(content))
    end
  end
end
