defmodule Prismatic.ArtifactStorage do
  @moduledoc """
  Schema for persistent artifact storage with comprehensive linking and deduplication.

  ArtifactStorage provides a unified storage layer for Job and IR execution artifacts
  with support for:

  - **Job/Session linkage** - Every artifact linked to originating job and session
  - **Investigation linkage** - Optional case_id/run_id for investigation workflows
  - **SHA256 checksumming** - Automatic deduplication of identical artifacts
  - **Multi-backend support** - Database (default), S3, filesystem
  - **JSONB storage** - Flexible data storage with GIN indexing
  - **Sequencing** - Ordered artifacts within job/session
  - **Tagging** - Flexible categorization with array-based tags

  ## Schema Fields

  ### Core Linkage
  - `job_id` - Originating job UUID (required)
  - `session_id` - Parent session UUID (required)
  - `case_id` - Investigation case UUID (optional, investigation workflows only)
  - `run_id` - Epistemic run UUID (optional, investigation workflows only)

  ### Sequencing & Classification
  - `seq` - Sequence number within job (positive integer)
  - `type` - Artifact type (ir_result, pvm_output, agent_output, intermediate)

  ### Data Storage
  - `data` - Artifact data as JSONB map
  - `metadata` - Additional metadata as JSONB map

  ### Integrity
  - `version` - Schema version (default: 1)
  - `checksum` - SHA256 hex digest for deduplication
  - `size_bytes` - Data size in bytes

  ### Backend Support
  - `storage_backend` - Storage location (database, s3, filesystem)
  - `storage_path` - Path for non-database backends

  ### Audit Trail
  - `created_by` - User or agent ID
  - `tags` - Array of categorization tags

  ## Examples

      # Store IR result artifact
      %ArtifactStorage{}
      |> ArtifactStorage.changeset(%{
        job_id: job_id,
        session_id: session_id,
        case_id: case_id,
        run_id: run_id,
        seq: 1,
        type: "ir_result",
        data: %{result: "analysis data", confidence: 0.95},
        metadata: %{agent_id: "risk-intelligence-commander"},
        created_by: "system",
        tags: ["ir", "analysis"]
      })
      |> Repo.insert()

      # Store PVM output artifact
      %ArtifactStorage{}
      |> ArtifactStorage.changeset(%{
        job_id: job_id,
        session_id: session_id,
        seq: 2,
        type: "pvm_output",
        data: %{instructions: [...], registers: %{}},
        created_by: "pvm-executor",
        tags: ["pvm", "execution"]
      })
      |> Repo.insert()

  ## Deduplication

  Artifacts with identical checksums are rejected with unique constraint error.
  Use `get_by_checksum/1` to check for existing artifacts before insertion.

      checksum = ArtifactStorage.calculate_checksum(data)
      case Repo.get_by(ArtifactStorage, checksum: checksum) do
        nil -> insert_new_artifact(data)
        existing -> {:ok, existing}  # Reuse existing
      end
  """

  use Ecto.Schema
  import Ecto.Changeset

  # ir_result, pvm_output, agent_output, intermediate
  @type artifact_type :: String.t()
  # database, s3, filesystem
  @type storage_backend :: String.t()

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          job_id: Ecto.UUID.t(),
          session_id: Ecto.UUID.t(),
          case_id: Ecto.UUID.t() | nil,
          run_id: Ecto.UUID.t() | nil,
          seq: pos_integer(),
          type: artifact_type(),
          data: map(),
          metadata: map(),
          version: pos_integer(),
          checksum: String.t(),
          size_bytes: non_neg_integer(),
          storage_backend: storage_backend(),
          storage_path: String.t() | nil,
          created_by: String.t() | nil,
          tags: [String.t()],
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "artifact_storage" do
    # Core linkage
    field :job_id, :binary_id
    field :session_id, :binary_id
    field :case_id, :binary_id
    field :run_id, :binary_id

    # Sequencing and classification
    field :seq, :integer
    field :type, :string

    # Data storage
    field :data, :map
    field :metadata, :map, default: %{}

    # Integrity
    field :version, :integer, default: 1
    field :checksum, :string
    field :size_bytes, :integer

    # Multi-backend support
    field :storage_backend, :string, default: "database"
    field :storage_path, :string

    # Audit trail
    field :created_by, :string
    field :tags, {:array, :string}, default: []

    timestamps(type: :utc_datetime)
  end

  @doc """
  Creates a changeset for ArtifactStorage.

  Automatically calculates checksum and size_bytes from data if not provided.

  ## Validations

  - `job_id` - required
  - `session_id` - required
  - `seq` - required, positive integer
  - `type` - required
  - `data` - required, must be a map
  - `checksum` - required (auto-calculated if not provided)
  - `size_bytes` - required (auto-calculated if not provided)
  - `storage_backend` - optional, defaults to "database"
  - `tags` - optional, array of strings

  ## Examples

      iex> ArtifactStorage.changeset(%ArtifactStorage{}, %{
      ...>   job_id: "job-uuid",
      ...>   session_id: "session-uuid",
      ...>   seq: 1,
      ...>   type: "ir_result",
      ...>   data: %{result: "data"}
      ...> })
      %Ecto.Changeset{valid?: true}

      iex> ArtifactStorage.changeset(%ArtifactStorage{}, %{})
      %Ecto.Changeset{valid?: false}
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(artifact, attrs) do
    artifact
    |> cast(attrs, [
      :job_id,
      :session_id,
      :case_id,
      :run_id,
      :seq,
      :type,
      :data,
      :metadata,
      :version,
      :checksum,
      :size_bytes,
      :storage_backend,
      :storage_path,
      :created_by,
      :tags
    ])
    |> validate_required([:job_id, :session_id, :seq, :type, :data])
    |> validate_number(:seq, greater_than: 0)
    |> validate_number(:size_bytes, greater_than_or_equal_to: 0)
    |> validate_number(:version, greater_than: 0)
    |> validate_inclusion(:type, [
      "ir_result",
      "pvm_output",
      "agent_output",
      "intermediate",
      "final_report",
      "osint_data"
    ])
    |> validate_inclusion(:storage_backend, ["database", "s3", "filesystem"])
    |> maybe_calculate_checksum()
    |> maybe_calculate_size()
    |> unique_constraint(:checksum,
      name: :artifact_storage_checksum_index,
      message: "artifact with this checksum already exists"
    )
  end

  @doc """
  Calculate SHA256 checksum for artifact data.

  Converts data to canonical JSON representation and computes SHA256 hex digest.

  ## Examples

      iex> ArtifactStorage.calculate_checksum(%{key: "value"})
      "3c9909afec25354d551dae21590bb26e38d53f2173b8d3dc3eee4c047e7ab1c1"
  """
  @spec calculate_checksum(map()) :: String.t()
  def calculate_checksum(data) when is_map(data) do
    data
    |> Jason.encode!()
    |> then(&:crypto.hash(:sha256, &1))
    |> Base.encode16(case: :lower)
  end

  @doc """
  Calculate size in bytes for artifact data.

  Encodes data as JSON and returns byte size.

  ## Examples

      iex> ArtifactStorage.calculate_size(%{key: "value"})
      15
  """
  @spec calculate_size(map()) :: non_neg_integer()
  def calculate_size(data) when is_map(data) do
    data
    |> Jason.encode!()
    |> byte_size()
  end

  # Private Functions

  @spec maybe_calculate_checksum(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp maybe_calculate_checksum(changeset) do
    case get_change(changeset, :checksum) do
      nil ->
        # Checksum not provided, calculate from data
        case get_field(changeset, :data) do
          nil ->
            # No data yet, will be validated by validate_required
            changeset

          data when is_map(data) ->
            put_change(changeset, :checksum, calculate_checksum(data))

          _ ->
            add_error(changeset, :data, "must be a map")
        end

      _checksum ->
        # Checksum already provided
        changeset
    end
  end

  @spec maybe_calculate_size(Ecto.Changeset.t()) :: Ecto.Changeset.t()
  defp maybe_calculate_size(changeset) do
    case get_change(changeset, :size_bytes) do
      nil ->
        # Size not provided, calculate from data
        case get_field(changeset, :data) do
          nil ->
            # No data yet, will be validated by validate_required
            changeset

          data when is_map(data) ->
            put_change(changeset, :size_bytes, calculate_size(data))

          _ ->
            changeset
        end

      _size ->
        # Size already provided
        changeset
    end
  end
end
