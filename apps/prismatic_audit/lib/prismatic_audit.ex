defmodule PrismaticAudit do
  @moduledoc """
  Prismatic Audit Trail System - Native Ecto change tracking and versioning.

  ## Absorption Origin

  Core patterns absorbed from `paper_trail` (https://github.com/korczis/paper_trail)
  following the ABSORB > ADAPT > WRAP doctrine.

  ## Absorbed Patterns

  - **Changeset Interception**: Wraps Ecto operations to capture changes
  - **Version Storage**: Stores change history with metadata
  - **Diff Generation**: Computes and stores attribute changes
  - **Originator Tracking**: Links changes to users/systems

  ## Usage

      # Instead of Repo.insert, use audited insert
      {:ok, %{model: user, version: version}} =
        PrismaticAudit.insert(user_changeset, originator: current_user)

      # Update with audit trail
      {:ok, %{model: user, version: version}} =
        PrismaticAudit.update(user_changeset, originator: current_user)

      # Delete with audit trail
      {:ok, %{model: user, version: version}} =
        PrismaticAudit.delete(user, originator: current_user)

      # Get version history
      versions = PrismaticAudit.get_versions(user)

      # Restore to previous version
      {:ok, user} = PrismaticAudit.restore(user, version_id)

  ## Configuration

      config :prismatic_audit,
        repo: MyApp.Repo,
        originator: [name: :user, model: MyApp.User],
        strict_mode: false

  """

  alias PrismaticAudit.Version
  alias PrismaticAudit.Changeset.Interceptor

  @type model :: Ecto.Schema.t()
  @type changeset :: Ecto.Changeset.t()
  @type version :: Version.t()
  @type originator :: map() | nil
  @type result :: {:ok, %{model: model(), version: version()}} | {:error, term()}

  # ============================================================================
  # Main CRUD Operations (Absorbed from PaperTrail)
  # ============================================================================

  @doc """
  Insert a record with automatic version tracking.

  Wraps the insert in a transaction, creating both the record
  and its initial version atomically.

  ## Options

  - `:originator` - The user/system that made the change
  - `:meta` - Additional metadata to store with the version
  - `:origin` - Origin string (e.g., "admin_panel", "api", "migration")

  ## Examples

      {:ok, %{model: user, version: version}} =
        PrismaticAudit.insert(user_changeset, originator: current_user)

  """
  @spec insert(changeset(), keyword()) :: result()
  @doc """
  Executes insert.

iex> PrismaticAudit.insert(changeset, arg_1)
    result

iex> PrismaticAudit.insert(changeset, arg_2)
    result

iex> PrismaticAudit.insert(changeset, arg_3)
    result
  """
  def insert(changeset, opts \\ []) do
    Interceptor.insert(changeset, opts)
  end

  @doc """
  Insert a record with version tracking, raising on error.
  """
  @spec insert!(changeset(), keyword()) :: %{model: model(), version: version()}
  def insert!(changeset, opts \\ []) do
    case insert(changeset, opts) do
      {:ok, result} -> result
      {:error, changeset} -> raise Ecto.InvalidChangesetError, changeset: changeset
    end
  end

  @doc """
  Update a record with automatic version tracking.

  Creates a new version entry capturing all changed attributes.

  ## Examples

      {:ok, %{model: user, version: version}} =
        PrismaticAudit.update(user_changeset, originator: current_user)

  """
  @spec update(changeset(), keyword()) :: result()
  @doc """
  Executes update.

iex> PrismaticAudit.update(changeset, arg_1)
    result

iex> PrismaticAudit.update(changeset, arg_2)
    result

iex> PrismaticAudit.update(changeset, arg_3)
    result
  """
  def update(changeset, opts \\ []) do
    Interceptor.update(changeset, opts)
  end

  @doc """
  Update a record with version tracking, raising on error.
  """
  @spec update!(changeset(), keyword()) :: %{model: model(), version: version()}
  def update!(changeset, opts \\ []) do
    case update(changeset, opts) do
      {:ok, result} -> result
      {:error, changeset} -> raise Ecto.InvalidChangesetError, changeset: changeset
    end
  end

  @doc """
  Delete a record with automatic version tracking.

  Creates a final "delete" version before removing the record.

  ## Examples

      {:ok, %{model: user, version: version}} =
        PrismaticAudit.delete(user, originator: current_user)

  """
  @spec delete(model() | changeset(), keyword()) :: result()
  @doc """
  Executes delete.

iex> PrismaticAudit.delete(changeset, arg_1)
    result

iex> PrismaticAudit.delete(changeset, arg_2)
    result

iex> PrismaticAudit.delete(changeset, arg_3)
    result
  """
  def delete(model_or_changeset, opts \\ []) do
    Interceptor.delete(model_or_changeset, opts)
  end

  @doc """
  Delete a record with version tracking, raising on error.
  """
  @spec delete!(model() | changeset(), keyword()) :: %{model: model(), version: version()}
  def delete!(model_or_changeset, opts \\ []) do
    case delete(model_or_changeset, opts) do
      {:ok, result} -> result
      {:error, reason} -> raise "Delete failed: #{inspect(reason)}"
    end
  end

  # ============================================================================
  # Version History (Absorbed from PaperTrail)
  # ============================================================================

  @doc """
  Get all versions for a record.

  Returns versions in reverse chronological order (newest first).

  ## Examples

      versions = PrismaticAudit.get_versions(user)
      # => [%Version{event: "update", ...}, %Version{event: "insert", ...}]

  """
  @spec get_versions(model()) :: [version()]
  @doc """
  Gets versions given model.

iex> PrismaticAudit.get_versions(arg_1)
    {:ok, result}

iex> PrismaticAudit.get_versions(arg_2)
    {:ok, result}

iex> PrismaticAudit.get_versions(arg_3)
    {:ok, result}
  """
  def get_versions(model) do
    Version.get_versions(model)
  end

  @doc """
  Get a specific version by ID.
  """
  @spec get_version(integer() | String.t()) :: version() | nil
  def get_version(version_id) do
    Version.get_version(version_id)
  end

  @doc """
  Get the first (initial) version of a record.
  """
  @spec first_version(model()) :: version() | nil
  @doc """
  Executes first version.

iex> PrismaticAudit.first_version(arg_1)
    result

iex> PrismaticAudit.first_version(arg_2)
    result

iex> PrismaticAudit.first_version(arg_3)
    result
  """
  def first_version(model) do
    Version.first_version(model)
  end

  @doc """
  Get the most recent version of a record.
  """
  @spec current_version(model()) :: version() | nil
  @doc """
  Executes current version.

iex> PrismaticAudit.current_version(arg_1)
    result

iex> PrismaticAudit.current_version(arg_2)
    result

iex> PrismaticAudit.current_version(arg_3)
    result
  """
  def current_version(model) do
    Version.current_version(model)
  end

  @doc """
  Get the version that was current at a specific point in time.
  """
  @spec version_at(model(), DateTime.t()) :: version() | nil
  @doc """
  Executes version at.

iex> PrismaticAudit.version_at(arg_1, ~D[2024-01-01])
    result

iex> PrismaticAudit.version_at(arg_2, ~D[2024-01-02])
    result

iex> PrismaticAudit.version_at(arg_3, ~D[2024-01-03])
    result
  """
  def version_at(model, datetime) do
    Version.version_at(model, datetime)
  end

  # ============================================================================
  # Restoration (Absorbed from PaperTrail)
  # ============================================================================

  @doc """
  Restore a record to a specific version.

  Creates a new "restore" version and updates the record
  to match the specified version's data.

  ## Examples

      {:ok, user} = PrismaticAudit.restore(user, version_id,
        originator: current_user,
        origin: "admin_restore"
      )

  """
  @spec restore(model(), integer() | String.t(), keyword()) :: {:ok, model()} | {:error, term()}
  @doc """
  Executes restore.

iex> PrismaticAudit.restore(arg_1, "id_1", arg_1)
    result

iex> PrismaticAudit.restore(arg_2, "id_2", arg_2)
    result

iex> PrismaticAudit.restore(arg_3, "id_3", arg_3)
    result
  """
  def restore(model, version_id, opts \\ []) do
    Interceptor.restore(model, version_id, opts)
  end

  # ============================================================================
  # Diff Utilities
  # ============================================================================

  @doc """
  Get the changes between two versions.

  ## Examples

      diff = PrismaticAudit.diff(version1, version2)
      # => %{name: {"Old Name", "New Name"}, email: {"old@example.com", "new@example.com"}}

  """
  @spec diff(version(), version()) :: map()
  @doc """
  Executes diff.

iex> PrismaticAudit.diff(match_1, match_1)
    result

iex> PrismaticAudit.diff(match_2, match_2)
    result

iex> PrismaticAudit.diff(match_3, match_3)
    result
  """
  def diff(%Version{} = v1, %Version{} = v2) do
    Version.diff(v1, v2)
  end

  @doc """
  Get the changes made in a specific version.

  Returns a map of changed fields with their old and new values.
  """
  @spec changes(version()) :: map()
  def changes(%Version{} = version) do
    version.item_changes || %{}
  end

  # ============================================================================
  # Query Helpers
  # ============================================================================

  @doc """
  Query versions with filters.

  ## Options

  - `:event` - Filter by event type (:insert, :update, :delete)
  - `:originator_id` - Filter by originator
  - `:origin` - Filter by origin string
  - `:since` - Filter versions after this datetime
  - `:until` - Filter versions before this datetime
  - `:limit` - Limit number of results

  ## Examples

      versions = PrismaticAudit.query_versions(User,
        event: :update,
        since: ~U[2024-01-01 00:00:00Z],
        limit: 100
      )

  """
  @spec query_versions(module(), keyword()) :: [version()]
  @doc """
  Executes query versions.

iex> PrismaticAudit.query_versions(arg_1, arg_1)
    result

iex> PrismaticAudit.query_versions(arg_2, arg_2)
    result

iex> PrismaticAudit.query_versions(arg_3, arg_3)
    result
  """
  def query_versions(schema, opts \\ []) do
    Version.query_versions(schema, opts)
  end

  @doc """
  Get audit trail for a specific originator (user).

  ## Examples

      versions = PrismaticAudit.audit_trail(current_user, limit: 50)

  """
  @spec audit_trail(originator(), keyword()) :: [version()]
  @doc """
  Executes audit trail.

iex> PrismaticAudit.audit_trail(arg_1, arg_1)
    result

iex> PrismaticAudit.audit_trail(arg_2, arg_2)
    result

iex> PrismaticAudit.audit_trail(arg_3, arg_3)
    result
  """
  def audit_trail(originator, opts \\ []) do
    Version.audit_trail(originator, opts)
  end

  # ============================================================================
  # Export
  # ============================================================================

  @doc """
  Export version history to a list of maps (for JSON export).
  """
  @spec export_versions(model()) :: [map()]
  @doc """
  Executes export versions.

iex> PrismaticAudit.export_versions(arg_1)
    result

iex> PrismaticAudit.export_versions(arg_2)
    result

iex> PrismaticAudit.export_versions(arg_3)
    result
  """
  def export_versions(model) do
    model
    |> get_versions()
    |> Enum.map(&Version.to_map/1)
  end
end
