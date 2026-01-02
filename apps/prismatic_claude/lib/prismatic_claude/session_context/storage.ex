defmodule PrismaticClaude.SessionContext.Storage do
  @moduledoc """
  Storage context for session context metadata and file management.

  This module provides CRUD operations for session metadata across 4 compression levels:
  - Level 1: Full markdown (.claude/session-context/)
  - Level 2: Compressed summaries (.claude/session-context/compressed/)
  - Level 3: IR JSON (.claude/session-context/ir/)
  - Level 4: PVM bytecode (.claude/session-context/pvm/)

  ## Features

  - Session metadata CRUD operations
  - File path management and resolution
  - Compression level tracking
  - Query by date, tags, quality score
  - Atomic compression level progression

  ## Examples

      # Create new session metadata
      {:ok, metadata} = Storage.create_session(%{
        session_date: ~D[2025-11-17],
        original_file_path: ".claude/session-context/2025-11-17-example.md",
        compression_level: 1,
        tags: ["osint", "investigation"],
        quality_score: 95
      })

      # Promote to Level 2 (compressed)
      {:ok, metadata} = Storage.promote_to_level_2(metadata, %{
        compressed_file_path: ".claude/session-context/compressed/2025-11-17-example.json"
      })

      # Query by date range
      sessions = Storage.list_sessions_by_date_range(~D[2025-11-01], ~D[2025-11-30])

  Implements PLAT-103: Storage Infrastructure Setup (Phase 1)
  """

  import Ecto.Query
  alias PrismaticIrPvm.Repo
  alias PrismaticIrPvm.Schemas.SessionMetadata

  # Directory constants
  @base_dir ".claude/session-context"
  @compressed_dir "#{@base_dir}/compressed"
  @ir_dir "#{@base_dir}/ir"
  @pvm_dir "#{@base_dir}/pvm"

  @type session_attrs :: %{
          session_date: Date.t(),
          original_file_path: String.t(),
          compressed_file_path: String.t() | nil,
          ir_file_path: String.t() | nil,
          pvm_file_path: String.t() | nil,
          compression_level: 1..4,
          compression_ratio: float() | nil,
          tags: [String.t()],
          quality_score: integer() | nil,
          metadata: map()
        }

  # CRUD Operations

  @doc """
  Creates a new session metadata record.

  ## Parameters

  - `attrs` - Session attributes map

  ## Returns

  - `{:ok, session_metadata}` on success
  - `{:error, changeset}` on validation failure

  ## Examples

      iex> create_session(%{
      ...>   session_date: ~D[2025-11-17],
      ...>   original_file_path: ".claude/session-context/2025-11-17-example.md",
      ...>   compression_level: 1
      ...> })
      {:ok, %SessionMetadata{}}
  """
  @spec create_session(session_attrs()) :: {:ok, SessionMetadata.t()} | {:error, Ecto.Changeset.t()}
  def create_session(attrs) do
    %SessionMetadata{}
    |> SessionMetadata.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Gets a session metadata record by ID.

  ## Parameters

  - `id` - Session metadata UUID

  ## Returns

  - Session metadata struct or nil
  """
  @spec get_session(Ecto.UUID.t()) :: SessionMetadata.t() | nil
  @doc """
  Gets session given id.

    iex> PrismaticClaude.SessionContext.Storage.get_session("id_1")
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_session("id_2")
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_session("id_3")
    {:ok, result}
  """
  def get_session(id) do
    Repo.get(SessionMetadata, id)
  end

  @doc """
  Gets a session metadata record by original file path.

  ## Parameters

  - `file_path` - Original file path

  ## Returns

  - Session metadata struct or nil
  """
  @spec get_session_by_path(String.t()) :: SessionMetadata.t() | nil
  @doc """
  Gets session by path given file path.

    iex> PrismaticClaude.SessionContext.Storage.get_session_by_path("/path/to/file_1")
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_session_by_path("/path/to/file_2")
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_session_by_path("/path/to/file_3")
    {:ok, result}
  """
  def get_session_by_path(file_path) do
    Repo.get_by(SessionMetadata, original_file_path: file_path)
  end

  @doc """
  Updates a session metadata record.

  ## Parameters

  - `session_metadata` - Session metadata struct
  - `attrs` - Attributes to update

  ## Returns

  - `{:ok, session_metadata}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec update_session(SessionMetadata.t(), map()) ::
          {:ok, SessionMetadata.t()} | {:error, Ecto.Changeset.t()}
  def update_session(%SessionMetadata{} = session_metadata, attrs) do
    session_metadata
    |> SessionMetadata.changeset(attrs)
    |> Repo.update()
  end

  @doc """
  Deletes a session metadata record.

  ## Parameters

  - `session_metadata` - Session metadata struct to delete

  ## Returns

  - `{:ok, session_metadata}` on success
  - `{:error, changeset}` on failure
  """
  @spec delete_session(SessionMetadata.t()) ::
          {:ok, SessionMetadata.t()} | {:error, Ecto.Changeset.t()}
  def delete_session(%SessionMetadata{} = session_metadata) do
    Repo.delete(session_metadata)
  end

  # Query Operations

  @doc """
  Lists all session metadata records.

  ## Options

  - `:limit` - Maximum number of records (default: 100)
  - `:order_by` - Order by field (default: :session_date, :desc)

  ## Returns

  - List of session metadata structs
  """
  @spec list_sessions(keyword()) :: [SessionMetadata.t()]
  @doc """
  Lists sessions.

    iex> PrismaticClaude.SessionContext.Storage.list_sessions(arg_1)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions(arg_2)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions(arg_3)
    [...]
  """
  def list_sessions(opts \\ []) do
    limit = Keyword.get(opts, :limit, 100)
    order_by = Keyword.get(opts, :order_by, [desc: :session_date])

    SessionMetadata
    |> order_by(^order_by)
    |> limit(^limit)
    |> Repo.all()
  end

  @doc """
  Lists sessions within a date range.

  ## Parameters

  - `start_date` - Start date (inclusive)
  - `end_date` - End date (inclusive)

  ## Returns

  - List of session metadata structs
  """
  @spec list_sessions_by_date_range(Date.t(), Date.t()) :: [SessionMetadata.t()]
  @doc """
  Lists sessions by date range given start date and given end date.

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_date_range(~D[2024-01-01], ~D[2024-01-01])
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_date_range(~D[2024-01-02], ~D[2024-01-02])
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_date_range(~D[2024-01-03], ~D[2024-01-03])
    [...]
  """
  def list_sessions_by_date_range(start_date, end_date) do
    SessionMetadata
    |> where([s], s.session_date >= ^start_date and s.session_date <= ^end_date)
    |> order_by([s], desc: s.session_date)
    |> Repo.all()
  end

  @doc """
  Lists sessions by compression level.

  ## Parameters

  - `level` - Compression level (1-4)

  ## Returns

  - List of session metadata structs
  """
  @spec list_sessions_by_level(1..4) :: [SessionMetadata.t()]
  @doc """
  Lists sessions by level given level.

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_level(arg_1)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_level(arg_2)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_level(arg_3)
    [...]
  """
  def list_sessions_by_level(level) when level in 1..4 do
    SessionMetadata
    |> where([s], s.compression_level == ^level)
    |> order_by([s], desc: s.session_date)
    |> Repo.all()
  end

  @doc """
  Lists sessions by tags.

  ## Parameters

  - `tags` - List of tags to match (ANY match)

  ## Returns

  - List of session metadata structs
  """
  @spec list_sessions_by_tags([String.t()]) :: [SessionMetadata.t()]
  @doc """
  Lists sessions by tags given tags.

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_tags(arg_1)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_tags(arg_2)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_tags(arg_3)
    [...]
  """
  def list_sessions_by_tags(tags) when is_list(tags) do
    SessionMetadata
    |> where([s], fragment("? && ?", s.tags, ^tags))
    |> order_by([s], desc: s.session_date)
    |> Repo.all()
  end

  @doc """
  Lists sessions by minimum quality score.

  ## Parameters

  - `min_score` - Minimum quality score (0-100)

  ## Returns

  - List of session metadata structs
  """
  @spec list_sessions_by_quality(integer()) :: [SessionMetadata.t()]
  @doc """
  Lists sessions by quality given min score.

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_quality(arg_1)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_quality(arg_2)
    [...]

    iex> PrismaticClaude.SessionContext.Storage.list_sessions_by_quality(arg_3)
    [...]
  """
  def list_sessions_by_quality(min_score) when min_score in 0..100 do
    SessionMetadata
    |> where([s], s.quality_score >= ^min_score)
    |> order_by([s], desc: s.quality_score)
    |> Repo.all()
  end

  # Compression Level Operations

  @doc """
  Promotes a session to Level 2 (compressed summary).

  ## Parameters

  - `session_metadata` - Session metadata struct
  - `attrs` - Map with `:compressed_file_path` and optional `:compression_ratio`

  ## Returns

  - `{:ok, session_metadata}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec promote_to_level_2(SessionMetadata.t(), map()) ::
          {:ok, SessionMetadata.t()} | {:error, Ecto.Changeset.t()}
  def promote_to_level_2(%SessionMetadata{} = session_metadata, attrs) do
    attrs_with_level = Map.put(attrs, :compression_level, 2)

    session_metadata
    |> SessionMetadata.update_compression_changeset(attrs_with_level)
    |> Repo.update()
  end

  @doc """
  Promotes a session to Level 3 (IR JSON).

  ## Parameters

  - `session_metadata` - Session metadata struct
  - `attrs` - Map with `:ir_file_path` and optional `:compression_ratio`

  ## Returns

  - `{:ok, session_metadata}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec promote_to_level_3(SessionMetadata.t(), map()) ::
          {:ok, SessionMetadata.t()} | {:error, Ecto.Changeset.t()}
  def promote_to_level_3(%SessionMetadata{} = session_metadata, attrs) do
    attrs_with_level = Map.put(attrs, :compression_level, 3)

    session_metadata
    |> SessionMetadata.update_compression_changeset(attrs_with_level)
    |> Repo.update()
  end

  @doc """
  Promotes a session to Level 4 (PVM bytecode).

  ## Parameters

  - `session_metadata` - Session metadata struct
  - `attrs` - Map with `:pvm_file_path` and optional `:compression_ratio`

  ## Returns

  - `{:ok, session_metadata}` on success
  - `{:error, changeset}` on validation failure
  """
  @spec promote_to_level_4(SessionMetadata.t(), map()) ::
          {:ok, SessionMetadata.t()} | {:error, Ecto.Changeset.t()}
  def promote_to_level_4(%SessionMetadata{} = session_metadata, attrs) do
    attrs_with_level = Map.put(attrs, :compression_level, 4)

    session_metadata
    |> SessionMetadata.update_compression_changeset(attrs_with_level)
    |> Repo.update()
  end

  # File Path Management

  @doc """
  Resolves the absolute path for a given compression level.

  ## Parameters

  - `session_metadata` - Session metadata struct
  - `level` - Compression level (1-4)

  ## Returns

  - File path string or nil if not set
  """
  @spec get_path_for_level(SessionMetadata.t(), 1..4) :: String.t() | nil
  @doc """
  Gets path for level given level.

    iex> PrismaticClaude.SessionContext.Storage.get_path_for_level(match_1, arg_1)
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_path_for_level(match_2, arg_2)
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_path_for_level(match_3, arg_3)
    {:ok, result}
  """
  def get_path_for_level(%SessionMetadata{} = session_metadata, level) do
    case level do
      1 -> session_metadata.original_file_path
      2 -> session_metadata.compressed_file_path
      3 -> session_metadata.ir_file_path
      4 -> session_metadata.pvm_file_path
    end
  end

  @doc """
  Generates a file path for a given compression level based on session date and name.

  ## Parameters

  - `session_date` - Date of the session
  - `session_name` - Name/slug for the session
  - `level` - Compression level (1-4)

  ## Returns

  - Generated file path string

  ## Examples

      iex> generate_path_for_level(~D[2025-11-17], "example-session", 1)
      ".claude/session-context/2025-11-17-example-session.md"

      iex> generate_path_for_level(~D[2025-11-17], "example-session", 2)
      ".claude/session-context/compressed/2025-11-17-example-session.json"
  """
  @spec generate_path_for_level(Date.t(), String.t(), 1..4) :: String.t()
  def generate_path_for_level(session_date, session_name, level) do
    date_str = Date.to_iso8601(session_date)

    case level do
      1 -> "#{@base_dir}/#{date_str}-#{session_name}.md"
      2 -> "#{@compressed_dir}/#{date_str}-#{session_name}.json"
      3 -> "#{@ir_dir}/#{date_str}-#{session_name}.json"
      4 -> "#{@pvm_dir}/#{date_str}-#{session_name}.pvm"
    end
  end

  @doc """
  Gets the directory path for a given compression level.

  ## Parameters

  - `level` - Compression level (1-4)

  ## Returns

  - Directory path string
  """
  @spec get_directory_for_level(1..4) :: String.t()
  @doc """
  Gets directory for level given level.

    iex> PrismaticClaude.SessionContext.Storage.get_directory_for_level(arg_1)
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_directory_for_level(arg_2)
    {:ok, result}

    iex> PrismaticClaude.SessionContext.Storage.get_directory_for_level(arg_3)
    {:ok, result}
  """
  def get_directory_for_level(level) do
    case level do
      1 -> @base_dir
      2 -> @compressed_dir
      3 -> @ir_dir
      4 -> @pvm_dir
    end
  end

  @doc """
  Ensures all session context directories exist.

  Creates directories if they don't exist.

  ## Returns

  - `:ok` on success
  - `{:error, reason}` on failure
  """
  @spec ensure_directories_exist() :: :ok | {:error, File.posix()}
  def ensure_directories_exist do
    dirs = [@base_dir, @compressed_dir, @ir_dir, @pvm_dir]

    Enum.reduce_while(dirs, :ok, fn dir, _acc ->
      case File.mkdir_p(dir) do
        :ok -> {:cont, :ok}
        {:error, reason} -> {:halt, {:error, reason}}
      end
    end)
  end

  # Statistics

  @doc """
  Gets storage statistics across all compression levels.

  ## Returns

  - Map with statistics per level

  ## Example

      %{
        total: 150,
        by_level: %{
          1 => 100,
          2 => 75,
          3 => 30,
          4 => 10
        },
        avg_compression_ratio: 3.5,
        avg_quality_score: 85.2
      }
  """
  @spec get_statistics() :: map()
  def get_statistics do
    total = Repo.aggregate(SessionMetadata, :count)

    by_level =
      SessionMetadata
      |> group_by([s], s.compression_level)
      |> select([s], {s.compression_level, count(s.id)})
      |> Repo.all()
      |> Map.new()

    avg_compression_ratio =
      SessionMetadata
      |> where([s], not is_nil(s.compression_ratio))
      |> select([s], avg(s.compression_ratio))
      |> Repo.one()
      |> case do
        nil -> 0.0
        avg -> Float.round(avg, 2)
      end

    avg_quality_score =
      SessionMetadata
      |> where([s], not is_nil(s.quality_score))
      |> select([s], avg(s.quality_score))
      |> Repo.one()
      |> case do
        nil -> 0.0
        avg -> Float.round(avg, 2)
      end

    %{
      total: total,
      by_level: by_level,
      avg_compression_ratio: avg_compression_ratio,
      avg_quality_score: avg_quality_score
    }
  end

  # IR Storage Operations

  @doc """
  Store an IR case to filesystem and database.

  ## Parameters

  - `ir_case` - IR.Case struct to store
  - `opts` - Options (file_path, metadata, etc.)

  ## Returns

  - `{:ok, file_path}` on success
  - `{:error, reason}` on failure
  """
  @spec store_ir(struct(), keyword()) :: {:ok, String.t()} | {:error, any()}
  @doc """
  Executes store ir.

    iex> PrismaticClaude.SessionContext.Storage.store_ir(arg_1, arg_1)
    result

    iex> PrismaticClaude.SessionContext.Storage.store_ir(arg_2, arg_2)
    result

    iex> PrismaticClaude.SessionContext.Storage.store_ir(arg_3, arg_3)
    result
  """
  def store_ir(ir_case, opts \\ []) do
    file_path = Keyword.get(opts, :file_path, generate_ir_file_path(ir_case))
    session_id = Keyword.get(opts, :session_id)

    # Ensure IR directory exists
    File.mkdir_p!(@ir_dir)

    # Serialize IR case to JSON
    json_content = Jason.encode!(ir_case, pretty: true)

    # Write to filesystem
    case File.write(file_path, json_content) do
      :ok ->
        # Update SessionMetadata with IR file path if session_id provided
        if session_id do
          case get_session(session_id) do
            nil ->
              {:ok, file_path}

            session_metadata ->
              case promote_to_level_3(session_metadata, %{ir_file_path: file_path}) do
                {:ok, _updated} -> {:ok, file_path}
                {:error, _} -> {:ok, file_path}
              end
          end
        else
          {:ok, file_path}
        end

      {:error, reason} ->
        {:error, {:file_write_failed, reason}}
    end
  end

  @doc """
  Load an IR case from filesystem.

  ## Parameters

  - `file_path` - Path to IR JSON file

  ## Returns

  - `{:ok, ir_case}` on success
  - `{:error, reason}` on failure
  """
  @spec load_ir(String.t()) :: {:ok, map()} | {:error, any()}
  @doc """
  Loads ir given file path.

    iex> PrismaticClaude.SessionContext.Storage.load_ir("/path/to/file_1")
    result

    iex> PrismaticClaude.SessionContext.Storage.load_ir("/path/to/file_2")
    result

    iex> PrismaticClaude.SessionContext.Storage.load_ir("/path/to/file_3")
    result
  """
  def load_ir(file_path) do
    case File.read(file_path) do
      {:ok, content} ->
        case Jason.decode(content) do
          {:ok, data} ->
            {:ok, data}

          {:error, reason} ->
            {:error, {:json_decode_failed, reason}}
        end

      {:error, reason} ->
        {:error, {:file_read_failed, reason}}
    end
  end

  # Private Helpers

  defp generate_ir_file_path(%{case_id: case_id}) do
    Path.join(@ir_dir, "#{case_id}.json")
  end

  defp generate_ir_file_path(_ir_case) do
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_unix()
    Path.join(@ir_dir, "ir-case-#{timestamp}.json")
  end
end
