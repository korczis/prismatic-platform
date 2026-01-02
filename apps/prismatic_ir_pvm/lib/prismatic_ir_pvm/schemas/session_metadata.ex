defmodule PrismaticIrPvm.Schemas.SessionMetadata do
  @moduledoc """
  Ecto schema for session context metadata across compression levels.

  This schema tracks session context files through 4 compression levels:
  - Level 1: Full markdown (.claude/session-context/)
  - Level 2: Compressed summaries (.claude/session-context/compressed/)
  - Level 3: IR JSON (.claude/session-context/ir/)
  - Level 4: PVM bytecode (.claude/session-context/pvm/)

  ## Fields

  - `session_date` - Date of the session
  - `original_file_path` - Path to Level 1 (full markdown)
  - `compressed_file_path` - Path to Level 2 (compressed summary)
  - `ir_file_path` - Path to Level 3 (IR JSON)
  - `pvm_file_path` - Path to Level 4 (PVM bytecode)
  - `compression_level` - Current compression level (1-4)
  - `compression_ratio` - Compression ratio (original_size / compressed_size)
  - `tags` - Array of tags for categorization
  - `quality_score` - Session quality score (0-100)
  - `metadata` - Additional metadata as JSON

  ## Examples

      iex> changeset = SessionMetadata.changeset(%SessionMetadata{}, %{
      ...>   session_date: ~D[2025-11-17],
      ...>   original_file_path: ".claude/session-context/2025-11-17-example.md",
      ...>   compression_level: 1,
      ...>   tags: ["osint", "investigation"],
      ...>   quality_score: 95
      ...> })
      iex> changeset.valid?
      true

  Implements PLAT-103: Storage Infrastructure Setup (Phase 1)
  """
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          session_date: Date.t(),
          original_file_path: String.t(),
          compressed_file_path: String.t() | nil,
          ir_file_path: String.t() | nil,
          pvm_file_path: String.t() | nil,
          compression_level: 1..4,
          compression_ratio: float() | nil,
          tags: [String.t()],
          quality_score: integer() | nil,
          metadata: map(),
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "session_metadata" do
    field :session_date, :date
    field :original_file_path, :string
    field :compressed_file_path, :string
    field :ir_file_path, :string
    field :pvm_file_path, :string
    field :compression_level, :integer, default: 1
    field :compression_ratio, :float
    field :tags, {:array, :string}, default: []
    field :quality_score, :integer
    field :metadata, :map, default: %{}

    timestamps(type: :utc_datetime_usec)
  end

  @doc """
  Creates a changeset for session metadata.

  ## Parameters

  - `session_metadata` - The session metadata struct
  - `attrs` - Map of attributes to change

  ## Required Fields

  - `session_date`
  - `original_file_path`
  - `compression_level`

  ## Optional Fields

  - `compressed_file_path`
  - `ir_file_path`
  - `pvm_file_path`
  - `compression_ratio`
  - `tags`
  - `quality_score`
  - `metadata`
  """
  @spec changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Executes changeset.

    iex> PrismaticIrPvm.Schemas.SessionMetadata.changeset(arg_1, %{})
    result

    iex> PrismaticIrPvm.Schemas.SessionMetadata.changeset(arg_2, %{})
    result

    iex> PrismaticIrPvm.Schemas.SessionMetadata.changeset(arg_3, %{})
    result
  """
  def changeset(session_metadata, attrs) do
    session_metadata
    |> cast(attrs, [
      :session_date,
      :original_file_path,
      :compressed_file_path,
      :ir_file_path,
      :pvm_file_path,
      :compression_level,
      :compression_ratio,
      :tags,
      :quality_score,
      :metadata
    ])
    |> validate_required([:session_date, :original_file_path, :compression_level])
    |> validate_number(:compression_level, greater_than_or_equal_to: 1, less_than_or_equal_to: 4)
    |> maybe_validate_number(:quality_score,
      greater_than_or_equal_to: 0,
      less_than_or_equal_to: 100
    )
    |> maybe_validate_number(:compression_ratio, greater_than: 0)
    |> validate_file_path(:original_file_path)
    |> validate_file_path(:compressed_file_path, allow_nil: true)
    |> validate_file_path(:ir_file_path, allow_nil: true)
    |> validate_file_path(:pvm_file_path, allow_nil: true)
    |> unique_constraint(:original_file_path)
  end

  @doc """
  Creates a changeset for updating compression level and paths.

  Used when promoting a session to a higher compression level.
  """
  @spec update_compression_changeset(t(), map()) :: Ecto.Changeset.t()
  @doc """
  Updates compression changeset given session metadata and given attrs.

    iex> PrismaticIrPvm.Schemas.SessionMetadata.update_compression_changeset(arg_1, %{})
    {:ok, updated}

    iex> PrismaticIrPvm.Schemas.SessionMetadata.update_compression_changeset(arg_2, %{})
    {:ok, updated}

    iex> PrismaticIrPvm.Schemas.SessionMetadata.update_compression_changeset(arg_3, %{})
    {:ok, updated}
  """
  def update_compression_changeset(session_metadata, attrs) do
    session_metadata
    |> cast(attrs, [
      :compressed_file_path,
      :ir_file_path,
      :pvm_file_path,
      :compression_level,
      :compression_ratio
    ])
    |> validate_required([:compression_level])
    |> validate_number(:compression_level, greater_than_or_equal_to: 1, less_than_or_equal_to: 4)
    |> maybe_validate_number(:compression_ratio, greater_than: 0)
    |> validate_compression_level_progression()
  end

  # Private Functions

  # Validates a number field only if the value is not nil
  defp maybe_validate_number(changeset, field, opts) do
    case get_field(changeset, field) do
      nil -> changeset
      _value -> validate_number(changeset, field, opts)
    end
  end

  defp validate_file_path(changeset, field, opts \\ []) do
    allow_nil = Keyword.get(opts, :allow_nil, false)

    validate_change(changeset, field, fn ^field, value ->
      cond do
        allow_nil and is_nil(value) ->
          []

        is_nil(value) ->
          [{field, "can't be blank"}]

        not is_binary(value) ->
          [{field, "must be a string"}]

        String.trim(value) == "" ->
          [{field, "can't be blank"}]

        true ->
          []
      end
    end)
  end

  defp validate_compression_level_progression(changeset) do
    validate_change(changeset, :compression_level, fn :compression_level, new_level ->
      case get_field(changeset, :compression_level) do
        nil ->
          []

        old_level when new_level < old_level ->
          [
            {:compression_level,
             "cannot decrease compression level from #{old_level} to #{new_level}"}
          ]

        _old_level ->
          []
      end
    end)
  end
end
