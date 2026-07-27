defmodule PrismaticOsintCore.Schemas.ToolRun do
  @moduledoc """
  Ecto schema for persisted OSINT tool execution records.

  Tracks which tool was run, by whom, with what parameters,
  and what the result was. Persisted to PostgreSQL for audit trail
  and historical analysis.

  ## Fields

  - `tool_slug` - The registered tool slug (e.g., "czech-ares")
  - `tool_module` - The Elixir module atom serialized as string for direct lookup
  - `user_id` - The user who initiated the run (optional)
  - `query` - The search query or input value
  - `params` - Additional parameters passed to the tool
  - `status` - Execution status: pending, running, completed, failed
  - `result` - The tool execution result (JSON)
  - `error` - Error message if execution failed
  - `started_at` - When the execution started
  - `completed_at` - When the execution finished
  - `artifact_id` - Provenance artifact holding the raw response (ADR-028)
  - `content_hash` - SHA-256 of the raw response payload (ADR-028)
  """

  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  @primary_key {:id, :binary_id, autogenerate: true}
  @timestamps_opts [type: :utc_datetime]

  @type t :: %__MODULE__{
          id: Ecto.UUID.t(),
          tool_slug: String.t(),
          tool_module: String.t(),
          user_id: String.t() | nil,
          query: String.t(),
          params: map(),
          status: String.t(),
          result: map() | nil,
          error: String.t() | nil,
          artifact_id: Ecto.UUID.t() | nil,
          content_hash: String.t() | nil,
          started_at: DateTime.t(),
          completed_at: DateTime.t() | nil,
          inserted_at: DateTime.t(),
          updated_at: DateTime.t()
        }

  schema "osint_tool_runs" do
    field(:tool_slug, :string)
    field(:tool_module, :string)
    field(:user_id, :string)
    field(:query, :string)
    field(:params, :map, default: %{})
    field(:status, :string, default: "pending")
    field(:result, :map)
    field(:error, :string)
    field(:entity_id, Ecto.UUID)
    field(:dd_case_id, :string)
    field(:artifact_id, Ecto.UUID)
    field(:content_hash, :string)
    field(:started_at, :utc_datetime)
    field(:completed_at, :utc_datetime)

    timestamps()
  end

  @required_fields [:tool_slug, :tool_module, :query, :status, :started_at]
  @optional_fields [
    :user_id,
    :params,
    :result,
    :error,
    :completed_at,
    :entity_id,
    :dd_case_id,
    :artifact_id,
    :content_hash
  ]

  @doc """
  Changeset for creating a new tool run.
  """
  @spec changeset(t() | Ecto.Changeset.t(), map()) :: Ecto.Changeset.t()
  def changeset(tool_run, attrs) do
    tool_run
    |> cast(attrs, @required_fields ++ @optional_fields)
    |> validate_required(@required_fields)
    |> validate_inclusion(:status, ["pending", "running", "completed", "failed"])
    |> validate_format(:content_hash, ~r/^[a-f0-9]{64}$/,
      message: "must be a lowercase 64-character hex SHA-256 digest"
    )
  end

  @doc """
  Query tool runs by tool slug, ordered by most recent first.
  """
  @spec by_tool(String.t()) :: Ecto.Query.t()
  def by_tool(tool_slug) do
    from(r in __MODULE__,
      where: r.tool_slug == ^tool_slug,
      order_by: [desc: r.started_at]
    )
  end

  @doc """
  Query tool runs by user ID, ordered by most recent first.
  """
  @spec by_user(String.t()) :: Ecto.Query.t()
  def by_user(user_id) do
    from(r in __MODULE__,
      where: r.user_id == ^user_id,
      order_by: [desc: r.started_at]
    )
  end

  @doc """
  Query tool runs by status.
  """
  @spec by_status(String.t()) :: Ecto.Query.t()
  def by_status(status) do
    from(r in __MODULE__,
      where: r.status == ^status,
      order_by: [desc: r.started_at]
    )
  end

  @doc """
  Query recent runs for a specific tool and user.
  """
  @spec recent_for_tool_and_user(String.t(), String.t(), pos_integer()) :: Ecto.Query.t()
  def recent_for_tool_and_user(tool_slug, user_id, limit \\ 20) do
    from(r in __MODULE__,
      where: r.tool_slug == ^tool_slug and r.user_id == ^user_id,
      order_by: [desc: r.started_at],
      limit: ^limit
    )
  end

  @doc """
  Query runs linked to a DD entity, ordered by most recent first.
  """
  @spec by_entity(Ecto.UUID.t(), pos_integer()) :: Ecto.Query.t()
  def by_entity(entity_id, limit \\ 50) do
    from(r in __MODULE__,
      where: r.entity_id == ^entity_id,
      order_by: [desc: r.started_at],
      limit: ^limit
    )
  end

  @doc """
  Query runs linked to a DD case, ordered by most recent first.
  """
  @spec by_case(String.t(), pos_integer()) :: Ecto.Query.t()
  def by_case(dd_case_id, limit \\ 50) do
    from(r in __MODULE__,
      where: r.dd_case_id == ^dd_case_id,
      order_by: [desc: r.started_at],
      limit: ^limit
    )
  end
end
